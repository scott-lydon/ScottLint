@testable import SwiftLintBuiltInRules
import SwiftLintTestHelpers
import XCTest

final class SwiftLintDevFBMWebCallsRuleTests: SwiftLintTestCase {
    private let directory = NSTemporaryDirectory() + "FBMWebCallsRuleTests-\(UUID().uuidString)/"

    override func tearDown() {
        try? FileManager.default.removeItem(atPath: directory)
        super.tearDown()
    }

    private func violations(
        _ code: String,
        at relativePath: String = "Sources/App/A.swift",
        configuration: [String: Any]? = nil
    ) throws -> [StyleViolation] {
        let path = directory + relativePath
        try FileManager.default.createDirectory(
            atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true
        )
        try code.write(toFile: path, atomically: true, encoding: .utf8)
        let file = try XCTUnwrap(SwiftLintFile(path: path))
        let rule = try configuration.map { try SwiftLintDevFBMWebCallsRule(configuration: $0) }
            ?? SwiftLintDevFBMWebCallsRule()
        return rule.validate(file: file)
    }

    func testDescriptionExamples() {
        verifyRule(SwiftLintDevFBMWebCallsRule.description)
    }

    func testServerRouteReasonNamesThePath() throws {
        let found = try violations("""
        routes.get("venueLogoImage", ":imageID", use: Handler.venueLogoImage)
        routes.get(imageFolder, ":imageID") { req in "" }
        routes.on(.GET, "a", use: handler)
        """)
        XCTAssertEqual(found.count, 3)
        let reasons = found.map(\.reason)
        XCTAssertTrue(reasons[0].contains("\"venueLogoImage/:imageID\""), reasons[0])
        XCTAssertTrue(reasons[1].contains("\"\\(…)/:imageID\""), reasons[1])
        XCTAssertTrue(reasons[2].contains("path \"a\""), reasons[2])
        let reason = reasons[0]
        XCTAssertTrue(reason.contains("Define the route as an AkinFrontBackModels Request"), reason)
    }

    func testEachPathPieceOfAGroupedRouteIsOneFinding() throws {
        let found = try violations("""
        let group = routes.grouped("debug", "venueIntroduction")
        group.post("seed", use: seed)
        group.get(use: state)
        """)
        XCTAssertEqual(found.map(\.location.line), [1, 2])
    }

    func testOneFindingPerAppendChain() throws {
        let found = try violations("""
        let link = UserDefaults.standard.serverBaseURL
            .appendingPathComponent("appClips")
            .appendingPathComponent("referral")
            .appendingPathComponent("venueToUser")
        """)
        XCTAssertEqual(found.map(\.location.line), [2])
    }

    func testAliasesFollowLocalCopiesAndParameterDefaults() throws {
        let found = try violations("""
        enum Links {
            static func link(serverBase: String = VenueLookupHost.baseURLString) -> URL? {
                let trimmed = serverBase
                return URL(string: "\\(trimmed)/appClips/referral/venueToUser")
            }

            var scanEndpoint: URL = UserDefaults.standard.serverBaseURL

            func scan() -> URL {
                scanEndpoint.appendingPathComponent("appClips")
            }
        }
        """)
        XCTAssertEqual(found.map(\.location.line), [4, 10])
    }

    func testAssignmentsInAnInitializerMakeAnAlias() throws {
        let found = try violations("""
        final class Card {
            let scanEndpoint: URL

            init(scanEndpoint: URL? = nil) {
                self.scanEndpoint = scanEndpoint ?? UserDefaults.standard.serverBaseURL
            }

            func link() -> URL {
                scanEndpoint.appendingPathComponent("appClips").appendingPathComponent("referral")
            }
        }
        """)
        XCTAssertEqual(found.map(\.location.line), [9])
    }

    func testStaticFilesAndPublicFoldersAreNotRoutes() throws {
        let found = try violations("""
        static var videoBaseURLString: String { "\\(baseURLString)/venueVideos" }
        let clip = URL(string: "\\(videoBaseURLString)/\\(filename)")
        let terms = URL(string: "\\(baseURLString)/terms.html?lang=en")
        let page = URL(string: "\\(baseURLString)/terms")
        """)
        XCTAssertEqual(found.map(\.location.line), [4])
    }

    func testAPathFromAVariableAfterTheBaseIsStillHandBuilt() throws {
        let found = try violations("""
        static func post(_ payload: Payload, to path: String) {
            guard let url = URL(string: "\\(baseURLString)/\\(path)") else { return }
        }
        """)
        XCTAssertEqual(found.count, 1)
    }

    func testANonAddressValueComputedFromTheBaseIsNotAnAlias() throws {
        let found = try violations("""
        var isProduction: Bool { baseURLString.contains("production") }
        let label = "\\(isProduction)/staging"
        """)
        XCTAssertTrue(found.isEmpty)
    }

    func testExternalHostsAreNeverFlagged() throws {
        let found = try violations("""
        let search = URL(string: "https://places.googleapis.com/v1/places:searchText")!
        let claim = URL(string: "https://business.google.com/posts/l/\\(locationIdentifier)")
        let host = "https://example-cdn.cloudfront.net"
        let asset = URL(string: host + "/images/logo.png")
        """)
        XCTAssertTrue(found.isEmpty, found.map(\.reason).joined(separator: "\\n"))
    }

    func testContractsInsideAkinFrontBackModelsAreAllowed() throws {
        let code = """
        public static let venueLogo = VenueLogoRequest(path: "venueLogo", method: .post)
        """
        XCTAssertTrue(try violations(code, at: "Sources/FrontBackModels/VenueLookupRoutes.swift").isEmpty)
        XCTAssertEqual(try violations(code, at: "akin/Support/VenueLookupRoutes.swift").count, 1)
    }

    func testTestFilesAreNotChecked() throws {
        let code = """
        routes.get("venueLogoImage", use: handler)
        """
        XCTAssertEqual(try violations(code, at: "Sources/App/Routes.swift").count, 1)
        XCTAssertTrue(try violations(code, at: "Tests/AppTests/Routes.swift").isEmpty)
        XCTAssertTrue(try violations(code, at: "VenueReferralAppClipTests/Routes.swift").isEmpty)
        XCTAssertTrue(try violations(code, at: "Sources/App/RoutesTests.swift").isEmpty)
    }

    func testAllowedPathsAreConfigurable() throws {
        let code = """
        app.post("api", "notifications", "appstore") { req async throws -> HTTPStatus in .ok }
        routes.get("health") { _ in HTTPStatus.ok }
        """
        XCTAssertEqual(try violations(code).map(\.location.line), [1])
        let configured = try violations(code, configuration: ["allowed_paths": ["api/notifications/appstore"]])
        XCTAssertEqual(configured.map(\.location.line), [2])
    }

    func testServerBaseIdentifiersAndHostsAreConfigurable() throws {
        let code = """
        let url = URL(string: "\\(apiRoot)/users")
        let page = "https://api.example.org/users"
        """
        XCTAssertTrue(try violations(code).isEmpty)
        let configured = try violations(code, configuration: [
            "server_base_identifiers": ["apiRoot"], "server_hosts": ["api.example.org"],
        ])
        XCTAssertEqual(configured.map(\.location.line), [1, 2])
    }

    func testDisableNextWithAReasonSilencesOneFinding() throws {
        let code = """
        // swiftlint:disable:next swiftlint_dev_fbm_web_calls - Apple's App Store server calls this webhook
        routes.post("api", "notifications", "appstore") { req async throws -> HTTPStatus in .ok }
        routes.get("version") { _ in "1" }
        """
        let config = try XCTUnwrap(makeConfig(
            nil, SwiftLintDevFBMWebCallsRule.description.identifier, skipDisableCommandTests: true
        ))
        let found = SwiftLintTestHelpers.violations(Example(code), config: config)
        XCTAssertEqual(found.map(\.location.line), [3])
    }
}
