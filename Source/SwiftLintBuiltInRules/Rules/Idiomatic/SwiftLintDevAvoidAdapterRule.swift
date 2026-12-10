import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevAvoidAdapterRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_avoid_adapter",
        name: "Avoid Adapter",
        description: "Avoid key term adapter, instead use descriptive protocol name e.g. Reusable, Identifiable, Testable",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("protocol Identifiable { }")
        ],
        triggeringExamples: [
            Example("protocol Electric↓Adapter { }"),
            Example("protocol Electric↓Adaptor { }")
        ]
    )

}

private extension SwiftLintDevAvoidAdapterRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(ProtocolDeclSyntax.self)
        }
        
        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if name.contains("adapter") || name.contains("adaptor") {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
    }
}
