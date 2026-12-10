import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevShallowStackPreferenceRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_shallow_stack_preference",
        name: "Shallow Stack Preference",
        description: "Call is too deep. View models should favor shallow stack traces over theoretical reuse.",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    struct CatViewModel {
                        func zero() {
                            one(2)
                        }

                        func one(_ a: Int) {
                            two()
                        }
                    }
                    """),
        ],
        triggeringExamples: [
            Example("""
                    struct CatViewModel {
                        func zero() {
                            one(2)
                        }

                        func one(_ a: Int) {
                            two()
                        }
                    
                        func two() {
                            three()
                        }

                        func three() {
                            four()
                        }

                        func four() {
                            five()
                        }

                        func five() {

                        }
                    }
                    """),
        ]
    )

}

private extension SwiftLintDevShallowStackPreferenceRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
                
        override var skippableDeclarations: [any DeclSyntaxProtocol.Type] {
            return .allExcept(StructDeclSyntax.self, ClassDeclSyntax.self)
        }
        
        override func visitPost(_ node: StructDeclSyntax) {
            let visitor = CallGraphVisitor(viewMode: .sourceAccurate)
            visitor.walk(node)

            let callGraph = visitor.callGraph
            
            var callStackHeights: [String: Int] = [:]
            computeCallStackHeights(callGraph: callGraph,
                                    nil,
                                    nil,
                                    &callStackHeights)

            reportCallStacksExceedingLimit(callStacks: callStackHeights,
                                           limit: 3,
                                           declarations: visitor.declarations)
        }
        
        func computeCallStackHeights(callGraph: [String: [String]],
                                     _ currentFunction: String? = nil,
                                     _ declarationFunction: String? = nil,
                                     _ visited: inout [String: Int],
                                     _ currentHeight: Int = 0) {
            // If the current function is nil, we start from all roots (functions that don't call others)
            if let currentFunction = currentFunction,
               let declarationFunction {
                // If the function is already visited with a larger or equal height, we don't need to proceed
                if let knownHeight = visited[declarationFunction],
                   knownHeight >= currentHeight {
                    return
                }

                // Mark the current function with the current height
                visited[declarationFunction] = currentHeight

                // Recursive call for all functions that the current function calls
                if let callees = callGraph[currentFunction] {
                    for callee in callees {
                        computeCallStackHeights(callGraph: callGraph,
                                                callee,
                                                declarationFunction,
                                                &visited,
                                                currentHeight + 1)
                    }
                }
            } else {
                // Start the recursion for each function
                for function in callGraph.keys {
                    computeCallStackHeights(callGraph: callGraph,
                                            function,
                                            function,
                                            &visited,
                                            0)
                }
            }
        }
        
        func reportCallStacksExceedingLimit(callStacks: [String: Int],
                                            limit: Int,
                                            declarations: [FunctionDeclSyntax]) {
            for (function, height) in callStacks where height > limit {
                let reason = "Function \(function) exceeds call stack limit with height \(height)"
                
                if let node = declarations.first(where: {$0.resolvedName == function}) {
                    let position = node.positionAfterSkippingLeadingTrivia
                    let violation = ReasonedRuleViolation(position: position,
                                                          reason: reason)
                    violations.append(violation)
                }
            }
        }
    }
    
    final class CallGraphVisitor: SyntaxVisitor {
        var callGraph = [String: [String]]()
        var currentFunction: String?

        var declarations: [FunctionDeclSyntax] = []
        
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            let functionName = node.resolvedName

            currentFunction = functionName
            callGraph[functionName] = []

            declarations.append(node)
            
            return .visitChildren
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            if let functionName = node.resolvedName,
               let currentFunction = currentFunction {
                // Add the called function to the list of functions called by the current function
                callGraph[currentFunction, default: []].append(functionName)
            }
            return .skipChildren
        }

        override func visitPost(_ node: FunctionDeclSyntax) {
            currentFunction = nil
        }
    }
}

fileprivate extension FunctionCallExprSyntax {
    var resolvedName: String? {
        guard let identifier = calledExpression.as(DeclReferenceExprSyntax.self) else {
            return nil
        }
        var name = identifier.baseName.text
        name += "("

        let params = arguments.compactMap { param in
            let label = param.label?.text ?? ""
            let firstName = label.isEmpty ? "_" : label
            return firstName.appending(":")
        }
        
        name += params.joined()
        name += ")"
        return name
    }
}
