import Foundation

/// What's inside a folder, names only, without looking at anything but the names. Behind a protocol
/// so the panel can be tested without a disk.
public struct DirectoryEntry: Equatable, Sendable {
    public var name: String
    public var isDirectory: Bool

    public init(name: String, isDirectory: Bool) {
        self.name = name
        self.isDirectory = isDirectory
    }
}

public protocol DirectoryListing: Sendable {
    /// What's inside the folder at `path`, or nil if it can't be read.
    func entries(of path: String) -> [DirectoryEntry]?
}

/// A path being typed in the search box, split into the folder to list and the start of a name.
public struct PathQuery: Equatable, Sendable {
    /// The folder whose contents are listed.
    public var directory: String
    /// The start of the name being typed inside it; empty when the text ends in a slash.
    public var fragment: String
    /// The whole text as a path, with `~` worked out.
    public var expanded: String
    /// Whether names starting with a dot are wanted, which they are only when the fragment does.
    public var includesHidden: Bool

    public init(directory: String, fragment: String, expanded: String, includesHidden: Bool) {
        self.directory = directory
        self.fragment = fragment
        self.expanded = expanded
        self.includesHidden = includesHidden
    }
}

/// Typing a path in the search box: a leading `/` or `~` says the text is a path, and the rest
/// narrows what's inside the folder it names.
public enum PathInput {
    /// Whether the box holds a path rather than a search: it starts with `/` or `~`.
    public static func isPath(_ text: String) -> Bool {
        text.hasPrefix("/") || text.hasPrefix("~")
    }

    /// The text as an absolute path, `~` standing for the home folder. Nil for a path that can't be
    /// worked out here, like another user's home folder.
    public static func expand(_ text: String, home: String) -> String? {
        if text == "~" { return home }
        if text.hasPrefix("~/") { return home + text.dropFirst(1) }
        if text.hasPrefix("/") { return text }
        return nil
    }

    /// Splits typed text into the folder to list and the name fragment. Nil when the text isn't a
    /// path, or names a folder that can't be worked out from here.
    public static func parse(_ text: String, home: String) -> PathQuery? {
        guard let expanded = expand(text, home: home) else { return nil }
        // "~" alone names the home folder itself, so it lists what's inside it.
        if text == "~" {
            return PathQuery(directory: home, fragment: "", expanded: home, includesHidden: false)
        }
        var directory: String
        var fragment: String
        if expanded.hasSuffix("/") {
            directory = expanded
            fragment = ""
        } else if let slash = expanded.lastIndex(of: "/") {
            directory = String(expanded[..<slash])
            fragment = String(expanded[expanded.index(after: slash)...])
            if directory.isEmpty { directory = "/" }
        } else {
            directory = home
            fragment = expanded
        }
        guard let normalized = Paths.normalize(directory) else { return nil }
        return PathQuery(
            directory: normalized, fragment: fragment, expanded: expanded,
            includesHidden: fragment.hasPrefix(".")
        )
    }

    /// What Tab puts in the box for a folder: the path with a slash after it, ready for the next
    /// part. The root keeps its single slash.
    public static func completed(_ path: String) -> String {
        path == "/" ? "/" : path + "/"
    }
}

/// What the panel lists while a path is typed: the folders inside the one being typed, the ones
/// whose names start with what's been typed so far.
public enum PathCompletion {
    /// How many folders are offered at once: enough to scroll through a crowded folder without
    /// making the panel work hard for a prefix that's already narrowed things down.
    public static let limit = 60

    /// The folders inside the query's folder whose names start with its fragment, in the order a
    /// Finder list would show them. Only folders, since a dialog can only be sent to one, and never
    /// one that's off limits.
    public static func suggestions(
        for query: PathQuery, context: PathContext, listing: any DirectoryListing
    ) -> [FolderEntry] {
        guard let entries = listing.entries(of: query.directory) else { return [] }
        let wanted = folded(query.fragment)
        var found: [(name: String, path: String)] = []
        for entry in entries {
            guard entry.isDirectory else { continue }
            if entry.name.hasPrefix(".") && !query.includesHidden { continue }
            guard folded(entry.name).hasPrefix(wanted) else { continue }
            let path = query.directory == "/" ? "/" + entry.name : query.directory + "/" + entry.name
            guard let normalized = Paths.normalize(path) else { continue }
            found.append((entry.name, normalized))
        }
        found.sort { lhs, rhs in
            let order = lhs.name.localizedStandardCompare(rhs.name)
            if order != .orderedSame { return order == .orderedAscending }
            return lhs.path < rhs.path
        }
        return found.prefix(limit).compactMap { candidate in
            // The name was just read off the disk, so the folder is there: no need to look again.
            let availability = FolderList.availability(knownFolder: candidate.path, context: context)
            guard availability.canJump else { return nil }
            return FolderEntry(
                path: candidate.path, source: .recent, info: context.describe(candidate.path),
                availability: availability, isOpenInFinder: false
            )
        }
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}
