@testable import SwiftLintBuiltInRules
import SwiftLintTestHelpers
import XCTest

final class SwiftLintDevRecursiveNamesRuleTests: SwiftLintTestCase {
    private let directory = NSTemporaryDirectory() + "RecursiveNamesRuleTests-\(UUID().uuidString)/"

    override func tearDown() {
        try? FileManager.default.removeItem(atPath: directory)
        super.tearDown()
    }

    private func violations(_ code: String, at relativePath: String) throws -> [StyleViolation] {
        let path = directory + relativePath
        try FileManager.default.createDirectory(
            atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true
        )
        try code.write(toFile: path, atomically: true, encoding: .utf8)
        let file = try XCTUnwrap(SwiftLintFile(path: path))
        return SwiftLintDevRecursiveNamesRule().validate(file: file)
    }

    func testDescriptionExamples() {
        verifyRule(SwiftLintDevRecursiveNamesRule.description)
    }

    func testOneViolationPerFunctionEvenWhenSeveralEarlierNamesAreSimilar() throws {
        let code = """
        struct A {
            func getStyle() {}
            func getStyles() {}
            func getStyled() {}
            func getStyler() {}
        }
        """
        let found = try violations(code, at: "Sources/A.swift")
        XCTAssertEqual(found.map(\.location.line), [3, 4, 5])
    }

    func testTheReasonNamesTheMostSimilarEarlierFunction() throws {
        let code = """
        struct A {
            func load() {}
            func loadAll() {}
            func ↓load(from url: URL) {}
        }
        """.replacingOccurrences(of: "↓", with: "")
        let found = try violations(code, at: "Sources/A.swift")
        let last = try XCTUnwrap(found.last)
        XCTAssertEqual(last.location.line, 4)
        XCTAssertTrue(last.reason.contains("load is 100% identical to load."), last.reason)
    }

    func testFunctionsInExtensionsAreCompared() throws {
        let code = """
        struct A { func getStyle() {} }
        extension A { func getStyles() {} }
        """
        XCTAssertEqual(try violations(code, at: "Sources/A.swift").count, 1)
    }

    func testTestFilesAreNotChecked() throws {
        let code = """
        final class T {
            func testLoadsTheLogo() {}
            func testLoadsTheLogoAgain() {}
        }
        """
        XCTAssertEqual(try violations(code, at: "Sources/Logo.swift").count, 1)
        XCTAssertTrue(try violations(code, at: "Tests/AppTests/Coverage/Logo.swift").isEmpty)
        XCTAssertTrue(try violations(code, at: "VenueReferralAppClipTests/Logo.swift").isEmpty)
        XCTAssertTrue(try violations(code, at: "VenueReferralAppClipUITests/Logo.swift").isEmpty)
        XCTAssertTrue(try violations(code, at: "Sources/LogoTests.swift").isEmpty)
    }

    func testIsTestFilePaths() {
        let rule = SwiftLintDevRecursiveNamesRule.self
        XCTAssertTrue(rule.isTestFile(path: "/r/Tests/FrontBackModelsTests/A.swift"))
        XCTAssertTrue(rule.isTestFile(path: "/r/akinUITests/A.swift"))
        XCTAssertTrue(rule.isTestFile(path: "/r/Sources/ThingTest.swift"))
        XCTAssertFalse(rule.isTestFile(path: "/r/Sources/App/Controllers/Contest.swift"))
        XCTAssertFalse(rule.isTestFile(path: "/r/Sources/App/TestSupport.swift"))
        XCTAssertFalse(rule.isTestFile(path: nil))
    }
}
