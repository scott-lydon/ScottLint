import Foundation
import SwiftSyntax

/// When we own both ends of a web call, its route is an AkinFrontBackModels `Request<Payload, Response>` contract:
/// the server registers it (`Request.x.register(app:handler:)`) and the client calls it (`Request.x.taskIt(...)`,
/// `URLRequest.venueLookup(contract, payload:)`). A path written by hand on either side compiles, and a rename on the
/// other side then turns into a 404 at runtime.
///
/// Server (Vapor):
/// - `routes.get("a", ":id", use: h)`, `app.post("a") { ... }`, `group.on(.PUT, "a", use: h)`: a route registered
///   with a string path component (a string literal, `PathComponent(stringLiteral:)` or `.constant("a")`).
/// - `routes.grouped("api")`, `routes.group("a") { ... }`: a string path prefix.
///
/// Client:
/// - `"\(baseURLString)/employeeLeaderboard"`: an address built from our server's base address plus a written path.
/// - `host + "/appClips/referral"`: the same with `+`.
/// - `serverBaseURL.appendingPathComponent("appClips")`, `.appending(path: "a")`: the same with `URL` methods.
/// - `"https://map-mates-api-production.up.railway.app/appClips"`: a literal address on our server with a path.
/// - `post(payload, to: "employeeLeaderboard")`: a hand-written route handed to a sender.
/// - `Request(path: "api/x", method: .post)`: a contract declared outside AkinFrontBackModels.
///
/// "Our server" is recognized by name, never guessed: `server_base_identifiers` (and any local value built from one,
/// such as `var host = baseURLString` or a parameter defaulting to one) and `server_hosts`. Every other host is
/// external (Google, Apple, CDNs) and never flagged. `allowed_paths` lists infrastructure paths (`health`,
/// `.well-known`) and the `Public/` folders `FileMiddleware` serves (`venueVideos`, `images`); a path ending in a
/// `static_file_extensions` extension (`terms.html`, `index.json`) is a static file, not a route. Both stay
/// hand-written. Anything else that must stay hand-written (a webhook a third party calls,
/// a page a browser opens) takes `// swiftlint:disable:next swiftlint_dev_fbm_web_calls - <who calls it>`.
///
/// Test files are not checked (see `SwiftLintDevRecursiveNamesRule.isTestFile(path:)`).
@SwiftSyntaxRule
struct SwiftLintDevFBMWebCallsRule: Rule {
    var configuration = SwiftLintDevFBMWebCallsConfiguration()

    static let description = RuleDescription(
        identifier: "swiftlint_dev_fbm_web_calls",
        name: "AkinFrontBackModels Web Calls",
        description: "When we own both the client and the server, a web call goes through an AkinFrontBackModels "
            + "Request contract, never a hand-written path",
        kind: .idiomatic,
        nonTriggeringExamples: [
            // Server: registered through the contract.
            Example("""
                    func boot(routes: RoutesBuilder) throws {
                        VenueLogoRequest.venueLogo.register(app: routes, handler: Handler.venueLogo)
                    }
                    """),
            // Server: middleware groups and parameter reads take no path.
            Example("""
                    let api = routes.grouped(RequireAccessTokenMiddleware())
                    let id = request.parameters.get("id")
                    let key = Environment.get("GOOGLE_API_KEY")
                    """),
            // Server: health checks are allowed by default.
            Example("""
                    routes.get("health") { _ in HTTPStatus.ok }
                    """),
            // Client: calls through the contract.
            Example("""
                    Request.trackEvents.taskIt(payload: events) { _ in }
                    let request = try URLRequest.venueLookup(VenueLogoRequest.venueLogo, payload: payload, host: baseURLString)
                    """),
            // Client: the contract's own path appended to our base is the contract client itself.
            Example("""
                    let url = baseURL.appendingPathComponent(contract.path)
                    """),
            // Client: external hosts are never flagged.
            Example("""
                    let url = URL(string: "https://places.googleapis.com/v1/places:searchText")!
                    let store = URL(string: "https://apps.apple.com/app/id1459835437")!
                    var request = URLRequest(url: url)
                    """),
            // Client: a base address on its own, without a path, is configuration.
            Example("""
                    enum VenueLookupHost {
                        static var baseURLString: String {
                            "https://map-mates-api-production.up.railway.app"
                        }
                    }
                    let components = URL(string: baseURLString).flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }
                    """),
            // Client: a base name bound to an external literal is external in that file.
            Example("""
                    let baseURL = URL(string: "https://maps.googleapis.com")!
                    let geocode = baseURL.appendingPathComponent("maps/api/geocode/json")
                    """),
            // Client: the warm-up ping is an allowed path.
            Example("""
                    func warmUp(endpoint: () -> URL = { UserDefaults.standard.serverBaseURL }) {
                        let base = endpoint()
                        var request = URLRequest(url: base.appendingPathComponent("health"))
                    }
                    """),
            // Static files FileMiddleware serves out of Public/ are not routes.
            Example("""
                    static var videoBaseURLString: String { "\\(baseURLString)/venueVideos" }
                    let index = URL(string: "\\(videoBaseURLString)/index.json")
                    let clip = URL(string: "\\(videoBaseURLString)/\\(filename)")
                    let terms = URL(string: "\\(VenueBranchViewModel.baseURLString)/terms.html")
                    let logo = "https://map-mates-api-production.up.railway.app/images/mapmates-email-logotype@2x.png"
                    """),
            // A file path, not a web address.
            Example("""
                    let file = FileManager.default.temporaryDirectory.appendingPathComponent("akin-flag-requests.log")
                    MainThreadStallMonitor.reportResponse(to: "\\(label) field focus")
                    """),
        ],
        triggeringExamples: [
            Example("""
                    routes.↓get("venueLogoImage", ":imageID", use: Handler.venueLogoImage)
                    """),
            Example("""
                    app.↓post("api", "notifications", "appstore") { req async throws -> HTTPStatus in .ok }
                    """),
            Example("""
                    group.↓on(.PUT, "schedule", use: Handler.updateSchedule)
                    """),
            Example("""
                    let api = routes.↓grouped("api").grouped(RequireAccessTokenMiddleware())
                    """),
            Example("""
                    routes.↓get(PathComponent(stringLiteral: "venueBadges"), use: Handler.badge)
                    """),
            Example("""
                    static var apiRoot: String { ↓"\\(baseURLString)/api" }
                    let url = URL(string: ↓"\\(apiRoot)/employeeLeaderboard")
                    """),
            Example("""
                    static func url(baseURLString: String = VenueLookupHost.baseURLString) -> URL? {
                        var host = baseURLString
                        return URLComponents(string: host + ↓"/appClips/referral/venueToUser")?.url
                    }
                    """),
            Example("""
                    let link = UserDefaults.standard.serverBaseURL
                        .↓appendingPathComponent("appClips")
                        .appendingPathComponent("referral")
                    """),
            Example("""
                    let terms = BuildSource.buildSource.defaultEndpoint.↓appending(path: "terms")
                    """),
            Example("""
                    let link = ↓"https://map-mates-api-production.up.railway.app/appClips/referral/venueToUser"
                    """, testWrappingInString: false),
            Example("""
                    VenueBranchViewModel.post(place, to: ↓"employeeLeaderboard") { _ in }
                    """),
            Example("""
                    static let legacyVerifyEmailCode = VerifyEmailCodeRequest(
                        path: ↓"api/verifyEmailCode", method: .post, assertHasAccessToken: false
                    )
                    """),
        ]
    )
}

private extension SwiftLintDevFBMWebCallsRule {
    static let fix = "Define the route as an AkinFrontBackModels Request and "

    static let routeMethods: Set<String> = ["get", "post", "put", "patch", "delete", "on"]
    static let groupMethods: Set<String> = ["grouped", "group"]
    static let pathAppendMethods: Set<String> = ["appendingPathComponent", "appending"]
    static let pathAppendLabels: Set<String?> = [nil, "path", "component", "components"]
    static let senderNames: Set<String> = ["post", "get", "put", "patch", "delete", "send", "request", "fetch", "call"]
    static let senderLabels: Set<String> = ["to", "route", "endpoint"]
    static let addressTypes: Set<String> = [
        "String", "String?", "URL", "URL?", "URLComponents", "URLComponents?",
    ]

    /// A name bound to a value somewhere in the file: a property, local, optional binding or parameter default.
    struct Binding {
        let name: String
        let value: Syntax
        let holdsAddress: Bool
    }

    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        /// Base names in effect for this file: the configured ones, minus any bound to an external literal here.
        private var bases: Set<String> = []
        /// Names bound, in this file, to a value built from a base name.
        private var aliases: Set<String> = []
        private var reported: Set<AbsolutePosition> = []

        override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
            if SwiftLintDevRecursiveNamesRule.isTestFile(path: file.path) {
                return .skipChildren
            }
            resolveNames(in: node)
            return .visitChildren
        }

        // MARK: Server

        override func visitPost(_ node: FunctionCallExprSyntax) {
            guard let member = node.calledExpression.as(MemberAccessExprSyntax.self) else {
                checkClientCall(node)
                return
            }
            let method = member.declName.baseName.text
            let components = Self.isRouteBuilderCall(node, method: method) ? Self.literalPathComponents(of: node) : []
            if components.isEmpty == false {
                let path = components.joined(separator: "/")
                if isAllowed(path) == false {
                    report(
                        at: member.declName.baseName.positionAfterSkippingLeadingTrivia,
                        "Route registered with the hand-written path \"\(path)\". " + SwiftLintDevFBMWebCallsRule.fix
                            + "register it through the contract (`<Contract>.register(app: routes, handler:)`)"
                    )
                }
                return
            }
            checkPathAppend(node, member: member)
            checkClientCall(node)
        }

        static func isRouteBuilderCall(_ node: FunctionCallExprSyntax, method: String) -> Bool {
            if groupMethods.contains(method) {
                return true
            }
            guard routeMethods.contains(method) else {
                return false
            }
            let hasHandler = node.arguments.contains { $0.label?.text == "use" }
            return hasHandler || node.trailingClosure != nil
        }

        /// The path components of a route call, or none when not one of them is a string: `"a"`,
        /// `PathComponent(stringLiteral: "a")` and `.constant("a")` are strings, and any other path argument
        /// (a contract's `path`, `.catchall`) shows as `\(…)`. `.on(.GET, ...)`'s method is not a path.
        static func literalPathComponents(of node: FunctionCallExprSyntax) -> [String] {
            var hasString = false
            let components = node.arguments.compactMap { argument -> String? in
                guard argument.label == nil else {
                    return nil
                }
                if let text = stringPathComponent(argument.expression) {
                    hasString = true
                    return text
                }
                if let member = argument.expression.as(MemberAccessExprSyntax.self), member.base == nil,
                   member.declName.baseName.text.allSatisfy(\.isUppercase) {
                    return nil
                }
                return "\\(…)"
            }
            return hasString ? components : []
        }

        static func stringPathComponent(_ expression: ExprSyntax) -> String? {
            if let literal = expression.as(StringLiteralExprSyntax.self) {
                return literal.placeholderText
            }
            guard let call = expression.as(FunctionCallExprSyntax.self),
                  let first = call.arguments.first,
                  let literal = first.expression.as(StringLiteralExprSyntax.self) else {
                return nil
            }
            let name = (call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text)
                ?? (call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text)
            let isComponent = (name == "PathComponent" && first.label?.text == "stringLiteral")
                || (name == "constant" && first.label == nil)
            return isComponent ? literal.placeholderText : nil
        }

        // MARK: Client

        /// `serverBaseURL.appendingPathComponent("a")`. One finding per chain: the call nearest the base reports.
        private func checkPathAppend(_ node: FunctionCallExprSyntax, member: MemberAccessExprSyntax) {
            guard let path = Self.appendedLiteralPath(of: node, member: member),
                  let base = member.base,
                  references(base) else {
                return
            }
            if let inner = base.as(FunctionCallExprSyntax.self),
               let innerMember = inner.calledExpression.as(MemberAccessExprSyntax.self),
               Self.appendedLiteralPath(of: inner, member: innerMember) != nil {
                return
            }
            guard isAllowed(path) == false else {
                return
            }
            report(
                at: member.declName.baseName.positionAfterSkippingLeadingTrivia,
                "Address on our server built by hand (`\(member.declName.baseName.text)(\"\(path)\")`). "
                    + SwiftLintDevFBMWebCallsRule.fix + "call it through the contract"
            )
        }

        static func appendedLiteralPath(of node: FunctionCallExprSyntax, member: MemberAccessExprSyntax) -> String? {
            guard pathAppendMethods.contains(member.declName.baseName.text),
                  node.arguments.count == 1,
                  let argument = node.arguments.first,
                  pathAppendLabels.contains(argument.label?.text),
                  let literal = argument.expression.as(StringLiteralExprSyntax.self) else {
                return nil
            }
            return literal.placeholderText
        }

        /// `post(x, to: "route")` and `Request(path: "route", method: .post)`.
        private func checkClientCall(_ node: FunctionCallExprSyntax) {
            let callee = Self.calleeName(of: node.calledExpression)
            if let callee, SwiftLintDevFBMWebCallsRule.senderNames.contains(callee) {
                for argument in node.arguments {
                    guard let label = argument.label?.text, SwiftLintDevFBMWebCallsRule.senderLabels.contains(label),
                          let literal = argument.expression.as(StringLiteralExprSyntax.self),
                          Self.looksLikeRoute(literal.placeholderText),
                          isAllowed(literal.placeholderText) == false else {
                        continue
                    }
                    report(
                        at: literal.positionAfterSkippingLeadingTrivia,
                        "Hand-written route \"\(literal.placeholderText)\" handed to `\(callee)`. "
                            + SwiftLintDevFBMWebCallsRule.fix + "call it through the contract"
                    )
                }
            }
            let hasMethod = node.arguments.contains { $0.label?.text == "method" }
            guard hasMethod, isContractFolder == false,
                  let pathArgument = node.arguments.first(where: { $0.label?.text == "path" }),
                  let literal = pathArgument.expression.as(StringLiteralExprSyntax.self) else {
                return
            }
            report(
                at: literal.positionAfterSkippingLeadingTrivia,
                "Request contract declared outside AkinFrontBackModels (path \"\(literal.placeholderText)\"). "
                    + SwiftLintDevFBMWebCallsRule.fix + "call it through the contract"
            )
        }

        private var isContractFolder: Bool {
            guard let path = file.path else {
                return false
            }
            return configuration.contractPaths.contains { path.contains($0) }
        }

        static func calleeName(of expression: ExprSyntax) -> String? {
            if let reference = expression.as(DeclReferenceExprSyntax.self) {
                return reference.baseName.text
            }
            return expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
        }

        static func looksLikeRoute(_ text: String) -> Bool {
            text.range(of: #"^/?[A-Za-z][A-Za-z0-9_\-]*(/[A-Za-z0-9_:\-.]+)*/?$"#, options: .regularExpression) != nil
        }

        /// `"\(baseURLString)/a"` and `"https://<our host>/a"`.
        override func visitPost(_ node: StringLiteralExprSyntax) {
            checkInterpolatedBase(node)
            checkLiteralOurHost(node)
        }

        private func checkInterpolatedBase(_ node: StringLiteralExprSyntax) {
            guard let path = pathAfterBase(in: node), isAllowed(path) == false else {
                return
            }
            report(
                at: node.positionAfterSkippingLeadingTrivia,
                "Address on our server built by hand (\"…/\(path)\"). " + SwiftLintDevFBMWebCallsRule.fix
                    + "call it through the contract"
            )
        }

        /// The path written after a base name in `"\(base)/a/b"`, or nil when the literal does not start a path
        /// after a base name.
        private func pathAfterBase(in node: StringLiteralExprSyntax) -> String? {
            var afterBase: String?
            for segment in node.segments {
                if let expression = segment.as(ExpressionSegmentSyntax.self) {
                    if afterBase != nil {
                        afterBase? += "\\(…)"
                    } else if references(expression.expressions) {
                        afterBase = ""
                    }
                } else if let text = segment.as(StringSegmentSyntax.self)?.content.text, afterBase != nil {
                    afterBase? += text
                }
            }
            guard let afterBase, afterBase.hasPrefix("/"), afterBase.count > 1 else {
                return nil
            }
            return String(afterBase.dropFirst())
        }

        private func checkLiteralOurHost(_ node: StringLiteralExprSyntax) {
            let text = node.placeholderText
            guard let match = text.range(of: #"https?://[^/\s"]+(/[^\s"]*)?"#, options: .regularExpression) else {
                return
            }
            let address = String(text[match])
            let afterScheme = address.components(separatedBy: "://").dropFirst().joined(separator: "://")
            let host = afterScheme.prefix { $0 != "/" }.lowercased()
            let path = afterScheme.drop { $0 != "/" }.drop { $0 == "/" }
            guard isOurHost(host), path.isEmpty == false, isAllowed(String(path)) == false else {
                return
            }
            report(
                at: node.positionAfterSkippingLeadingTrivia,
                "Hand-written address on our server (\"\(address)\"). " + SwiftLintDevFBMWebCallsRule.fix
                    + "call it through the contract"
            )
        }

        /// `host + "/appClips"`.
        override func visitPost(_ node: SequenceExprSyntax) {
            let elements = Array(node.elements)
            for index in elements.indices.dropFirst(2) {
                guard let op = elements[index - 1].as(BinaryOperatorExprSyntax.self), op.operator.text == "+",
                      let literal = elements[index].as(StringLiteralExprSyntax.self),
                      literal.placeholderText.hasPrefix("/"),
                      elements[..<(index - 1)].contains(where: { references($0) }) else {
                    continue
                }
                let path = String(literal.placeholderText.dropFirst())
                guard path.isEmpty == false, isAllowed(path) == false else {
                    continue
                }
                report(
                    at: literal.positionAfterSkippingLeadingTrivia,
                    "Address on our server built by hand (`+ \"/\(path)\"`). " + SwiftLintDevFBMWebCallsRule.fix
                        + "call it through the contract"
                )
            }
        }

        // MARK: Names

        private func report(at position: AbsolutePosition, _ reason: String) {
            guard reported.insert(position).inserted else {
                return
            }
            violations.append(ReasonedRuleViolation(position: position, reason: reason))
        }

        /// An infrastructure path, a `Public/` folder, or a static file (`terms.html`, `index.json`).
        private func isAllowed(_ path: String) -> Bool {
            let trimmed = path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let withoutQuery = trimmed.prefix { $0 != "?" && $0 != "#" }
            if let last = withoutQuery.split(separator: "/").last, let dot = last.lastIndex(of: "."),
               configuration.staticFileExtensions.contains(last[last.index(after: dot)...].lowercased()) {
                return true
            }
            return configuration.allowedPaths.contains { allowed in
                withoutQuery == allowed || withoutQuery.hasPrefix(allowed + "/")
            }
        }

        private func isOurHost(_ host: String) -> Bool {
            configuration.serverHosts.contains { host.contains($0.lowercased()) }
        }

        /// Fills `bases` and `aliases` for this file.
        private func resolveNames(in node: SourceFileSyntax) {
            let bindings = BindingCollector.bindings(in: node)
            let external = bindings.filter { binding in
                configuration.serverBaseIdentifiers.contains(binding.name) && containsExternalAddress(binding.value)
            }
            bases = configuration.serverBaseIdentifiers.subtracting(external.map(\.name))
            var changed = true
            while changed {
                changed = false
                for binding in bindings where binding.holdsAddress
                    && bases.contains(binding.name) == false
                    && aliases.contains(binding.name) == false
                    && references(binding.value)
                    && containsExternalAddress(binding.value) == false
                    && isAllowedFolder(binding.value) == false {
                    aliases.insert(binding.name)
                    changed = true
                }
            }
        }

        /// Whether the value is our base plus an allowed path, such as `"\(baseURLString)/venueVideos"`: names
        /// built on it address static files, not routes.
        private func isAllowedFolder(_ node: Syntax) -> Bool {
            let literals = node.as(StringLiteralExprSyntax.self).map { [$0] }
                ?? StringLiteralCollector.literals(in: node)
            return literals.contains { literal in
                pathAfterBase(in: literal).map(isAllowed) ?? false
            }
        }

        private func containsExternalAddress(_ node: some SyntaxProtocol) -> Bool {
            node.tokens(viewMode: .sourceAccurate).contains { token in
                guard case .stringSegment(let text) = token.tokenKind,
                      let match = text.range(of: #"https?://[^/\s"]+"#, options: .regularExpression) else {
                    return false
                }
                let host = text[match].components(separatedBy: "://").last ?? ""
                return isOurHost(host.lowercased()) == false
            }
        }

        /// Whether `node` reads a base name or an alias. A bare name counts (`baseURLString`, `host`); a member
        /// counts when it is a configured base (`UserDefaults.standard.serverBaseURL`), or an alias read through
        /// `self` or `Self`.
        private func references(_ node: some SyntaxProtocol) -> Bool {
            let finder = ReferenceFinder(bases: bases, aliases: aliases)
            finder.walk(node)
            return finder.found
        }
    }

    final class ReferenceFinder: SyntaxVisitor {
        let bases: Set<String>
        let aliases: Set<String>
        private(set) var found = false

        init(bases: Set<String>, aliases: Set<String>) {
            self.bases = bases
            self.aliases = aliases
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: DeclReferenceExprSyntax) -> SyntaxVisitorContinueKind {
            let name = node.baseName.text
            if let member = node.parent?.as(MemberAccessExprSyntax.self), member.declName.id == node.id {
                let baseText = member.base?.trimmedDescription
                if bases.contains(name) || (aliases.contains(name) && (baseText == "self" || baseText == "Self")) {
                    found = true
                }
            } else if bases.contains(name) || aliases.contains(name) {
                found = true
            }
            return found ? .skipChildren : .visitChildren
        }
    }

    final class BindingCollector: SyntaxVisitor {
        private var bindings: [Binding] = []

        static func bindings(in node: SourceFileSyntax) -> [Binding] {
            let collector = BindingCollector(viewMode: .sourceAccurate)
            collector.walk(node)
            return collector.bindings
        }

        override func visitPost(_ node: PatternBindingSyntax) {
            guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text else {
                return
            }
            let type = node.typeAnnotation?.type
            for value in [node.initializer.map { Syntax($0.value) }, node.accessorBlock.map { Syntax($0) }] {
                if let value {
                    bindings.append(Binding(name: name, value: value, holdsAddress: Self.holdsAddress(type)))
                }
            }
        }

        override func visitPost(_ node: OptionalBindingConditionSyntax) {
            guard let name = node.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                  let value = node.initializer?.value else {
                return
            }
            bindings.append(Binding(
                name: name, value: Syntax(value), holdsAddress: Self.holdsAddress(node.typeAnnotation?.type)
            ))
        }

        /// `self.scanEndpoint = scanEndpoint ?? UserDefaults.standard.serverBaseURL`: the type is declared
        /// elsewhere, so the value counts as an address.
        override func visitPost(_ node: SequenceExprSyntax) {
            let elements = Array(node.elements)
            guard elements.count >= 3, elements[1].is(AssignmentExprSyntax.self) else {
                return
            }
            let target = elements[0]
            let name = target.as(DeclReferenceExprSyntax.self)?.baseName.text
                ?? target.as(MemberAccessExprSyntax.self).flatMap { member in
                    member.base?.trimmedDescription == "self" ? member.declName.baseName.text : nil
                }
            if let name {
                // The whole statement: the value can continue past the first operand (`a ?? b`).
                bindings.append(Binding(name: name, value: Syntax(node), holdsAddress: true))
            }
        }

        override func visitPost(_ node: FunctionParameterSyntax) {
            guard let value = node.defaultValue?.value else {
                return
            }
            let name = (node.secondName ?? node.firstName).text
            bindings.append(Binding(name: name, value: Syntax(value), holdsAddress: Self.holdsAddress(node.type)))
        }

        /// Untyped values, and values typed as an address (`String`, `URL`, `URLComponents`, or a closure returning
        /// one). A `Bool` computed from the base address is not an address.
        static func holdsAddress(_ type: TypeSyntax?) -> Bool {
            guard let type else {
                return true
            }
            let text = type.trimmedDescription.replacingOccurrences(of: "@escaping", with: "")
                .trimmingCharacters(in: .whitespaces)
            if addressTypes.contains(text) {
                return true
            }
            return addressTypes.contains { text.hasSuffix("-> \($0)") }
        }
    }
}

private extension SwiftLintDevFBMWebCallsRule {
    final class StringLiteralCollector: SyntaxVisitor {
        private var literals: [StringLiteralExprSyntax] = []

        static func literals(in node: Syntax) -> [StringLiteralExprSyntax] {
            let collector = StringLiteralCollector(viewMode: .sourceAccurate)
            collector.walk(node)
            return collector.literals
        }

        override func visitPost(_ node: StringLiteralExprSyntax) {
            literals.append(node)
        }
    }
}

private extension StringLiteralExprSyntax {
    /// The literal's text, with `\(…)` standing in for each interpolation.
    var placeholderText: String {
        segments.map { segment in
            segment.as(StringSegmentSyntax.self)?.content.text ?? "\\(…)"
        }.joined()
    }
}
