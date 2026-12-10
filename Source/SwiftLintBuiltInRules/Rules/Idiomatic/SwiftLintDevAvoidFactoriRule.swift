import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevAvoidFactoriRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_avoid_factory",
        name: "Avoid Factory",
        description: "Avoid key factory, instead use initializers, static var and static function to create instances",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("protocol Shape { }"),
            Example("class Circle: Shape { }"),
            Example("struct Rectangle: Shape { }"),
            Example("var fact: String = \"\""),
            Example("var story: String = \"\""),
        ],
        triggeringExamples: [
            Example("class Shape↓Factory { }"),
            Example("struct Shape↓Factory { }"),
            Example("struct Rectangle: Shape { }"),
            Example("var ↓build: String = \"\""),
        ]
    )

}

private extension SwiftLintDevAvoidFactoriRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(ProtocolDeclSyntax.self,
                              StructDeclSyntax.self,
                              ClassDeclSyntax.self,
                              VariableDeclSyntax.self)
        }
        
        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if hasTermFactory(name: name) {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
        
        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if hasTermFactory(name: name) {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
        
        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text.lowercased()
            if hasTermFactory(name: name) {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
        
        override func visitPost(_ node: IdentifierPatternSyntax) {
            if node.identifier.text.lowercased().hasPrefix("build") {
                violations.append(node.identifier.positionAfterSkippingLeadingTrivia)
            }
        }
        
        func hasTermFactory(name: String) -> Bool {
            return name.contains("factory")
        }
    }
}
