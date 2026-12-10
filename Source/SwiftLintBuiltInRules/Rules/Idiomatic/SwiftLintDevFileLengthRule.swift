import SwiftSyntax
import Foundation

struct SwiftLintDevFileLengthRule: Rule {
    
    var configuration = SeverityLevelsConfiguration<Self>(warning: 150, error: 200)
    
    
    static let description = RuleDescription(
        identifier: "swiftlint_dev_file_length",
        name: "File Length",
        description: "Files should not span too many lines.",
        kind: .metrics,
        nonTriggeringExamples: [
            Example(repeatElement("print(\"swiftlint\")\n", count: 149).joined()),
            Example("""
                extension UILabel {
                \(repeatElement("print(\"swiftlint\")\n", count: 300).joined())
                }
                """)
        ],
        triggeringExamples: [
            Example(repeatElement("print(\"swiftlint\")\n", count: 401).joined()),
            Example((repeatElement("print(\"swiftlint\")\n", count: 400) + ["//\n"]).joined()),
            Example(repeatElement("print(\"swiftlint\")\n\n", count: 201).joined())
        ]
    )
    
    func validate(file: SwiftLintFile) -> [StyleViolation] {
        
        let exts = internalExtensionTypeElements(in: file.structureDictionary)
        let ranges = rangesForExtensions(in: file, elements: exts)

        let rangesCount = ranges.reduce(0) { partialResult, range in
            return partialResult + range.count
        }
        
        var violations: [StyleViolation] = []
        
        let lineCount = file.lines.count
        if lineCount - rangesCount > configuration.warning {
            violations.append(violation(in: file,
                                        lineThreshould: configuration.warning,
                                        extRangesCount: rangesCount,
                                        severity: .warning))
        }
        
        if let errorThreshould = configuration.error, lineCount - rangesCount > errorThreshould {
            violations.append(violation(in: file,
                                        lineThreshould: errorThreshould,
                                        extRangesCount: rangesCount,
                                        severity: .error))
        }
        
        return violations
    }
    
    private func internalExtensionTypeElements(in parent: SourceKittenDictionary) -> [SourceKittenDictionary] {
        return parent.substructure.filter({$0.declarationKind == .extension})
    }
    
    private func rangesForExtensions(in file: SwiftLintFile, elements: [SourceKittenDictionary]) -> [ClosedRange<Int>] {
        return elements.compactMap { dict -> ClosedRange<Int>? in
            guard let byteRange = dict.byteRange else {
                return nil
            }
            
            let startLine = Location(file: file, byteOffset: byteRange.location).line
            let endLine = Location(file: file, byteOffset: byteRange.upperBound).line
            
            if let startLine = startLine, let endLine = endLine {
                return startLine...endLine
            }
            
            return nil
        }
    }
    
    private func violation(in file: SwiftLintFile,
                           lineThreshould: Int,
                           extRangesCount: Int,
                           severity: ViolationSeverity) -> StyleViolation {
        
        var location = Location(file: file.path, line: lineThreshould)
        var reason = "File should contain \(lineThreshould) lines or less"
        
        if extRangesCount > 0 {
            let lineCount = file.lines.count
            location = Location(file: file.path, line: lineCount)
            reason = "File should contain \(lineCount) lines or less excluding extensions \(extRangesCount)"
        }
        
        return StyleViolation(ruleDescription: Self.description,
                              severity: severity,
                              location: location,
                              reason: reason)
    }
}
