import Foundation

/// How often and how recently you used each folder, the "f" in z's "frecent". Separate from the
/// panel's short recent list: this is the long-lived history the search draws from. Stored as
/// paths only; nothing here looks inside a folder or reads a clock of its own.
public struct FolderUsage: Codable, Equatable, Sendable {
    public static let limit = 400

    private struct Entry: Codable, Equatable, Sendable {
        var visits: Int
        var lastUsed: Date
    }

    private var entries: [String: Entry]
    private(set) public var seedImported: Bool

    public init() {
        entries = [:]
        seedImported = false
    }

    public var count: Int { entries.count }

    /// Most recently used paths first.
    public var paths: [String] {
        entries.keys.sorted { lhs, rhs in
            let a = entries[lhs]!.lastUsed, b = entries[rhs]!.lastUsed
            if a != b { return a > b }
            return lhs < rhs
        }
    }

    public func visits(_ path: String) -> Int { entries[path]?.visits ?? 0 }
    public func lastUsed(_ path: String) -> Date? { entries[path]?.lastUsed }

    /// Records one use. A path is normalized; anything unusable is ignored.
    public mutating func record(_ raw: String, at now: Date) {
        guard let path = Paths.normalize(raw) else { return }
        var entry = entries[path] ?? Entry(visits: 0, lastUsed: now)
        entry.visits += 1
        entry.lastUsed = now
        entries[path] = entry
        trim()
    }

    /// Imports one path per line (zoxide's `query --list` output with scores stripped). Returns how
    /// many usable lines were folded in. Each line counts as one visit.
    @discardableResult
    public mutating func importSeed(_ seed: String, at now: Date) -> Int {
        var added = 0
        for line in seed.split(separator: "\n") {
            let path = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !path.isEmpty else { continue }
            guard Paths.normalize(path) != nil else { continue }
            record(path, at: now)
            added += 1
        }
        trim()
        return added
    }

    public mutating func markSeedImported() { seedImported = true }

    /// z's frecent score: visits weighted by how long ago the folder was used. Recent folders count
    /// more, but frequent ones still win over a one-off from an hour ago.
    public func score(_ path: String, at now: Date) -> Double {
        guard let entry = entries[path] else { return 0 }
        let age = max(0, now.timeIntervalSince(entry.lastUsed))
        let weight: Double
        switch age {
        case ..<3600: weight = 4       // used in the last hour
        case ..<86_400: weight = 2     // today
        case ..<604_800: weight = 0.5  // this week
        default: weight = 0.25
        }
        return Double(entry.visits) * weight
    }

    public mutating func remove(_ raw: String) {
        guard let path = Paths.normalize(raw) else { return }
        entries.removeValue(forKey: path)
    }

    public mutating func clear() { entries = [:] }

    private mutating func trim() {
        guard entries.count > Self.limit else { return }
        let keep = Set(paths.prefix(Self.limit))
        entries = entries.filter { keep.contains($0.key) }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let raw = (try? container.decode([String: Entry].self, forKey: .entries)) ?? [:]
        entries = raw.compactMapValues { entry in
            guard entry.visits > 0 else { return nil }
            return Entry(visits: entry.visits, lastUsed: entry.lastUsed)
        }
        seedImported = (try? container.decode(Bool.self, forKey: .seedImported)) ?? false
    }
}
