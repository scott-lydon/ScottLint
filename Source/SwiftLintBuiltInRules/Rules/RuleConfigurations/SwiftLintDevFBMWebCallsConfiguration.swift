import SwiftLintCore

@AutoApply
struct SwiftLintDevFBMWebCallsConfiguration: SeverityBasedRuleConfiguration {
    typealias Parent = SwiftLintDevFBMWebCallsRule

    @ConfigurationElement(key: "severity")
    private(set) var severityConfiguration = SeverityConfiguration<Parent>(.error)

    /// Names that hold the base address of our own server. A value built from one of these, or from a local
    /// copy of one, is aimed at our server.
    @ConfigurationElement(key: "server_base_identifiers")
    private(set) var serverBaseIdentifiers: Set<String> = [
        "baseURLString",
        "serverBaseURL",
        "defaultEndpoint",
        "baseURL",
    ]

    /// Host fragments of our own server. A literal `https://<host>/<path>` whose host contains one of these is a
    /// hand-written address on our server. Every other host is external and never flagged.
    @ConfigurationElement(key: "server_hosts")
    private(set) var serverHosts: Set<String> = ["map-mates-api"]

    /// Paths that may be written by hand on both sides: infrastructure no client contract describes, and the
    /// folders `FileMiddleware` serves out of `Public/`. Matched against the start of the path, so `.well-known`
    /// covers `.well-known/apple-app-site-association`.
    @ConfigurationElement(key: "allowed_paths")
    private(set) var allowedPaths: Set<String> = [
        "health",
        "healthz",
        "favicon.ico",
        "robots.txt",
        ".well-known",
        "apple-app-site-association",
        "assets",
        "images",
        "venueVideos",
    ]

    /// A path whose last component ends in one of these is a static file `FileMiddleware` serves, not a route.
    @ConfigurationElement(key: "static_file_extensions")
    private(set) var staticFileExtensions: Set<String> = [
        "css", "gif", "html", "ico", "jpeg", "jpg", "js", "json", "m4v", "mov", "mp4", "pdf", "png", "svg", "txt",
        "webp", "woff", "woff2",
    ]

    /// Folders where `Request(path:method:)` contracts are supposed to be declared: the AkinFrontBackModels
    /// sources. A contract declared anywhere else is flagged.
    @ConfigurationElement(key: "contract_paths")
    private(set) var contractPaths: [String] = ["Sources/FrontBackModels/"]
}
