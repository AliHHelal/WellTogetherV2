import Foundation

/// Finds offensive words in text that other people will see (posts, comments and challenge names).
/// It compares whole words, so "class" and "Scunthorpe" are fine.
/// No list catches everything. Members can still report a post, and an admin decides.
enum TextFilter {
    static let message = "Please remove the offensive language."

    /// True when no word is on the list. Checks the text as written, and again with signs read as letters.
    static func isClean(_ text: String) -> Bool {
        let folded = fold(text)
        let plain = folded.split { !$0.isLetter && $0 != "*" }.map(String.init)
        // "sh1t" and "$hit": read look-alike signs as letters. "455" has no letter, so it stays a number.
        let swapped = folded.split { !$0.isLetter && lookAlikes[$0] == nil }
            .filter { $0.contains(where: \.isLetter) }
            .map { word in
                let trimmed = word.reversed().drop { $0 == "!" }.reversed()   // "Great!" ends with a real "!"
                return String(trimmed.map { lookAlikes[$0] ?? $0 })
            }
        return !(plain + swapped + spelledOut(plain)).contains(where: isOffensive)
    }

    // MARK: Reading the text

    /// Lower case, no accents, and one form of the Arabic letters that are often mixed up.
    private static func fold(_ text: String) -> String {
        let marksRemoved = text.lowercased().decomposedStringWithCompatibilityMapping.unicodeScalars
            .filter { $0.properties.generalCategory != .nonspacingMark }
        return String(String.UnicodeScalarView(marksRemoved)).map { arabicForms[$0] ?? String($0) }.joined()
    }

    private static let lookAlikes: [Character: Character] = ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t",
                                                             "@": "a", "$": "s", "!": "i"]

    private static let arabicForms: [Character: String] = ["أ": "ا", "إ": "ا", "آ": "ا", "ة": "ه", "ى": "ي", "ـ": ""]

    /// "f u c k" and "f.u.c.k" → "fuck".
    private static func spelledOut(_ words: [String]) -> [String] {
        var result: [String] = [], letters = ""
        for word in words + ["  "] {
            if word.count == 1 {
                letters += word
            } else {
                if letters.count >= 3 { result.append(letters) }
                letters = ""
            }
        }
        return result
    }

    // MARK: Checking one word

    /// Checks one word, also with repeated letters removed ("shiiit").
    private static func isOffensive(_ word: String) -> Bool {
        if word.contains("*") { return matchesHidden(word) }
        let forms = [word, squeeze(word, longerThan: 2, to: 2), squeeze(word, longerThan: 2, to: 1),
                     word.count > 3 ? squeeze(word, longerThan: 1, to: 1) : word]
        return forms.contains { form in
            if form.contains("fuck") || words.contains(form) { return true }
            // "ال" (the) and "و" (and) are written together with the next Arabic word.
            return ["ال", "وال", "و", "يا"].contains { form.hasPrefix($0) && arabicWords.contains(String(form.dropFirst($0.count))) }
        }
    }

    /// "fuuuck" → "fuck". Runs longer than `limit` become `length` letters.
    private static func squeeze(_ word: String, longerThan limit: Int, to length: Int) -> String {
        var result = "", run = ""
        for letter in word {
            if run.last != letter {
                result += run.count > limit ? String(run.prefix(length)) : run
                run = ""
            }
            run.append(letter)
        }
        return result + (run.count > limit ? String(run.prefix(length)) : run)
    }

    /// "sh*t": each star hides one letter. At least two letters must be visible.
    private static func matchesHidden(_ word: String) -> Bool {
        let shown = word.filter { $0 != "*" }
        if words.contains(shown) { return true }   // "*word*"
        guard shown.count >= 2, word.first != "*" else { return false }
        return words.contains { bad in
            bad.count == word.count && zip(bad, word).allSatisfy { $1 == "*" || $0 == $1 }
        }
    }

    // MARK: Lists

    private static let words: Set<String> = arabicWords.union([
        "fuck", "shit", "shits", "shitty", "shitting", "bullshit", "bitch", "bitches", "bitchy", "bastard", "bastards",
        "ass", "asses", "asshole", "assholes", "arsehole", "arseholes", "dumbass", "jackass", "dick", "dicks", "dickhead",
        "cunt", "cunts", "cocksucker", "pussy", "whore", "whores", "slut", "sluts", "slutty", "twat", "twats",
        "wanker", "wankers", "nigger", "niggers", "nigga", "niggas", "faggot", "faggots", "fag", "fags",
        "retard", "retards", "retarded", "tits", "porn",
        "sharmoota", "sharmouta", "sharmuta", "kosomak", "kosomk"
    ])

    private static let arabicWords: Set<String> = ["كس", "كسمك", "كسم", "زب", "طيز", "شرموط", "شرموطه", "شراميط", "قحبه", "قحاب",
                                                   "منيوك", "منيوكه", "متناك", "متناكه", "عرص", "خرا"]
}
