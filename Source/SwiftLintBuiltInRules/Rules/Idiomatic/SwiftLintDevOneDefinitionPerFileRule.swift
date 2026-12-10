import SwiftSyntax
import Foundation

struct SwiftLintDevOneDefinitionPerFileRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)


    static let description = RuleDescription(
        identifier: "swiftlint_dev_one_definition_per_file",
        name: "One Definition Per File",
        description: "Only one type definition per file, unless all definitions are protocols and all are grouped by a type alias",
        kind: .idiomatic,
        nonTriggeringExamples: [
            Example("""
                    protocol CanMeow3 {
                        func meow()
                    }

                    typealias DoesStuff3 = UIVeeiw3 & CanMeow3
                    """),
            Example("""
                    struct Phone {
                        enum Nested {

                        }
                    }
                    """)
        ],
        triggeringExamples: [
            Example("""
                    protocol Bently3 {
                        var cat: Int { get set }
                    }
                    protocol Observer3 { // <- throw an error here
                        var cat: Int { get set }
                    }
                    """),
        ]
    )

    func validate(file: SwiftLintFile) -> [StyleViolation] {
        // Package.swift is a SwiftPM manifest, not an app source file.
        if let path = file.path, path.bridge().lastPathComponent == "Package.swift" {
            return []
        }

        var violations: [StyleViolation] = []
        
        let fileDeclarations = file.structureDictionary.substructure
        let declarations = fileDeclarations.filter({$0.declarationKind != .typealias})
        
        let typeAliasesCompositionIds = file.syntaxTree.statements.compactMap { codeBlockItem -> [SimpleTypeIdentifierSyntax]? in
            let typeAliasDeclSyntax = codeBlockItem.item.as(TypealiasDeclSyntax.self)
            let compositionTypeSyntax = typeAliasDeclSyntax?.initializer.value.as(CompositionTypeSyntax.self)
            
            return compositionTypeSyntax?.elements.compactMap({ element -> SimpleTypeIdentifierSyntax? in
                element.type.as(SimpleTypeIdentifierSyntax.self)
            })
        }
        
        for (index, declaration) in declarations.enumerated() {
            if declaration.declarationKind == .protocol ||
                declaration.declarationKind == .extension {
                
                let typeAliasesCompositionId = typeAliasesCompositionIds.first(where: {$0.contains(where: {$0.name.text == declaration.name})})
                
                let isGrouped = typeAliasesCompositionId != nil
                
                if !isGrouped && index > 0 {
                    let location = Location(file: file, byteOffset: declaration.offset ?? .zero)
                    violations.append(StyleViolation(ruleDescription: Self.description,
                                                     severity: .error,
                                                     location: location,
                                                     reason: Self.description.description))
                    break;
                }
                
            } else if index > 0 {
                let location = Location(file: file, byteOffset: declaration.offset ?? .zero)
                violations.append(StyleViolation(ruleDescription: Self.description,
                                                 severity: .error,
                                                 location: location,
                                                 reason: Self.description.description))
                break;
            }
        }
        
        return violations
    }
}
