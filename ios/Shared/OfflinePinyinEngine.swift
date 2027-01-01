import Foundation

struct Candidate {
    let text: String
    let consumedLen: Int
    let isEmoji: Bool
}

struct T9QueryResult {
    let displayPinyin: String
    let matchedSyllables: [String]
    let candidates: [Candidate]
}

/// 1:1 Swift port of OfflinePinyinEngine.kt.
/// Loads the exact TSV dictionaries bundled inside the Keyboard Extension (Full Access independent).
final class OfflinePinyinEngine {

    private var syllableChars: [String: [String]] = [:]
    private var phraseMap: [String: [(String, Int)]] = [:]
    private var emojiMap: [String: [String]] = [:]
    private var userBoost: [String: Int] = [:]

    private var t9SyllableMap: [String: [String]] = [:]
    private var t9PhraseMap: [String: [(String, Int)]] = [:]
    private var t9EmojiMap: [String: [String]] = [:]
    private var loaded = false

    init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    private let bundle: Bundle
    private let lock = NSLock()

    func ensureLoaded() {
        // Always take the lock: ensureLoaded() is also called from a background queue in
        // viewDidLoad, and an unlocked `loaded` read would race with that load.
        lock.lock()
        defer { lock.unlock() }
        guard !loaded else { return }
        loadChars()
        loadPhrases()
        loadEmojis()
        buildT9Indexes()
        loaded = true
    }

    private func resourceURL(_ name: String) -> URL? {
        if let url = bundle.url(forResource: name, withExtension: "tsv") { return url }
        let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.com.catime.keyboard")
        return groupURL?.appendingPathComponent(name + ".tsv")
    }

    private func readLines(_ name: String) -> [String] {
        guard let url = resourceURL(name),
              let data = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return data.split(separator: "\n", omittingEmptySubsequences: true).map {
            String($0).trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }

    private func charToT9(_ c: Character) -> Character? {
        switch c {
        case "a", "b", "c": return "2"
        case "d", "e", "f": return "3"
        case "g", "h", "i": return "4"
        case "j", "k", "l": return "5"
        case "m", "n", "o": return "6"
        case "p", "q", "r", "s": return "7"
        case "t", "u", "v": return "8"
        case "w", "x", "y", "z": return "9"
        default: return nil
        }
    }

    private func toT9Digits(_ py: String) -> String {
        String(py.compactMap { charToT9($0) })
    }

    private func t9DigitLetters(_ d: Character) -> [String] {
        switch d {
        case "2": return ["a", "b", "c"]
        case "3": return ["d", "e", "f"]
        case "4": return ["g", "h", "i"]
        case "5": return ["j", "k", "l"]
        case "6": return ["m", "n", "o"]
        case "7": return ["p", "q", "r", "s"]
        case "8": return ["t", "u", "v"]
        case "9": return ["w", "x", "y", "z"]
        default: return []
        }
    }

    private func loadChars() {
        for line in readLines("pinyin_chars") {
            let parts = line.split(separator: "\t", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let py = String(parts[0])
            let chars = String(parts[1]).map { String($0) }
            syllableChars[py] = chars
        }
    }

    private func loadPhrases() {
        for line in readLines("pinyin_phrases") {
            let parts = line.split(separator: "\t")
            guard parts.count >= 3 else { continue }
            let py = String(parts[0])
            let word = String(parts[1])
            let score = Int(parts[2]) ?? 100
            phraseMap[py, default: []].append((word, score))
        }
        for key in phraseMap.keys {
            phraseMap[key] = phraseMap[key]!.sorted { $0.1 > $1.1 }
        }
    }

    private func loadEmojis() {
        for line in readLines("emoji_pinyin") {
            let parts = line.split(separator: "\t", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let py = String(parts[0])
            let emojis = String(parts[1]).split(separator: ",").map(String.init).filter { !$0.isEmpty }
            emojiMap[py] = emojis
        }
    }

    private func syllablePriority(_ py: String) -> Int {
        let common: Set<String> = [
            "shi", "de", "yi", "bu", "wo", "ni", "ta", "zai", "you", "le", "ren", "zhe", "zhong", "da",
            "lai", "shang", "guo", "ge", "dao", "shuo", "men", "wei", "zi", "he", "hao", "ba", "ma",
            "qu", "hui", "ke", "kan", "xiang", "yao", "mei", "hen", "shen", "me", "zen", "duo", "xiao",
            "xin", "tian", "xia", "zuo", "wan", "chi", "shui", "ai", "mao"
        ]
        return common.contains(py) ? 1000 : (syllableChars[py]?.count ?? 0)
    }

    private func buildT9Indexes() {
        for py in syllableChars.keys {
            let d = toT9Digits(py)
            if !d.isEmpty { t9SyllableMap[d, default: []].append(py) }
        }
        for key in t9SyllableMap.keys {
            t9SyllableMap[key] = t9SyllableMap[key]!.sorted { syllablePriority($0) > syllablePriority($1) }
        }
        for (py, entries) in phraseMap {
            let d = toT9Digits(py)
            if d.isEmpty { continue }
            for pair in entries {
                if !t9PhraseMap[d, default: []].contains(where: { $0.0 == pair.0 }) {
                    t9PhraseMap[d, default: []].append(pair)
                }
            }
        }
        for key in t9PhraseMap.keys {
            t9PhraseMap[key] = t9PhraseMap[key]!.sorted { $0.1 > $1.1 }
        }
        for (py, emojis) in emojiMap {
            let d = toT9Digits(py)
            if d.isEmpty { continue }
            for e in emojis {
                if !t9EmojiMap[d, default: []].contains(e) {
                    t9EmojiMap[d, default: []].append(e)
                }
            }
        }
    }

    func recordSelection(_ word: String) {
        userBoost[word, default: 0] += 500
    }

    // MARK: - 26-Key Pinyin Query

    func query(_ rawInput: String, maxCount: Int = 24) -> [Candidate] {
        ensureLoaded()
        let input = rawInput.lowercased().filter { $0 >= "a" && $0 <= "z" }
        if input.isEmpty { return [] }

        var result: [Candidate] = []
        var seen: Set<String> = []

        func addCandidate(_ text: String, _ consumed: Int, isEmoji: Bool = false) {
            guard result.count < maxCount, !text.isEmpty, seen.insert(text).inserted else { return }
            result.append(Candidate(text: text, consumedLen: consumed, isEmoji: isEmoji))
        }

        // 1. Exact phrase matches
        if let exactPhrases = phraseMap[input] {
            let sorted = exactPhrases.sorted { $0.1 + (userBoost[$0.0] ?? 0) > $1.1 + (userBoost[$1.0] ?? 0) }
            if let top = sorted.first { addCandidate(top.0, input.count) }
            if input.count == 1 { emojiMap[input]?.forEach { addCandidate($0, input.count, isEmoji: true) } }
            for item in sorted.dropFirst() { addCandidate(item.0, input.count) }
        }

        // 2. Multi-syllable greedy composition
        let segments = segmentPinyin(input)
        if segments.count >= 2 {
            var composed = ""
            var consumed = 0
            var matchedPrefix = false
            for len in stride(from: min(input.count, 8), through: 2, by: -1) {
                let sub = String(input.prefix(len))
                if let pList = phraseMap[sub], let first = pList.first {
                    addCandidate(first.0, len)
                    matchedPrefix = true
                    break
                }
            }
            for seg in segments {
                guard let top = syllableChars[seg]?.first ?? phraseMap[seg]?.first?.0 else { break }
                composed += top
                consumed += seg.count
            }
            if !composed.isEmpty && consumed > 0 { addCandidate(composed, consumed) }
            for len in stride(from: min(input.count - 1, 6), through: 2, by: -1) {
                let sub = String(input.prefix(len))
                phraseMap[sub]?.prefix(4).forEach { addCandidate($0.0, len) }
            }
            if !matchedPrefix {
                syllableChars[segments[0]]?.prefix(8).forEach { addCandidate($0, segments[0].count) }
            }
        }

        // 3. Exact single syllable characters + inline Emoji
        let exactChars = syllableChars[input]
        let exactEmojis = input.count > 1 ? emojiMap[input] : nil
        if let exactChars = exactChars {
            for (idx, ch) in exactChars.enumerated() {
                addCandidate(ch, input.count)
                if idx == 2, let exactEmojis = exactEmojis {
                    exactEmojis.forEach { addCandidate($0, input.count, isEmoji: true) }
                }
            }
            exactEmojis?.forEach { addCandidate($0, input.count, isEmoji: true) }
        } else {
            exactEmojis?.forEach { addCandidate($0, input.count, isEmoji: true) }
        }

        // 4. Prefix syllable matches
        if result.count < maxCount {
            let hasPrefixKey = input.count <= 4 && syllableChars.keys.contains { $0.hasPrefix(input) }
            let prefixKey = hasPrefixKey ? input : String(input.prefix(1))
            let consumedForPrefix = hasPrefixKey ? input.count : 1
            let matches = syllableChars.keys
                .filter { $0.hasPrefix(prefixKey) && $0 != input }
                .sorted { $0.count == $1.count ? $0 < $1 : $0.count < $1.count }
                .prefix(10)
            for key in matches {
                syllableChars[key]?.prefix(2).forEach { addCandidate($0, consumedForPrefix) }
            }
        }

        if result.isEmpty { addCandidate(rawInput, rawInput.count) }
        return result
    }

    // MARK: - T9 9-Grid Query

    func queryT9(_ rawDigits: String, pinnedSyllable: String? = nil, maxCount: Int = 28) -> T9QueryResult {
        ensureLoaded()
        let digits = rawDigits.filter { $0 >= "2" && $0 <= "9" }
        if digits.isEmpty { return T9QueryResult(displayPinyin: "", matchedSyllables: [], candidates: []) }

        // 1. Matching first-segment syllables for left filter column
        var sylSet: [String] = []
        func appendSyl(_ s: String) {
            if !sylSet.contains(s) { sylSet.append(s) }
        }
        for len in stride(from: min(6, digits.count), through: 1, by: -1) {
            t9SyllableMap[String(digits.prefix(len))]?.forEach { appendSyl($0) }
        }
        t9DigitLetters(digits.first!).forEach { appendSyl($0) }
        let matchedSyllables = Array(sylSet.prefix(10)).map { $0.uppercased() }

        var result: [Candidate] = []
        var seen: Set<String> = []
        func addCand(_ text: String, _ consumed: Int, isEmoji: Bool = false) {
            guard result.count < maxCount, !text.isEmpty, seen.insert(text).inserted else { return }
            result.append(Candidate(text: text, consumedLen: consumed, isEmoji: isEmoji))
        }

        let pinnedLower = pinnedSyllable?.lowercased()

        // 2. Pinned syllable priority
        if let pinnedLower = pinnedLower, !pinnedLower.isEmpty {
            let pLen = min(pinnedLower.count, digits.count)
            phraseMap.keys
                .filter { $0.hasPrefix(pinnedLower) && toT9Digits($0) == digits }
                .flatMap { phraseMap[$0] ?? [] }
                .sorted { $0.1 + (userBoost[$0.0] ?? 0) > $1.1 + (userBoost[$1.0] ?? 0) }
                .forEach { addCand($0.0, digits.count) }
            emojiMap[pinnedLower]?.forEach { addCand($0, pLen, isEmoji: true) }
            syllableChars[pinnedLower]?.prefix(16).forEach { addCand($0, pLen) }
            if pinnedLower.count == 1 {
                phraseMap[pinnedLower]?.prefix(5).forEach { addCand($0.0, 1) }
                syllableChars.keys
                    .filter { $0.hasPrefix(pinnedLower) }
                    .sorted { $0.count == $1.count ? $0 < $1 : $0.count < $1.count }
                    .prefix(6)
                    .forEach { syllableChars[$0]?.prefix(3).forEach { addCand($0, 1) } }
            }
        }

        // 3. Exact full-length T9 phrase matches
        t9PhraseMap[digits]?
            .sorted { $0.1 + (userBoost[$0.0] ?? 0) > $1.1 + (userBoost[$1.0] ?? 0) }
            .forEach { addCand($0.0, digits.count) }

        // 4. Exact single-syllable T9 matches + inline Emoji
        let exactSyls = t9SyllableMap[digits]
        let exactEmojis = t9EmojiMap[digits]
        if let exactSyls = exactSyls {
            for syl in exactSyls {
                for (idx, ch) in (syllableChars[syl] ?? []).prefix(8).enumerated() {
                    addCand(ch, digits.count)
                    if idx == 2, let exactEmojis = exactEmojis {
                        exactEmojis.prefix(2).forEach { addCand($0, digits.count, isEmoji: true) }
                    }
                }
            }
        }

        // 5. Greedy T9 multi-syllable segmentation
        let t9Segs = segmentT9(digits)
        if t9Segs.count >= 2 {
            var composed = ""
            var consumed = 0
            for segDigits in t9Segs {
                guard let bestSyl = t9SyllableMap[segDigits]?.first,
                      let topChar = syllableChars[bestSyl]?.first else { break }
                composed += topChar
                consumed += segDigits.count
            }
            if !composed.isEmpty && consumed > 0 { addCand(composed, consumed) }
            for len in stride(from: min(digits.count - 1, 6), through: 2, by: -1) {
                t9PhraseMap[String(digits.prefix(len))]?.prefix(3).forEach { addCand($0.0, len) }
            }
            let firstD = t9Segs[0]
            t9SyllableMap[firstD]?.prefix(3).forEach { syl in
                syllableChars[syl]?.prefix(6).forEach { addCand($0, firstD.count) }
            }
        }

        // 6. Single-digit / prefix syllable expansion
        if result.count < maxCount {
            for letter in t9DigitLetters(digits.first!) {
                phraseMap[letter]?.prefix(2).forEach { addCand($0.0, 1) }
                emojiMap[letter]?.prefix(2).forEach { addCand($0, 1, isEmoji: true) }
            }
            let prefixSyls = t9SyllableMap.keys
                .filter { $0.hasPrefix(digits) && $0 != digits }
                .sorted { $0.count == $1.count ? $0 < $1 : $0.count < $1.count }
                .prefix(8)
            for key in prefixSyls {
                for syl in (t9SyllableMap[key] ?? []).prefix(2) {
                    syllableChars[syl]?.prefix(3).forEach { addCand($0, digits.count) }
                }
            }
        }

        if result.isEmpty { addCand(digits, digits.count) }

        let displayPy: String
        if let pinnedLower = pinnedLower, !pinnedLower.isEmpty {
            let rem = String(digits.dropFirst(min(pinnedLower.count, digits.count)))
            displayPy = rem.isEmpty ? pinnedLower : "\(pinnedLower)'\(bestPinyinPreviewForT9(rem))"
        } else {
            displayPy = bestPinyinPreviewForT9(digits)
        }

        return T9QueryResult(displayPinyin: displayPy, matchedSyllables: matchedSyllables, candidates: result)
    }

    private func bestPinyinPreviewForT9(_ digits: String) -> String {
        if digits.isEmpty { return "" }
        if let exact = t9SyllableMap[digits]?.first { return exact }
        return segmentT9(digits).map { seg in
            t9SyllableMap[seg]?.first ?? t9DigitLetters(seg.first!).first ?? seg
        }.joined(separator: "'")
    }

    private func segmentT9(_ digits: String) -> [String] {
        var res: [String] = []
        var i = 0
        let chars = Array(digits)
        while i < chars.count {
            var matched: String?
            for len in stride(from: min(6, chars.count - i), through: 1, by: -1) {
                let sub = String(chars[i..<(i + len)])
                if t9SyllableMap[sub] != nil { matched = sub; break }
            }
            if let matched = matched {
                res.append(matched)
                i += matched.count
            } else {
                res.append(String(chars[i]))
                i += 1
            }
        }
        return res
    }

    func formatComposing(_ rawInput: String) -> String { rawInput.lowercased() }

    private func segmentPinyin(_ input: String) -> [String] {
        var res: [String] = []
        let chars = Array(input)
        var i = 0
        while i < chars.count {
            var matched: String?
            for len in stride(from: min(6, chars.count - i), through: 1, by: -1) {
                let sub = String(chars[i..<(i + len)])
                if syllableChars[sub] != nil { matched = sub; break }
            }
            if let matched = matched {
                res.append(matched)
                i += matched.count
            } else {
                res.append(String(chars[i]))
                i += 1
            }
        }
        return res
    }
}
