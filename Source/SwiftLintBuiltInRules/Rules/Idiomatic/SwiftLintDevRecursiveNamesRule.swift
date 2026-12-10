import Foundation
import SwiftSyntax

/// Flags a function whose name is too close to the name of a function defined earlier in the same file.
///
/// - One function definition gets at most one violation. The reason names the most similar earlier function.
/// - Similarity is the longest run of letters both names share, divided by the length of the longer name.
/// - Identical names (`load()` in two types, or the overloads `load(_:)` and `load(from:)`) are intended findings.
/// - Functions inside extensions are compared like any other function.
/// - The limit depends on calls: above 50% when one of the two functions calls the other (in either direction),
///   above 75% when neither does.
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
            // 56% similar, but neither calls the other: the limit is 75%.
            Example("""
                    final class VenueBranchViewModel {
                        func playVideo() {}

                        func stopVideo() {}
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
            // 56% similar, and share calls shareText: the limit is 50%.
            Example("""
                    enum ClipBadgeCode {
                        static func shareText() -> String { "" }
                    }

                    struct ClipBadgeCodeView {
                        private func ↓share() {
                            let text = ClipBadgeCode.shareText()
                        }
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
    /// A function definition, with the names of the functions its body calls.
    struct FunctionRecord {
        let name: String
        let position: AbsolutePosition
        let calledNames: Set<String>
    }

    final class Visitor: ViolationsSyntaxVisitor<ConfigurationType> {
        private static let callThreshold = 0.5
        private static let noCallThreshold = 0.75
        private var functions: [FunctionRecord] = []

        override func visit(_ node: SourceFileSyntax) -> SyntaxVisitorContinueKind {
            SwiftLintDevRecursiveNamesRule.isTestFile(path: file.path) ? .skipChildren : .visitChildren
        }

        // Gather every function first, because an earlier function can call a later one. Its body is only
        // known once that later function is reached.
        override func visitPost(_ node: SourceFileSyntax) {
            for (index, function) in functions.enumerated() {
                if let closest = Self.closestEarlierMatch(for: index, in: functions) {
                    let percent = String(format: "%.f%%", closest.similarity * 100.0)
                    let reason = "\(function.name) is \(percent) similar to \(closest.name) (\(closest.callRelation)). "
                        + "Max allowed similarity is 50% when one calls the other, 75% otherwise"
                    violations.append(ReasonedRuleViolation(position: function.position, reason: reason))
                }
            }
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            functions.append(FunctionRecord(
                name: node.name.text,
                position: node.name.positionAfterSkippingLeadingTrivia,
                calledNames: CallNameCollector.calledNames(in: node.body)
            ))
            return .visitChildren
        }

        /// The most similar earlier function that is similar enough to flag. The limit is 50% when one of the two
        /// calls the other, and 75% when neither does. On a tie, the earlier of the candidates wins.
        static func closestEarlierMatch(
            for index: Int,
            in functions: [FunctionRecord]
        ) -> (name: String, similarity: Double, callRelation: String)? {
            let function = functions[index]
            var closest: (name: String, similarity: Double, callRelation: String)?

            for earlier in functions[..<index] {
                let similarity = function.name.contiguousSimilarity(with: earlier.name)
                let callsEarlier = function.calledNames.contains(earlier.name)
                let calledByEarlier = earlier.calledNames.contains(function.name)
                let limit = (callsEarlier || calledByEarlier) ? callThreshold : noCallThreshold
                guard similarity > limit, similarity > (closest?.similarity ?? 0) else {
                    continue
                }
                let relation: String
                switch (callsEarlier, calledByEarlier) {
                case (true, true):
                    relation = "each calls the other"
                case (true, false):
                    relation = "\(function.name) calls \(earlier.name)"
                case (false, true):
                    relation = "\(earlier.name) calls \(function.name)"
                case (false, false):
                    relation = "no call between them"
                }
                closest = (earlier.name, similarity, relation)
            }

            return closest
        }
    }

    /// Collects the base names of the functions called in one function body, such as `foo`, `Self.foo` or `x.foo`.
    /// Nested function declarations are left out, because they are compared on their own.
    final class CallNameCollector: SyntaxVisitor {
        private var names: Set<String> = []

        static func calledNames(in body: CodeBlockSyntax?) -> Set<String> {
            guard let body else {
                return []
            }
            let collector = CallNameCollector(viewMode: .sourceAccurate)
            collector.walk(body)
            return collector.names
        }

        override func visit(_ node: FunctionDeclSyntax) -> SyntaxVisitorContinueKind {
            .skipChildren
        }

        override func visit(_ node: FunctionCallExprSyntax) -> SyntaxVisitorContinueKind {
            if let name = Self.calleeName(of: node.calledExpression) {
                names.insert(name)
            }
            return .visitChildren
        }

        /// The final name of a callee, unwrapping `?`, `!`, generic arguments and parentheses.
        static func calleeName(of expression: ExprSyntax) -> String? {
            if let reference = expression.as(DeclReferenceExprSyntax.self) {
                return reference.baseName.text
            }
            if let member = expression.as(MemberAccessExprSyntax.self) {
                return member.declName.baseName.text
            }
            if let optional = expression.as(OptionalChainingExprSyntax.self) {
                return calleeName(of: optional.expression)
            }
            if let generic = expression.as(GenericSpecializationExprSyntax.self) {
                return calleeName(of: generic.expression)
            }
            if let postfix = expression.as(PostfixOperatorExprSyntax.self) {
                return calleeName(of: postfix.expression)
            }
            if let tuple = expression.as(TupleExprSyntax.self), tuple.elements.count == 1,
               let element = tuple.elements.first {
                return calleeName(of: element.expression)
            }
            return nil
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
