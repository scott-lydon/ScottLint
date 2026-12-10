import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevNoSingletonsRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_no_singletons",
        name: "Avoid Singletons",
        description: "Avoid shared state, avoid singletons, put functionality in extensions. Sign in credentials should be saved in keychain.",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    class Test {
                        var thing: String {
                            return UIApplication.shared.className
                        }
                    }

                    extension UIApplication {
                        var className: String {
                            ""
                        }
                    }
                    """)
        ],
        triggeringExamples: [
            Example("""
                    class TheOneAndOnlyKraken {
                        static let sharedInstance = TheOneAndOnlyKraken()
                        private init() { }
                    }
                    """)
        ]
    )

}

private extension SwiftLintDevNoSingletonsRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(ClassDeclSyntax.self)
        }
        
        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            let initializers = node.memberBlock.members.compactMap {
                $0.decl.as(InitializerDeclSyntax.self)
            }
            // A class with no initializer is not a singleton. A class whose EVERY initializer is
            // private cannot be constructed from outside, which is the shape this rule is named
            // for. Written with compactMap and allSatisfy rather than a kind comparison: the old
            // form compared against `.memberDeclListItem`, which survives in swift-syntax 510
            // only as a deprecated alias, and optional-chained a `modifiers` that is no longer
            // optional, so it could not do what it was written to do.
            guard !initializers.isEmpty,
                  initializers.allSatisfy({ $0.modifiers.contains(keyword: .private) }) else {
                return .visitChildren
            }
            violations.append(node.name.positionAfterSkippingLeadingTrivia)
            return .visitChildren
        }
    }
}
