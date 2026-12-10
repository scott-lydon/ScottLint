import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevNoCoordinatorRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_no_coordinator",
        name: "No Coordinator",
        description: "Avoid using the \"Coordinator\" pattern",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("class Car { }")
        ],
        triggeringExamples: [
            Example("class ↓MainCoordinator { }")
        ]
    )

}

private extension SwiftLintDevNoCoordinatorRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(ProtocolDeclSyntax.self,
                              StructDeclSyntax.self,
                              ClassDeclSyntax.self,
                              VariableDeclSyntax.self)
        }
        
        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if hasTermCoordinator(name: name) {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
        
        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if hasTermCoordinator(name: name) {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
        
        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if hasTermCoordinator(name: name) {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
        
        override func visitPost(_ node: IdentifierPatternSyntax) {
            if node.identifier.text.lowercased().hasPrefix("coordinator") {
                violations.append(node.identifier.positionAfterSkippingLeadingTrivia)
            }
        }
        
        func hasTermCoordinator(name: String) -> Bool {
            return name.contains("coordinator")
        }
    }
}
