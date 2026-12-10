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
        XCTAssertTrue(last.reason.contains("load is 100% similar to load (no call between them)."), last.reason)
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

extension SwiftLintDevRecursiveNamesRuleTests {
    func testContiguousSimilarityValues() {
        XCTAssertEqual("stop".contiguousSimilarity(with: "start"), 0.4, accuracy: 0.0001)
        XCTAssertEqual("start".contiguousSimilarity(with: "stripe"), 2.0 / 6.0, accuracy: 0.0001)
        XCTAssertEqual("getStyle".contiguousSimilarity(with: "getStyles"), 8.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual("styles".contiguousSimilarity(with: "getStyles"), 6.0 / 9.0, accuracy: 0.0001)
        XCTAssertEqual("load".contiguousSimilarity(with: "load"), 1.0, accuracy: 0.0001)
    }

    func testStartStopStripeAreNotFlagged() throws {
        let code = """
        class BrandGlassMotion {
            func start() {}
            func stop() {}
        }
        struct BrandGlassCard {
            func stripe() {}
        }
        """
        XCTAssertTrue(try violations(code, at: "Sources/Brand.swift").isEmpty)
    }

    func testStylesCalledByGetStylesIsFlagged() throws {
        let code = """
        struct A {
            func getStyle() {}
            func getStyles() {
                styles()
            }
            func styles() {}
        }
        """
        let found = try violations(code, at: "Sources/A.swift")
        XCTAssertEqual(found.map(\.location.line), [3, 6])
        XCTAssertTrue(found[1].reason.contains("styles is 67% similar to getStyles (getStyles calls styles)."), found[1].reason)
    }

    func testContiguousRepeatsAreFlaggedWithSimilarWording() throws {
        let code = """
        struct A {
            func getStyle() {}
            func getStyles() {}
            func styles() {}
        }
        """
        let found = try violations(code, at: "Sources/A.swift")
        // `styles` is 67% similar to `getStyles`, and neither calls the other, so the 75% limit applies.
        XCTAssertEqual(found.map(\.location.line), [3])
        XCTAssertTrue(found[0].reason.contains("getStyles is 89% similar to getStyle (no call between them)."), found[0].reason)
    }
}

extension SwiftLintDevRecursiveNamesRuleTests {
    func testPlayVideoAndStopVideoWithoutACallAreNotFlagged() throws {
        let code = """
        final class VenueBranchViewModel {
            func playVideo(for audience: VenueAudience) {}
            func stopVideo() {}
        }
        """
        XCTAssertTrue(try violations(code, at: "Sources/Video.swift").isEmpty)
    }

    func testShareTextCalledByShareIsFlagged() throws {
        let code = """
        enum ClipBadgeCode {
            static func shareText(link: URL?) -> String { "" }
        }

        struct ClipBadgeCodeView {
            private func share() {
                let text = ClipBadgeCode.shareText(link: nil)
            }
        }
        """
        let found = try violations(code, at: "Sources/Badge.swift")
        XCTAssertEqual(found.count, 1)
        XCTAssertEqual(
            found.first?.reason,
            "share is 56% similar to shareText (share calls shareText). "
                + "Max allowed similarity is 50% when one calls the other, 75% otherwise"
        )
    }

    func testAnEarlierFunctionCallingTheLaterOneCountsAsACall() throws {
        let code = """
        struct A {
            func share() {
                shareText()
            }

            func shareText() -> String { "" }
        }
        """
        let found = try violations(code, at: "Sources/A.swift")
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(found[0].reason.contains("(share calls shareText)"), found[0].reason)
    }

    func testMemberAndOptionalCallsCountAsCalls() throws {
        let code = """
        struct A {
            func shareText() -> String { "" }

            func share() {
                self?.shareText()
                Self.shareText()
            }
        }
        """
        XCTAssertEqual(try violations(code, at: "Sources/A.swift").count, 1)
    }

    func testCallsInsideANestedFunctionDoNotCountForTheOuterFunction() throws {
        let code = """
        struct A {
            func shareText() -> String { "" }

            func share() {
                func helper() {
                    shareText()
                }
            }
        }
        """
        XCTAssertTrue(try violations(code, at: "Sources/A.swift").isEmpty)
    }

    func testGetStyleAndGetStylesWithoutACallAreFlagged() throws {
        let code = """
        struct A {
            func getStyle() {}
            func getStyles() {}
        }
        """
        let found = try violations(code, at: "Sources/A.swift")
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(found[0].reason.contains("getStyles is 89% similar to getStyle (no call between them)."),
                      found[0].reason)
    }

    func testIdenticalNamesAreFlaggedWithoutACall() throws {
        let code = """
        struct A {
            func load() {}
        }
        struct B {
            func load() {}
        }
        """
        let found = try violations(code, at: "Sources/A.swift")
        XCTAssertEqual(found.count, 1)
        XCTAssertTrue(found[0].reason.contains("load is 100% similar to load (no call between them)."),
                      found[0].reason)
    }

    func testExactlySeventyFivePercentWithoutACallIsNotFlagged() throws {
        // "abc" vs "abcd": 3 of 4 letters = 75%, which is not above 75%.
        XCTAssertEqual("abc".contiguousSimilarity(with: "abcd"), 0.75, accuracy: 0.0001)
        let code = """
        struct A {
            func abc() {}
            func abcd() {}
        }
        """
        XCTAssertTrue(try violations(code, at: "Sources/A.swift").isEmpty)
    }

    func testTheClosestQualifyingEarlierMatchIsNamed() throws {
        // `shareVideo` is 50% similar to `share`, which does not qualify either way. It is 91% similar to
        // `shareVideos`, which qualifies, so the reason names `shareVideos`.
        let code = """
        struct A {
            func share() {}

            func shareVideos() {
                shareVideo()
            }

            func shareVideo() {}
        }
        """
        let found = try violations(code, at: "Sources/A.swift")
        let last = try XCTUnwrap(found.last)
        XCTAssertEqual(last.location.line, 8)
        XCTAssertTrue(last.reason.contains("shareVideo is 91% similar to shareVideos (shareVideos calls shareVideo)."),
                      last.reason)
    }
}
