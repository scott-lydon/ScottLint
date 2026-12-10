import SwiftSyntax
import Foundation

@SwiftSyntaxRule
struct SwiftLintDevComputedPropertyRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_computed_property",
        name: "Computed Property",
        description: "A method that takes no arguments but returns a value, should be a computed property instead.",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    var basic8: Cat8 {
                        Cat8(breed: "-", name: "-")
                    }
                    """),
            Example("""
                    struct Seeded: RandomNumberGenerator {
                        mutating func next() -> UInt64 { 1 }
                    }
                    """),
            Example("""
                    extension SeedDecoder {
                        func unkeyedContainer() throws -> UnkeyedDecodingContainer { fatalError() }
                        func singleValueContainer() throws -> SingleValueDecodingContainer { fatalError() }
                        func superDecoder() throws -> Decoder { fatalError() }
                        func decodeNil() throws -> Bool { false }
                    }
                    """),
            Example("""
                    func next<T: FixedWidthInteger>() -> T { 0 }
                    """),
        ],
        triggeringExamples: [
            Example("""
                    func basic() -> Cat8 {
                        Cat8(breed: "-", name: "-")
                    }
                    """),
            Example("""
                    mutating func nextValue() -> UInt64 { 1 }
                    """),
            Example("""
                    func currentUser() throws -> User { User() }
                    """),
        ]
    )
}

private extension SwiftLintDevComputedPropertyRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            let paramIsEmpty = node.signature.input.parameterList.isEmpty
            if paramIsEmpty && node.signature.output?.returnType != nil
                && isForbiddenAsComputedProperty(node) == false {
                violations.append(node.name.positionAfterSkippingLeadingTrivia)
            }
            
            return .visitChildren
        }

        /// Generic methods and stdlib protocol method requirements cannot be computed properties.
        private func isForbiddenAsComputedProperty(_ node: FunctionDeclSyntax) -> Bool {
            if node.genericParameterClause != nil {
                return true
            }
            let name = node.name.text
            if parameterlessStdlibMethodRequirements.contains(name) {
                return true
            }
            if name == "next" && isRandomNumberGeneratorNext(node) {
                return true
            }
            if let protocols = stdlibProtocolsRequiringMethod[name] {
                let inherited = enclosingInheritedTypeNames(from: Syntax(node))
                return inherited.contains(where: { protocols.contains($0) })
            }
            return false
        }

        private func isRandomNumberGeneratorNext(_ node: FunctionDeclSyntax) -> Bool {
            let isMutating = node.modifiers.contains(keyword: .mutating)
            let returnsUInt64 = node.signature.output?.returnType
                .as(SimpleTypeIdentifierSyntax.self)?.name.text == "UInt64"
            if isMutating && returnsUInt64 {
                return true
            }
            let inherited = enclosingInheritedTypeNames(from: Syntax(node))
            return inherited.contains("RandomNumberGenerator") || inherited.contains("IteratorProtocol")
        }
    }
}

/// Parameterless method names that exist only as stdlib Codable protocol requirements.
private let parameterlessStdlibMethodRequirements: Set<String> = [
    "unkeyedContainer",
    "singleValueContainer",
    "nestedUnkeyedContainer",
    "superDecoder",
    "superEncoder",
    "decodeNil",
]

/// Method names that are only exempt when the enclosing type lists the protocol.
private let stdlibProtocolsRequiringMethod: [String: Set<String>] = [
    "next": ["RandomNumberGenerator", "IteratorProtocol"],
]

private func enclosingInheritedTypeNames(from node: Syntax) -> Set<String> {
    var current: Syntax? = node
    var names: Set<String> = []
    while let syntax = current {
        let clause: TypeInheritanceClauseSyntax?
        if let declaration = syntax.as(StructDeclSyntax.self) {
            clause = declaration.inheritanceClause
        } else if let declaration = syntax.as(ClassDeclSyntax.self) {
            clause = declaration.inheritanceClause
        } else if let declaration = syntax.as(EnumDeclSyntax.self) {
            clause = declaration.inheritanceClause
        } else if let declaration = syntax.as(ExtensionDeclSyntax.self) {
            clause = declaration.inheritanceClause
        } else {
            clause = nil
        }
        if let inheritedTypes = clause?.inheritedTypeCollection {
            for inherited in inheritedTypes {
                if let simple = inherited.typeName.as(SimpleTypeIdentifierSyntax.self) {
                    names.insert(simple.name.text)
                }
                if let member = inherited.typeName.as(MemberTypeIdentifierSyntax.self) {
                    names.insert(member.name.text)
                }
            }
        }
        current = syntax.parent
    }
    return names
}
