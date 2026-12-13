import Foundation
import FolderCore
import Combine

/// What the panel, the menu and the window show, and what clicking a folder does. A dialog only
/// ever moves when you click a folder or press the shortcut.
@MainActor
final class FolderModel: ObservableObject {
    /// The dialog that's open, as the panel describes it. `id` changes whenever a different
    /// dialog opens, even one that looks the same, like the next Save sheet in the same app.
    struct Dialog: Equatable {
        var kind: DialogKind
        var appName: String
        var bundleID: String?
        var id = 0
    }

    let preferences: Preferences
    let finder: any FinderSource
    let system: any FolderSystem
    var isTrusted: () -> Bool
    /// Carries out a jump on the dialog that's open. Tests record jumps instead.
    var jumper: (String) async -> JumpResult = { _ in .failed(.dialogGone) }
    /// Hands the keyboard back to the dialog before a jump. The app injects the real implementation;
    /// tests record the call instead. Search briefy takes focus in the panel, so a chosen result
    /// must give it back before Jumper sends ⇧⌘G.
    var yieldKeyboard: @MainActor () -> Void = {}
    /// Reads a one-time list of folders from zoxide, as paths one per line. Injected in tests.
    var readUsageSeed: @MainActor () -> String? = {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".right-folder-folders.txt")
        return try? String(contentsOf: url, encoding: .utf8)
    }
    private var usage: FolderUsage
    private var searchPool: [SearchCandidate] = []
    private var cycler = Cycler()
    /// Counts dialogs, so a jump that finishes after its dialog closed can't touch the next one.
    private var generation = 0
    /// The folders open in Finder when it last looked.
    private var finderFolders: [String] = []

    @Published private(set) var trusted = false
    @Published private(set) var dialog: Dialog?
    @Published private(set) var list = FolderList()
    @Published private(set) var favorites: Favorites
    @Published private(set) var recents: RecentFolders
    /// What the search box holds and the folders it found, best first.
    @Published private(set) var searchText = ""
    @Published private(set) var searchResults: [SearchHit] = []
    @Published private(set) var searchSelection = 0
    /// The folder a jump is on its way to.
    @Published private(set) var jumping: String?
    /// What went wrong with the last jump, shown in the panel until the next one.
    @Published private(set) var message: String?
    @Published private(set) var paused: Bool
    @Published private(set) var remembersRecents: Bool
    @Published private(set) var excludedApps: Set<String>
    /// Set when Escape closes the panel. It stays closed until another dialog opens, or until the
    /// shortcut asks for the next folder — at that point you've asked for it back.
    @Published private(set) var dismissed = false

    init(preferences: Preferences = Preferences(), finder: any FinderSource = FinderWindows(), system: any FolderSystem = LiveFolderSystem(), isTrusted: @escaping () -> Bool, readUsageSeed: (@MainActor () -> String?)? = nil) {
        self.preferences = preferences
        self.finder = finder
        self.system = system
        self.isTrusted = isTrusted
        if let readUsageSeed { self.readUsageSeed = readUsageSeed }
        favorites = preferences.favorites
        recents = preferences.recents
        usage = preferences.usage
        paused = preferences.paused
        remembersRecents = preferences.remembersRecents
        excludedApps = preferences.excludedApps
        importSeedOnce()
        refresh()
    }

    /// One-time import of the folders you already visit in zoxide. Marked done so the file is read
    /// once and later changes to it are ignored; everything after that is recorded live.
    private func importSeedOnce() {
        guard !usage.seedImported, remembersRecents, let seed = readUsageSeed(), !seed.isEmpty else { return }
        let added = usage.importSeed(seed, at: Date())
        usage.markSeedImported()
        preferences.usage = usage
        message = "Imported \(added) folders from your shell history."
    }

    var status: Describe.Status {
        if !trusted { return .needsAccessibility }
        if paused { return .paused }
        guard let dialog else { return .waiting }
        if let id = dialog.bundleID, excludedApps.contains(id) { return .offInApp(dialog.appName) }
        return .showing(dialog.kind, app: dialog.appName)
    }

    /// Whether a dialog is open that the panel would be offered for. Escape puts the panel away
    /// without ending this: the shortcut still works, and brings the panel back.
    var offersPanel: Bool {
        guard trusted, !paused, let dialog else { return false }
        return Dialogs.shouldOffer(appBundleID: dialog.bundleID, ownBundleID: Bundle.main.bundleIdentifier, excluded: excludedApps)
    }

    /// Whether the panel should be beside the dialog that's open.
    var showsPanel: Bool { offersPanel && !dismissed }

    /// The folder in the front Finder window, for pinning from the menu.
    var frontFinderFolder: String? {
        guard trusted else { return nil }
        return finderFolders.first.flatMap(Paths.normalize)
    }

    /// Looks again at Finder's windows, the folders' availability and where favorites have moved.
    func refresh() {
        trusted = isTrusted()
        var favorites = self.favorites
        if favorites.follow({ system.resolve($0) }) {
            self.favorites = favorites
            preferences.favorites = favorites
        }
        finderFolders = trusted ? finder.folders() : []
        list = FolderList.build(
            finder: finderFolders, favorites: favorites.paths, recents: recents.paths,
            context: system.context(), checker: system.checker
        )
        searchPool = FolderList.searchCandidates(
            favorites: favorites.paths, recents: recents.paths,
            context: system.context(), checker: system.checker,
            usage: usage, now: Date()
        )
        rerunSearch()
    }

    private func recordUsage(_ path: String, at now: Date = Date()) {
        guard remembersRecents else { return }
        usage.record(path, at: now)
        preferences.usage = usage
    }

    // MARK: Search

    var searchActive: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty }

    /// Sets the query and recomputes the ranked results from all favorites and recents.
    func setSearch(_ text: String) {
        searchText = text
        rerunSearch()
    }

    private func rerunSearch() {
        searchResults = FolderSearch.rank(query: searchText, in: searchPool)
        searchSelection = searchResults.isEmpty ? 0 : min(searchSelection, searchResults.count - 1)
    }

    func moveSearchSelection(by offset: Int) {
        guard !searchResults.isEmpty else { return }
        searchSelection = min(max(searchSelection + offset, 0), searchResults.count - 1)
    }

    /// The chosen result goes through the very same `jump(to:)` as a click or the shortcut. With no
    /// path it uses the keyboard selection (Return); a click passes its own path so it jumps to the
    /// row that was clicked, not whichever one happened to be highlighted.
    func chooseSearchResult(path clicked: String? = nil) async {
        guard showsPanel, jumping == nil else { return }
        let path = clicked ?? (searchSelection < searchResults.count ? searchResults[searchSelection].path : "")
        guard !path.isEmpty else { return }
        await jump(to: path)
        searchText = ""
        rerunSearch()
    }

    // MARK: Dialogs

    func dialogOpened(_ dialog: Dialog) {
        guard dialog != self.dialog else { return }
        self.dialog = dialog
        dismissed = false
        generation += 1
        cycler.reset()
        message = nil
        clearSearch()
        refresh()
        // The folders open in Finder when a dialog appears are where you actually work, so they
        // all feed the frecent history — not just the front one, and beyond the panel's display cap.
        if showsPanel {
            let now = Date()
            for path in finderFolders { recordUsage(path, at: now) }
            if remembersRecents, let front = list.finder.first?.path {
                recents.add(front)
                preferences.recents = recents
            }
            refresh()
        }
    }

    func dialogClosed() {
        dialog = nil
        dismissed = false
        generation += 1
        message = nil
        cycler.reset()
        clearSearch()
    }

    /// Escape in the panel: put it away and give the dialog its keyboard back. The next dialog, or
    /// the shortcut, brings it back.
    func dismiss() {
        dismissed = true
        clearSearch()
    }

    private func clearSearch() {
        searchText = ""
        searchResults = []
        searchSelection = 0
    }

    // MARK: Jumping

    func jump(to path: String) async {
        guard showsPanel, jumping == nil else { return }
        // A search result can be a favorite or recent beyond what the panel has room to display,
        // so look it up in the full search pool as well as the visible list.
        let entry = list.entry(path) ?? searchPool.first { $0.path == path }?.entry
        guard let entry, entry.availability.canJump else {
            message = GoTo.Failure.unavailable.message
            return
        }
        // If the search box has the keyboard, give it back to the dialog before sending any keys.
        yieldKeyboard()
        jumping = path
        message = nil
        cycler.picked(path)
        let started = generation
        let result = await jumper(path)
        // `jumping` stays set until the jump is over, even if its dialog closed meanwhile, so two
        // jumps never send keys at the same time.
        jumping = nil
        guard generation == started else { return }
        switch result {
        case .done:
            recordUsage(path)
            if remembersRecents {
                recents.add(path)
                preferences.recents = recents
            }
        case let .failed(failure):
            message = failure.message
        }
        refresh()
    }

    /// The shortcut: on to the next folder, or back with Shift.
    func step(backwards: Bool) async {
        // Pressing the shortcut after Escape is a request for the panel back, not a no-op.
        if dismissed { dismissed = false }
        guard showsPanel, jumping == nil, let path = cycler.next(in: list.cycle, backwards: backwards) else { return }
        await jump(to: path)
    }

    // MARK: Favorites and recents

    func pin(_ path: String) {
        guard favorites.add(Favorite(path: path, bookmark: system.bookmark(for: path))) else { return }
        preferences.favorites = favorites
        refresh()
    }

    func unpin(_ path: String) {
        favorites.remove(path)
        preferences.favorites = favorites
        refresh()
    }

    func move(_ path: String, by offset: Int) {
        favorites.move(path, by: offset)
        preferences.favorites = favorites
        refresh()
    }

    func forget(_ path: String) {
        recents.remove(path)
        preferences.recents = recents
        refresh()
    }

    func clearRecents() {
        recents.clear()
        preferences.recents = recents
        usage.clear()
        preferences.usage = usage
        refresh()
    }

    /// Turning it off clears the lists too, so nothing is kept.
    func setRemembersRecents(_ on: Bool) {
        remembersRecents = on
        preferences.remembersRecents = on
        if !on { clearRecents() }
    }

    func setPaused(_ paused: Bool) {
        self.paused = paused
        preferences.paused = paused
    }

    // MARK: Apps

    func setExcluded(_ bundleID: String, _ excluded: Bool) {
        if excluded { excludedApps.insert(bundleID) } else { excludedApps.remove(bundleID) }
        preferences.excludedApps = excludedApps
    }
}
