import Foundation
import SwiftSyntax

/// Flags a function whose name is too close to the name of a function defined earlier in the same file.
///
/// - One function definition gets at most one violation. The reason names the most similar earlier function.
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
            var closest: (name: String, distance: Double)?

            for earlierName in functionNames {
                let distance = name.distance(between: earlierName)
                if distance > 0.5, distance > (closest?.distance ?? 0.5) {
                    closest = (earlierName, distance)
                }
            }

            if let closest {
                let percent = String(format: "%.f%%", closest.distance * 100.0)
                let reason = "\(name) is \(percent) identical to \(closest.name). Max allowed similarity is 50%"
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

fileprivate extension String {
    func index(_ i: Int) -> String.Index {
        if i >= 0 {
            return self.index(self.startIndex, offsetBy: i)
        } else {
            return self.index(self.endIndex, offsetBy: i)
        }
    }

    subscript(i: Int) -> Character? {
        if i >= count || i < -count {
            return nil
        }

        return self[index(i)]
    }

    subscript(r: Range<Int>) -> String {
        return String(self[index(r.lowerBound)..<index(r.upperBound)])
    }
}

fileprivate extension String {
    /// Get distance between target. (alias of `distanceJaroWinkler(between:)`.)
    /// - Parameter target: The target `String`.
    /// - Returns: The Jaro-Winkler distance between the receiver and `target`.
    func distance(between target: String) -> Double {
        return distanceJaroWinkler(between: target)
    }

    /// Get Damerau-Levenshtein distance.
    ///
    /// Reference <https://en.wikipedia.org/wiki/Damerau%E2%80%93Levenshtein_distance#endnote_itman#Distance_with_adjacent_transpositions>
    /// - Parameter target: The target `String`.
    /// - Returns: The Damerau-Levenshtein distance between the receiver and `target`.
    func distanceDamerauLevenshtein(between target: String) -> Int {
        let selfCount = self.count
        let targetCount = target.count

        if self == target {
            return 0
        }
        if selfCount == 0 {
            return targetCount
        }
        if targetCount == 0 {
            return selfCount
        }

        var da: [Character: Int] = [:]

        var d = Array(repeating: Array(repeating: 0, count: targetCount + 2), count: selfCount + 2)

        let maxdist = selfCount + targetCount
        d[0][0] = maxdist
        for i in 1...selfCount + 1 {
            d[i][0] = maxdist
            d[i][1] = i - 1
        }
        for j in 1...targetCount + 1 {
            d[0][j] = maxdist
            d[1][j] = j - 1
        }

        for i in 2...selfCount + 1 {
            var db = 1

            for j in 2...targetCount + 1 {
                let k = da[target[j - 2]!] ?? 1
                let l = db

                var cost = 1
                if self[i - 2] == target[j - 2] {
                    cost = 0
                    db = j
                }

                let substition = d[i - 1][j - 1] + cost
                let injection = d[i][j - 1] + 1
                let deletion = d[i - 1][j] + 1
                let selfIdx = i - k - 1
                let targetIdx = j - l - 1
                let transposition = d[k - 1][l - 1] + selfIdx + 1 + targetIdx

                d[i][j] = Swift.min(
                    substition,
                    injection,
                    deletion,
                    transposition
                )
            }

            da[self[i - 2]!] = i
        }

        return d[selfCount + 1][targetCount + 1]
    }


    /// Get Hamming distance.
    ///
    /// Note: Only applicable when string lengths are equal.
    ///
    /// Reference <https://en.wikipedia.org/wiki/Hamming_distance>.
    /// - Parameter target: The target `String`.
    /// - Returns: The Hamming distance between the receiver and `target`.
    func distanceHamming(between target: String) -> Int {
        assert(self.count == target.count)

        return zip(self, target).filter { $0 != $1 }.count
    }

    /// Get Jaro-Winkler distance.
    ///
    /// (Score is normalized such that 0 equates to no similarity and 1 is an exact match).
    ///
    /// Reference <https://en.wikipedia.org/wiki/Jaro%E2%80%93Winkler_distance>
    /// - Parameter target: The target `String`.
    /// - Returns: The Jaro-Winkler distance between the receiver and `target`.
    func distanceJaroWinkler(between target: String) -> Double {
        var stringOne = self
        var stringTwo = target
        if stringOne.count > stringTwo.count {
            stringTwo = self
            stringOne = target
        }

        let stringOneCount = stringOne.count
        let stringTwoCount = stringTwo.count

        if stringOneCount == 0 && stringTwoCount == 0 {
            return 1.0
        }

        let matchingDistance = stringTwoCount / 2
        var matchingCharactersCount: Double = 0
        var transpositionsCount: Double = 0
        var previousPosition = -1

        // Count matching characters and transpositions.
        for (i, stringOneChar) in stringOne.enumerated() {
            for (j, stringTwoChar) in stringTwo.enumerated() {
                if max(0, i - matchingDistance)..<min(stringTwoCount, i + matchingDistance) ~= j {
                    if stringOneChar == stringTwoChar {
                        matchingCharactersCount += 1
                        if previousPosition != -1 && j < previousPosition {
                            transpositionsCount += 1
                        }
                        previousPosition = j
                        break
                    }
                }
            }
        }

        if matchingCharactersCount == 0.0 {
            return 0.0
        }

        // Count common prefix (up to a maximum of 4 characters)
        let commonPrefixCount = min(max(Double(self.commonPrefix(with: target).count), 0), 4)

        let jaroSimilarity = (matchingCharactersCount / Double(stringOneCount) + matchingCharactersCount / Double(stringTwoCount) + (matchingCharactersCount - transpositionsCount) / matchingCharactersCount) / 3

        // Default is 0.1, should never exceed 0.25 (otherwise similarity score could exceed 1.0)
        let commonPrefixScalingFactor = 0.1

        return jaroSimilarity + commonPrefixCount * commonPrefixScalingFactor * (1 - jaroSimilarity)
    }

    /// Get the Levenshtein distance.
    ///
    /// Reference <https://en.wikipedia.org/wiki/Levenshtein_distance#Iterative_with_two_matrix_rows>
    /// - Parameter target: The target `String`.
    /// - Returns: The Levenshtein distance between the receiver and `target`.
    func distanceLevenshtein(between target: String) -> Int {
        let selfCount = self.count
        let targetCount = target.count

        if self == target {
            return 0
        }
        if selfCount == 0 {
            return targetCount
        }
        if targetCount == 0 {
            return selfCount
        }

        // The previous row of distances
        var v0 = [Int](repeating: 0, count: targetCount + 1)
        // Current row of distances.
        var v1 = [Int](repeating: 0, count: targetCount + 1)
        // Initialize v0.
        // Edit distance for empty self.
        for i in 0..<v0.count {
            v0[i] = i
        }

        for (i, selfCharacter) in self.enumerated() {
            // Calculate v1 (current row distances) from previous row v0

            // Edit distance is delete (i + 1) chars from self to match empty t.
            v1[0] = i + 1

            // Use formula to fill rest of the row.
            for (j, targetCharacter) in target.enumerated() {
                let cost = selfCharacter == targetCharacter ? 0 : 1
                v1[j + 1] = Swift.min(
                    v1[j] + 1,
                    v0[j + 1] + 1,
                    v0[j] + cost
                )
            }

            // Copy current row to previous row for next iteration.
            for j in 0..<v0.count {
                v0[j] = v1[j]
            }
        }

        return v1[targetCount]
    }

    /// Get most frequent K distance.
    ///
    /// Reference <https://web.archive.org/web/20191117082524/https://en.wikipedia.org/wiki/Most_frequent_k_characters>
    /// - Parameters:
    ///   - target: The target `String`.
    ///   - K: The number of most frequently occuring characters to use for the similarity comparison.
    ///   - maxDistance: The maximum distance limit (defaults to a value of 10 if not provided).
    func distanceMostFreqK(between target: String, K: Int, maxDistance: Int = 10) -> Int {
        return maxDistance - mostFrequentKSimilarity(characterFrequencyHashOne: self.mostFrequentKHashing(K),
                                                     characterFrequencyHashTwo: target.mostFrequentKHashing(K))
    }

    /// Get normalized most frequent K distance.
    ///
    /// (Score is normalized such that 0 equates to no similarity and 1 is an exact match).
    ///
    /// Reference <https://www.semanticscholar.org/paper/A-high-performance-approach-to-string-similarity-K-Valdestilhas-Soru/2ce037c9b5d77972af6892c170396c82d883dab9>
    /// - Parameters:
    ///   - target: The target `String`.
    ///   - k: The number of most frequently occuring characters to use for the similarity comparison.
    /// - Returns: The normalized most frequent K distance between the receiver and `target`.
    func distanceNormalizedMostFrequentK(between target: String, k: Int) -> Double {
        let selfMostFrequentKHash = self.mostFrequentKHashing(k)
        let targetMostFrequentKHash = target.mostFrequentKHashing(k)
        let commonCharacters = Set(selfMostFrequentKHash.keys).intersection(Set(targetMostFrequentKHash.keys))

        // Return early if there are no common characters between the two hashes
        guard commonCharacters.isEmpty == false else {
            return 0.0
        }

        let similarity = commonCharacters.reduce(0) { characterCountSum, character -> Int in
            characterCountSum + selfMostFrequentKHash[character]! + targetMostFrequentKHash[character]!
        }

        return Double(similarity) / Double(self.count + target.count)
    }

    // MARK: - Private methods

    /// Get a hash of character-frequency pairs for the receiver.
    ///
    /// If two characters have the same frequency, then favour the one that occurs first in the receiver.
    /// - Parameters:
    ///   - k: The maximum number of character-frequency pairs to include in the returned hash.
    /// - Returns: a `Dictionary` hash of the most frequent characters in the receiver.
    private func mostFrequentKHashing(_ k: Int) -> [Character: Int] {
        let characterFrequencies = self.reduce(into: [Character: Int]()) { characterFrequencies, character in
            characterFrequencies[character] = (characterFrequencies[character] ?? 0) + 1
        }

        let sortedFrequencies = characterFrequencies.sorted { (characterFrequencies1, characterFrequencies2) -> Bool in
            // If frequencies are equal, sort against character index in receiver
            if characterFrequencies1.value == characterFrequencies2.value {
                return self.firstIndex(of: characterFrequencies1.key)! < self.firstIndex(of: characterFrequencies2.key)!
            }
            return characterFrequencies1.value > characterFrequencies2.value
        }
        // If receiver is shorter than `K` characters, use `sortedFrequencies.count`
        let clampedK = min(k, sortedFrequencies.count)

        return sortedFrequencies[0..<clampedK].reduce(into: [Character: Int]()) { mostFrequentKHash, characterFrequencyPair in
            mostFrequentKHash[characterFrequencyPair.key] = characterFrequencyPair.value
        }
    }

    /// Get the similarity measure between two character-frequency `Dictionary` hashes.
    /// - Parameters:
    ///   - characterFrequencyHashOne: a `Dictionary` hash returned from `mostFrequentKHashing(_ k: Int)` for a particular `String`.
    ///   - characterFrequencyHashTwo: a `Dictionary` hash returned from `mostFrequentKHashing(_ k: Int)` for a different `String`.
    private func mostFrequentKSimilarity(characterFrequencyHashOne: [Character: Int], characterFrequencyHashTwo: [Character: Int]) -> Int {

        let commonCharacters = Set(characterFrequencyHashOne.keys).intersection(Set(characterFrequencyHashTwo.keys))

        // Return early if there are no common characters between the two hashes
        guard commonCharacters.isEmpty == false else {
            return 0
        }

        return commonCharacters.reduce(0) { characterCountSum, character -> Int in
            characterCountSum + characterFrequencyHashOne[character]!
        }
    }
}
