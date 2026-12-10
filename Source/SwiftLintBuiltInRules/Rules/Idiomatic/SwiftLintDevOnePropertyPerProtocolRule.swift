import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevOnePropertyPerProtocolRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_one_property_per_protocol",
        name: "One Property Per Protocol",
        description: "Combine protocols with typealiases instead, and extensions like so: extension first protocol where self: second protocol",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    protocol UIVeeiw2 {
                        var hand: Int { get set }
                    }
                    """),
            Example("""
                    protocol CanMeow {
                        func meow()
                    }
                    """)
        ],
        triggeringExamples: [
            Example("""
                    protocol TwoFunctions {
                        func meow()
                        func bark()
                    }
                    """),
            Example("""
                    protocol OneFuncOneProp {
                        func bark2()
                        var cat: Int { get set }
                    }
                    """),
        ]
    )

}

private extension SwiftLintDevOnePropertyPerProtocolRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(ProtocolDeclSyntax.self)
        }
        
        override func visit(_ node: ProtocolDeclSyntax) -> SyntaxVisitorContinueKind {
            
            // Every member, counted directly. The previous form filtered on
            // `.memberDeclListItem`, a deprecated alias that resolves to
            // `.memberBlockItem` and so matched every member anyway; this says that.
            if node.memberBlock.members.count > 1 {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }
    }
}
