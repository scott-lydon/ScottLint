import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevLowerStackTracesInExtensionsRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_lower_stack_traces_in_extensions",
        name: "Lower Stack Traces In Extensions",
        description: "Move this implementation to an extension because all of the lines are using properties and methods of single object.",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    func getInfo() -> String {
                        let prop = Propiate()
                        prop.doStuff()
                        prop.doMoreStuff()
                        return prop.string
                    }
                    """)
        ],
        triggeringExamples: [
            Example("""
                    let localValue = 10
                    func getInfo2() -> String {
                        let prop = Propiate()
                        prop.doStuff()
                        prop.doMoreStuff()
                        return prop.string + "\\(localValue)\"
                    }
                    """)
        ]
    )
    
}

private extension SwiftLintDevLowerStackTracesInExtensionsRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
                        
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(FunctionDeclSyntax.self, StructDeclSyntax.self, ClassDeclSyntax.self)
        }
        
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {

            let identifiersInfo = IdentifierNodesCollector(viewMode: .sourceAccurate)
            identifiersInfo.walk(node)
                        
            let outsideIdentifiers = outSideIdentifiers(identifiersInfo: identifiersInfo.nodesInfo)
            
            for nodeInfo in identifiersInfo.nodesInfo {
                let patternName = nodeInfo.patternIdentifierName
                let patternNameText = patternName.identifier.text
                
                let memberCalls = memberCalls(node: node,
                                              objectIdentfier: patternNameText)
                
                if memberCalls.isEmpty {
                    continue;
                }
                
                let declContainedNode = containedInOutSideIdentifiers(nodes: nodeInfo.expressionIdentifiers,
                                                                      outSiders: outsideIdentifiers)
                
                var memberContainedNode: IdentifierExprSyntax?
                if declContainedNode == nil {
                    for memberCall in memberCalls {
                        let collector = IdentifierExprsCollector(viewMode: .sourceAccurate)
                        collector.walk(memberCall)
                        
                        let containedNode = containedInOutSideIdentifiers(nodes: collector.nodes,
                                                                          outSiders: outsideIdentifiers)
                        if containedNode != nil {
                            memberContainedNode = containedNode
                            break;
                        }
                    }
                }
                
                //No outside identifier is used then its a violation
                if declContainedNode == nil && memberContainedNode == nil {
                    violations.append(memberCalls.last!.positionAfterSkippingLeadingTrivia)
                }
            }
            
            return .visitChildren
        }
        
        //Any declaration utilizing out of the scop identifier will be considered as outside
        func outSideIdentifiers(identifiersInfo: [IdentifierInfo]) -> [String] {
            
            let patternIdentifiers = identifiersInfo.map({$0.patternIdentifierName})
            var outsideIdentifiers: [String] = []
            for nodeInfo in identifiersInfo {
                let patternName = nodeInfo.patternIdentifierName
                let expressionIdentifiers = nodeInfo.expressionIdentifiers
                for exprId in expressionIdentifiers {
                    let contain = patternIdentifiers.contains { patternIdentifier in
                        return patternIdentifier.identifier.text == exprId.identifier.text
                    }
                    
                    if !contain {
                        outsideIdentifiers.append(patternName.identifier.text)
                    }
                }
            }
            
            return outsideIdentifiers
        }
        
        func containedInOutSideIdentifiers(nodes: [IdentifierExprSyntax],
                                           outSiders: [String]) -> IdentifierExprSyntax? {
            return nodes.first { exprId in
                let text = outSiders.first { text in
                    return exprId.identifier.text == text
                }
                
                return text != nil
            }
        }
        
        func memberCalls(node: FunctionDeclSyntax,
                         objectIdentfier: String) -> [MemberAccessExprSyntax] {
            let memberCallCollector = FunctionCallExprsVisitor(viewMode: .sourceAccurate)
            memberCallCollector.objectIdentfier = objectIdentfier
            memberCallCollector.walk(node)
            
            let returnMemberCallCollector = ReturnExpressionIdentifiersVisitor(viewMode: .sourceAccurate)
            returnMemberCallCollector.objectIdentfier = objectIdentfier
            returnMemberCallCollector.walk(node)
            
            return memberCallCollector.nodes + returnMemberCallCollector.nodes
        }
    }
    
    final class IdentifierInfo {
        let patternIdentifierName: IdentifierPatternSyntax
        var expressionIdentifiers: [IdentifierExprSyntax] = []
        
        init(patternIdentifierName: IdentifierPatternSyntax) {
            self.patternIdentifierName = patternIdentifierName
        }
        
        func appendExpress(expr: IdentifierExprSyntax) {
            expressionIdentifiers.append(expr)
        }
    }

    /// Collects identifiers; it reports nothing, so it is a plain SyntaxVisitor rather
    /// than a ViolationsSyntaxVisitor, whose initializer needs a configuration and a file.
    final class IdentifierNodesCollector: SyntaxVisitor {
        var nodesInfo: [IdentifierInfo] = []
            
        private var currentNodeInfo: IdentifierInfo?
        
        override func visit(_ node: IdentifierPatternSyntax) -> SyntaxVisitorContinueKind {
            let info = IdentifierInfo(patternIdentifierName: node)
            
            currentNodeInfo = info
            nodesInfo.append(info)
            
            return .visitChildren
        }
        
        override func visit(_ node: IdentifierExprSyntax) -> SyntaxVisitorContinueKind {
            let parent = node.parent
            
            let functionCallExpr = parent?.as(FunctionCallExprSyntax.self)
            let identifierExpr = functionCallExpr?.calledExpression.as(IdentifierExprSyntax.self)
            
            //Skip Initializer type identifier
            if identifierExpr == nil,
               let currentNodeInfo = currentNodeInfo {
                currentNodeInfo.appendExpress(expr: node)
            }
            
            return .skipChildren
        }
    }

    final class IdentifierExprsCollector: SyntaxVisitor {
        
        var nodes: [IdentifierExprSyntax] = []
        
        override func visit(_ node: IdentifierExprSyntax) -> SyntaxVisitorContinueKind {
            let parent = node.parent
            
            let functionCallExpr = parent?.as(FunctionCallExprSyntax.self)
            let identifierExpr = functionCallExpr?.calledExpression.as(IdentifierExprSyntax.self)
            
            //Skip Initializer type identifier
            if identifierExpr == nil {
                nodes.append(node)
            }
            
            return .skipChildren
        }
    }

    final class MemberAccessExprsCollector: SyntaxVisitor {
        var nodes: [MemberAccessExprSyntax] = []
        
        var objectIdentfier: String = ""
        
        override func visit(_ node: MemberAccessExprSyntax) -> SyntaxVisitorContinueKind {
            if let baseIdentifier = node.base?.as(IdentifierExprSyntax.self),
               baseIdentifier.identifier.text == objectIdentfier {
                nodes.append(node)
            }
            return .skipChildren
        }
    }

    final class FunctionCallExprsVisitor: SyntaxVisitor {
        var objectIdentfier: String = ""
        
        var nodes: [MemberAccessExprSyntax] = []
        
        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            
            let collector = MemberAccessExprsCollector(viewMode: .sourceAccurate)
            collector.objectIdentfier = objectIdentfier
            collector.walk(node)
            
            nodes.append(contentsOf: collector.nodes)
            
            return .skipChildren
        }
        
        
    }

    final class ReturnExpressionIdentifiersVisitor: SyntaxVisitor {
        var objectIdentfier: String = ""
        var nodes: [MemberAccessExprSyntax] = []
            
        override func visit(_ node: ReturnStmtSyntax) -> SyntaxVisitorContinueKind {
            let collector = MemberAccessExprsCollector(viewMode: .sourceAccurate)
            collector.objectIdentfier = objectIdentfier
            collector.walk(node)
            
            nodes.append(contentsOf: collector.nodes)
            
            return .skipChildren
        }
    }
}
