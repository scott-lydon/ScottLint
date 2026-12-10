import Foundation
import SwiftSyntax

/// Flags a function whose name is too close to the name of a function defined earlier in the same file.
///
/// - One function definition gets at most one violation. The reason names the most similar earlier function.
/// - Similarity is the longest run of letters both names share, divided by the length of the longer name.
/// - Identical names (`load()` in two types, or the overloads `load(_:)` and `load(from:)`) are intended findings.
/// - Functions inside extensions are compared like any other function.
/// - Test files are not checked (see `isTestFile(path:)`).
@SwiftSyntaxRule
struct SwiftLintDevRecursiveNamesRule: Rule {
    var configuration = SeverityConfiguration<Self>(.error)

    static let description = RuleDescription(
        identifier: "swiftlint_dev_recursive_names",
        name: "Recursive Names",
        description: "A function name is too similar to the name of a function defined earlier in the file",
        kind: .idiomatic,
        nonTriggeringExamples: [
            // `start`, `stop` and `stripe` only share the two letters "st": 40% and 33%.
            Example("""
                    class BrandGlassMotion {
                        func start() {}

                        func stop() {}
                    }

                    struct BrandGlassCard {
                        func stripe() {}
                    }
                    """),
            Example("""
                    extension TestStruct {
                        func zoom() {

                        }

                        func quit() {

                        }
                    }
                    """),
            Example("""
                    struct TestStruct {
                        func getStyle() {}

                        func quit() {}
                    }
                    """),
        ],
        triggeringExamples: [
            // One violation per function, even though getStyles is close to getStyle, and styles is close to both.
            Example("""
                    struct TestStruct {

                        func getStyle() {
                            getStyles()
                        }

                        func ↓getStyles() {
                            styles()
                        }

                        func ↓styles() {

                        }

                    }
                    """),
            // The same name in two types, and an overload, are findings too.
            Example("""
                    struct First {
                        func load() {}
                    }

                    struct Second {
                        func ↓load() {}

                        func ↓load(from url: URL) {}
                    }
                    """),
            // Functions inside extensions are compared as well.
            Example("""
                    struct TestStruct {
                        func getStyle() {}
                    }

                    extension TestStruct {
                        func ↓getStyles() {}
                    }
                    """),
        ]
    )

    /// Test files are exempt: a folder named `Tests` or ending in `Tests` (`AppTests`, `VenueReferralAppClipTests`,
    /// `...UITests`), or a file whose name ends in `Tests.swift` or `Test.swift`. Test names repeat on purpose.
    static func isTestFile(path: String?) -> Bool {
        guard let path else {
            return false
        }
        let components = path.split(separator: "/").map(String.init)
        guard let fileName = components.last else {
            return false
        }
        if fileName.hasSuffix("Tests.swift") || fileName.hasSuffix("Test.swift") {
            return true
        }
        return components.dropLast().contains { $0.hasSuffix("Tests") || $0 == "Test" }
    }
}

private extension SwiftLintDevRecursiveNamesRule {
    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        private var functionNames: [String] = []

        override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
            SwiftLintDevRecursiveNamesRule.isTestFile(path: file.path) ? .skipChildren : .visitChildren
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            let name = node.name.text
            var closest: (name: String, similarity: Double)?

            for earlierName in functionNames {
                let similarity = name.contiguousSimilarity(with: earlierName)
                if similarity > 0.5, similarity > (closest?.similarity ?? 0.5) {
                    closest = (earlierName, similarity)
                }
            }

            if let closest {
                let percent = String(format: "%.f%%", closest.similarity * 100.0)
                let reason = "\(name) is \(percent) similar to \(closest.name). Max allowed similarity is 50%"
                violations.append(ReasonedRuleViolation(
                    position: node.name.positionAfterSkippingLeadingTrivia,
                    reason: reason
                ))
            }

            functionNames.append(name)

            return .visitChildren
        }
    }
}

extension String {
    /// Similarity based on contiguous runs of letters: the length of the longest substring the two names share,
    /// divided by the length of the longer name. Case-insensitive.
    ///
    /// `start` vs `stop` = 2/5 = 40%, `start` vs `stripe` = 2/6 = 33%, `getStyle` vs `getStyles` = 8/9 = 89%.
    func contiguousSimilarity(with other: String) -> Double {
        let first = Array(self.lowercased())
        let second = Array(other.lowercased())
        let longer = max(first.count, second.count)
        guard longer > 0 else {
            return 1.0
        }
        var previousRow = Array(repeating: 0, count: second.count + 1)
        var longest = 0
        for i in first.indices {
            var currentRow = Array(repeating: 0, count: second.count + 1)
            for j in second.indices where first[i] == second[j] {
                currentRow[j + 1] = previousRow[j] + 1
                longest = max(longest, currentRow[j + 1])
            }
            previousRow = currentRow
        }
        return Double(longest) / Double(longer)
    }
}
