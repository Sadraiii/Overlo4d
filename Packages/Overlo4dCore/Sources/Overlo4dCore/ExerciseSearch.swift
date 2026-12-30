import Foundation

/// Finds exercises by name: words in any order, "pullup" for "Pull-up", and the gym's short forms.
public enum ExerciseSearch {
    private static let shortForms = [
        "bb": "barbell", "db": "dumbbell", "kb": "kettlebell", "bw": "bodyweight",
        "rdl": "romanian deadlift", "ohp": "overhead press", "military press": "overhead press",
        "pec deck": "chest fly machine", "cgbp": "close grip bench press", "ghr": "glute ham raise",
        "skullcrusher": "skull crusher", "pull down": "pulldown",
    ]

    public struct Query: Sendable {
        /// The words as typed, and again with short forms spelled out.
        fileprivate let variants: [[String]]

        public init(_ text: String) {
            let typed = ExerciseSearch.normalized(text)
            var expanded = " \(typed) "
            for (short, long) in ExerciseSearch.shortForms {
                expanded = expanded.replacingOccurrences(of: " \(short) ", with: " \(long) ")
            }
            variants = Set([typed, expanded]).map { $0.split(separator: " ").map(String.init) }.filter { !$0.isEmpty }
        }

        public var isEmpty: Bool { variants.isEmpty }

        /// True when every word appears somewhere in `texts` (the name, muscles and so on).
        public func matches(_ texts: [String]) -> Bool {
            guard !isEmpty else { return true }
            let words = ExerciseSearch.normalized(texts.joined(separator: " "))
            let joined = words.replacingOccurrences(of: " ", with: "")
            return variants.contains { tokens in
                tokens.allSatisfy { words.contains($0) || joined.contains($0) }
            }
        }
    }

    /// Lower case, no accents, and single spaces where there was punctuation.
    static func normalized(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .split { !$0.isLetter && !$0.isNumber }
            .joined(separator: " ")
    }
}
