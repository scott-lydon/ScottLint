import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevMoreThanOneStoredPropertyRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_more_than_one_stored_property",
        name: "More Than One Stored Property",
        description: "Classes and structs must have more than one stored property",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    struct Car {
                        var color: UIColor
                        var transmission: String
                    }
                    """),
            Example("""
                    class TV {
                        var screen: String = ""
                        var pixelCount: Int = 9
                    }
                    """),

            Example("""
                    class Fine {
                        var a: Int = 0
                        var b: Int = 0
                        func test() {
                            var local = 1
                            var other = 2
                            var third = 3
                        }
                    }
                    """),
            Example("""
                    struct CreateItems: Migration {
                        func prepare(on database: Database) -> EventLoopFuture<Void> { fatalError() }
                        func revert(on database: Database) -> EventLoopFuture<Void> { fatalError() }
                    }
                    """),
            Example("""
                    struct AddFlag: AsyncMigration {
                        let column = "flag"
                        func prepare(on database: Database) async throws {}
                        func revert(on database: Database) async throws {}
                    }
                    """),
            Example("""
                    final class SampleTests: XCTestCase {
                        func testExample() {}
                    }
                    """),
            Example("""
                    final class AppSampleTests: XCTestCase {
                        var app: Application!
                        func testExample() {}
                    }
                    """),
        ],
        triggeringExamples: [
            Example("""
                    struct Car {
                        var color: UIColor
                    }
                    """),
            Example("""
                    class TVE {
                        var screen: String = ""
                    }
                    """),
            Example("""
                    class Bad {

                      func test1() {
                      }

                      func test2() {
                      }
                    }
                    """),

            Example("""
                    class OnlyLocals {
                        func test() {
                            var local = 1
                            var other = 2
                        }
                    }
                    """),
        ]
    )

}

private extension SwiftLintDevMoreThanOneStoredPropertyRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(StructDeclSyntax.self,
                              ClassDeclSyntax.self)
        }
        
        override func visit(_ node: ClassDeclSyntax) -> SyntaxVisitorContinueKind {
            if !isExempt(inheritanceClause: node.inheritanceClause) {
                checkVariableDeclarations(node: node)
            }
            return .visitChildren
        }
        
        override func visit(_ node: StructDeclSyntax) -> SyntaxVisitorContinueKind {
            if !isExempt(inheritanceClause: node.inheritanceClause) {
                checkVariableDeclarations(node: node)
            }
            return .visitChildren
        }

        private func isExempt(inheritanceClause: TypeInheritanceClauseSyntax?) -> Bool {
            guard let inheritedTypes = inheritanceClause?.inheritedTypeCollection else {
                return false
            }
            // Migrations and XCTestCase subclasses have their shape set by the framework.
            let exemptTypes: Set<String> = ["Migration", "AsyncMigration", "XCTestCase"]
            return inheritedTypes.contains { syntax in
                if let simple = syntax.typeName.as(SimpleTypeIdentifierSyntax.self) {
                    return exemptTypes.contains(simple.name.text)
                }
                if let member = syntax.typeName.as(MemberTypeIdentifierSyntax.self) {
                    return exemptTypes.contains(member.name.text)
                }
                return false
            }
        }
        
        func checkVariableDeclarations(node: SyntaxProtocol) {
            let visitor = VariableDeclVisitor(viewMode: .sourceAccurate)
            visitor.walk(node)
            
            if visitor.varDeclarations.count < 2 {
                violations.append(node.positionAfterSkippingLeadingTrivia)
            }
        }
    }
    
    final class VariableDeclVisitor: SyntaxVisitor {
        var varDeclarations: [VariableDeclSyntax] = []
        
        override func visit(_ node: VariableDeclSyntax) -> SyntaxVisitorContinueKind {
            
            let codeBlockVisitor = CodeBlockSyntaxVisitor(viewMode: .sourceAccurate)
            codeBlockVisitor.walk(node)
            
            let accessorBlockVisitor = AccessorBlockSyntaxVisitor(viewMode: .sourceAccurate)
            accessorBlockVisitor.walk(node)
                        
            let accessorBlocks = accessorBlockVisitor.accessorBlocks
            guard accessorBlocks.isEmpty else {
                let getter = accessorBlocks.first?.getAccessor
                let setter = accessorBlocks.first?.setAccessor
                
                let isReadOnly = getter != nil && setter == nil
                if !isReadOnly {
                    varDeclarations.append(node)
                }
                
                return .skipChildren
            }
            
            let codeBlocks = codeBlockVisitor.codeBlocks
            guard codeBlocks.isEmpty else {
                return .skipChildren
            }
            
            varDeclarations.append(node)
            
            return .skipChildren
        }

        // Locals inside functions and closures are not stored properties.
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            return .skipChildren
        }
        override func visit(_ node: InitializerDeclSyntax) -> SyntaxVisitorContinueKind {
            return .skipChildren
        }
        override func visit(_ node: DeinitializerDeclSyntax) -> SyntaxVisitorContinueKind {
            return .skipChildren
        }
        override func visit(_ node: SubscriptDeclSyntax) -> SyntaxVisitorContinueKind {
            return .skipChildren
        }
        override func visit(_ node: ClosureExprSyntax) -> SyntaxVisitorContinueKind {
            return .skipChildren
        }
    }
    
    final class CodeBlockSyntaxVisitor: SyntaxVisitor {
        var codeBlocks: [CodeBlockSyntax] = []
        
        override func visit(_ node: CodeBlockSyntax) -> SyntaxVisitorContinueKind {
            codeBlocks.append(node)
            return .skipChildren
        }
    }
    
    final class AccessorBlockSyntaxVisitor: SyntaxVisitor {
        var accessorBlocks: [AccessorBlockSyntax] = []
        
        override func visit(_ node: AccessorBlockSyntax) -> SyntaxVisitorContinueKind {
            accessorBlocks.append(node)
            return .skipChildren
        }
    }
}
