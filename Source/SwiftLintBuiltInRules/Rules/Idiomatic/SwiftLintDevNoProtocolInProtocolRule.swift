import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevNoProtocolInProtocolRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_no_protocol_in_protocol",
        name: "Avoid Term Protocol",
        description: "Avoid putting protocol in your protocol's name",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("protocol Identifiable { }")
        ],
        triggeringExamples: [
            Example("protocol API↓Protocol { }")
        ]
    )

}

private extension SwiftLintDevNoProtocolInProtocolRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(ProtocolDeclSyntax.self)
        }
        
        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if hasTermProtocol(name: name) {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
        
        func hasTermProtocol(name: String) -> Bool {
            return name.contains("protocol")
        }
    }
}
