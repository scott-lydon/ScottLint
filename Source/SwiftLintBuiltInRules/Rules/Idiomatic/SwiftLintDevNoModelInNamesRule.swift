import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevNoModelInNamesRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_no_model_in_names",
        name: "No Model In Names",
        description: "This declaration should contain `Model` in the name",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    struct Cat: Codable {}
                    """),
            Example("""
                    class Terble: UIViewController {}
                    """),
        ],
        triggeringExamples: [
            Example("""
                    class Lady: UIVeeiw {}
                    """),
            Example("""
                    struct Boss {}
                    """),
        ]
    )

}

private extension SwiftLintDevNoModelInNamesRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(ClassDeclSyntax.self, StructDeclSyntax.self)
        }
        
        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            checkForViolation(identifier: node.name,
                              inheritanceClause: node.inheritanceClause)
            return .visitChildren
        }
        
        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            checkForViolation(identifier: node.name,
                              inheritanceClause: node.inheritanceClause)
            return .visitChildren
        }
        
        func checkForViolation(identifier: TokenSyntax, inheritanceClause: TypeInheritanceClauseSyntax?) {
            let name = identifier.text
            
            let collection = inheritanceClause?.inheritedTypeCollection
            let inheritances = collection?.compactMap({ syntax in
                return syntax.typeName.as(SimpleTypeIdentifierSyntax.self)?.name.text
            })
            
            let allowedInheritances = inheritances?.filter({
                $0.hasSuffix("View") ||
                $0.hasSuffix("ViewController") ||
                $0.hasSuffix("ViewRepresentable") ||
                $0.hasSuffix("Codable") ||
                $0.hasSuffix("Observer")
            })
            
            if let allowedInheritances = allowedInheritances {
                if !name.lowercased().hasSuffix("model") &&
                    allowedInheritances.isEmpty {
                    violations.append(identifier.positionAfterSkippingLeadingTrivia)
                }
            }
            
        }
    }
}
