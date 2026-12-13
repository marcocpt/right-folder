import Foundation

/// A folder the search can offer, with the usage facts that make it "frecent". Kept apart from
/// what the panel displays: search covers every favorite and recent folder, not just the first
/// few the panel has room for.
public struct SearchCandidate: Equatable, Sendable {
    public var entry: FolderEntry
    /// Position in the recent folders, 0 being the most recent; nil if not recent.
    public var recency: Int?
    /// Position among the favorites; nil if not a favorite.
    public var favoriteRank: Int?
    /// z-style frecent score from FolderUsage; 0 when the folder has no recorded use.
    public var usageScore: Double

    public var path: String { entry.path }

    public init(entry: FolderEntry, recency: Int? = nil, favoriteRank: Int? = nil, usageScore: Double = 0) {
        self.entry = entry
        self.recency = recency
        self.favoriteRank = favoriteRank
        self.usageScore = usageScore
    }
}

/// One scored result from a search.
public struct SearchHit: Equatable, Sendable {
    public var candidate: SearchCandidate
    public var score: Int
    public var path: String { candidate.path }
    public var entry: FolderEntry { candidate.entry }

    public init(candidate: SearchCandidate, score: Int) {
        self.candidate = candidate
        self.score = score
    }
}

/// z-style folder search: type a few letters, get the folders they spell, best first. Scoring has
/// two parts — how well the letters fit a folder's words, and how recently or often you used it.
/// Everything here is pure: no disk, no screen, no keyboard.
public enum FolderSearch {
    public static let defaultLimit = 6

    /// How much each field counts when the same letters could match more than one of them.
    private static let nameWeight = 3
    private static let locationWeight = 2
    private static let pathWeight = 1

    /// Score for `query` as a subsequence of `text`, or nil if the letters can't be found in order.
    /// Case and accents don't matter. Consecutive letters, the start of a word, and a whole-phrase
    /// match all score higher, so "lt" in "Lab Notes" still wins over an accidental spread-out hit.
    public static func matchScore(query: String, in text: String) -> Int? {
        let needle = folded(query)
        guard !needle.isEmpty else { return nil }
        let haystack = folded(text)
        let chars = Array(haystack)
        let wanted = Array(needle)

        var score = 0
        var previous = -2
        var at = 0
        for index in chars.indices {
            guard at < wanted.count else { break }
            guard chars[index] == wanted[at] else { continue }
            score += 10
            if index == previous + 1 { score += 6 }
            if index == 0 || isWordStart(chars[index - 1]) { score += 8 }
            if index > previous + 1 { score -= min(index - previous - 1, 3) }
            previous = index
            at += 1
        }
        guard at == wanted.count else { return nil }
        if haystack.contains(needle) { score += 15 }
        return score
    }

    /// Ranks the candidates that match `query`, best first, capped at `limit`. Ties break on path
    /// so the order never depends on the input order.
    public static func rank(query: String, in candidates: [SearchCandidate], limit: Int = defaultLimit) -> [SearchHit] {
        guard !query.isEmpty, limit > 0 else { return [] }
        let hits = candidates.compactMap { candidate -> SearchHit? in
            let name = (matchScore(query: query, in: candidate.entry.info.name) ?? 0) * nameWeight
            let location = (matchScore(query: query, in: candidate.entry.info.location) ?? 0) * locationWeight
            let path = (matchScore(query: query, in: candidate.path) ?? 0) * pathWeight
            let fit = max(name, location, path)
            guard fit > 0 else { return nil }
            return SearchHit(candidate: candidate, score: fit + frecency(candidate))        }
        return hits.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.path < $1.path
        }.prefix(limit).map { $0 }
    }

    /// A small, bounded boost for folders you've used lately or pinned. Without any stored usage
    /// counts this is the honest stand-in for z's frequency half: where you are in recents, plus
    /// the fact you chose to favorite it.
    private static func frecency(_ candidate: SearchCandidate) -> Int {
        var bonus = 0
        if let recency = candidate.recency { bonus += max(0, 20 - recency * 2) }
        if candidate.favoriteRank != nil { bonus += 12 }
        // z-style usage: a folder you visit often and lately outranks an equally good match you
        // barely touched. Bounded so a perfect text match still wins over a weak one with high use.
        bonus += min(60, Int(candidate.usageScore.rounded() * 4))
        return bonus
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    private static func isWordStart(_ scalar: Character) -> Bool {
        " /-_›.,()".contains(scalar)
    }
}
