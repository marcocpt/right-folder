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

    /// What the search box is doing: finding a folder you've used, or following a path you typed.
    enum SearchMode: Equatable {
        case frecent
        case path
    }

    let preferences: Preferences
    let finder: any FinderSource
    let system: any FolderSystem
    var isTrusted: () -> Bool
    /// Carries out a jump on the dialog that's open. The second argument is whether the folder is
    /// also chosen once the dialog is there: false leaves it at "visited only". Tests record jumps.
    var jumper: (String, Bool) async -> JumpResult = { _, _ in .failed(.dialogGone) }
    /// Hands the keyboard back to the dialog before a jump. The app injects the real implementation;
    /// tests record the call instead. Search briefy takes focus in the panel, so a chosen result
    /// must give it back before Jumper sends ⇧⌘G.
    var yieldKeyboard: @MainActor () -> Void = {}
    /// Reads a one-time list of folders from zoxide, as paths one per line. Injected in tests.
    var readUsageSeed: @MainActor () -> String? = {
        let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".right-folder-folders.txt")
        return try? String(contentsOf: url, encoding: .utf8)
    }
    /// zoxide, if the app found it. Writing every jump there is what keeps the shell's `z` in step.
    /// Nil in tests and before the app wires it up, which means "say nothing about zoxide".
    var zoxide: (any ZoxideRecording)?
    /// How long a passing note stays up, like the one about zoxide not being installed.
    var noteDuration: Double = 2
    private var usage: FolderUsage
    private var home: String
    private var searchPool: [SearchCandidate] = []
    private var cycler = Cycler()
    /// Counts dialogs, so a jump that finishes after its dialog closed can't touch the next one.
    private var generation = 0
    /// The folders open in Finder when it last looked.
    private var finderFolders: [String] = []
    /// Whether the panel has already said zoxide is missing, so it says it once, not every jump.
    private var mentionedMissingZoxide = false
    private var noteTimer: Task<Void, Never>?
    /// The dialog the panel was put away for, by its id. The watcher briefly loses and finds the
    /// same dialog again while Go to Folder opens and closes, which must not bring the panel back.
    private var dismissedForDialog: Int?
    /// Whether the panel was put away by a jump that only went there (⌘ held) rather than by
    /// Escape. The shortcut then only brings the panel back instead of jumping somewhere else.
    private var dismissedByJumpOnly = false

    @Published private(set) var trusted = false
    @Published private(set) var dialog: Dialog?
    @Published private(set) var list = FolderList()
    @Published private(set) var favorites: Favorites
    @Published private(set) var recents: RecentFolders
    /// What the search box holds and the folders it found, best first.
    @Published private(set) var searchText = ""
    @Published private(set) var searchResults: [SearchHit] = []
    /// While a path is typed: the folder being looked in, and the folders inside it that match.
    @Published private(set) var searchMode: SearchMode = .frecent
    @Published private(set) var pathQuery: PathQuery?
    @Published private(set) var pathResults: [FolderEntry] = []
    @Published private(set) var searchSelection = 0
    /// The first of the matches the panel shows. Like the list, the matches move by whole rows
    /// under keys that stay on their slots.
    @Published private(set) var resultTopRow = 0
    /// The row ↑/↓ last picked in the panel's list, which the list shows highlighted. Nil means
    /// the first row on screen is highlighted until a key says otherwise.
    @Published private(set) var listSelection: String?
    /// The first row the panel shows. The list moves by whole rows, one screen slot per quick key,
    /// so the first row on screen always takes the first key. Indexes into `list.all`.
    @Published private(set) var listTopRow = 0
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
        self.home = system.context().home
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
        // A folder removed above the window would otherwise leave it past the end, and the list
        // would draw fewer rows than it has room for.
        let count = min(list.all.count, QuickKeys.count)
        listTopRow = min(max(listTopRow, 0), max(list.all.count - count, 0))
    }

    private func recordUsage(_ path: String, at now: Date = Date()) {
        guard remembersRecents else { return }
        usage.record(path, at: now)
        preferences.usage = usage
    }

    // MARK: Search

    var searchActive: Bool { !searchText.trimmingCharacters(in: .whitespaces).isEmpty }

    /// How many rows the panel is showing: search results, or folders found by path.
    var rowCount: Int { searchMode == .path ? pathResults.count : searchResults.count }

    /// The paths the nine quick keys pick, in the order the panel lists them. The first row on
    /// screen always takes the first key, in the list and in the matches alike, and scrolling
    /// moves the rows under keys that stay put. A row that can't be gone to keeps its key, so a
    /// key never stands for a different row than the one drawn beside it.
    var quickPaths: [String] {
        if searchActive { return visibleResultEntries.map(\.path) }
        return visibleListRows.map(\.path)
    }

    /// Which key picks which folder right now.
    var quickKeys: [String: Character] { QuickKeys.assign(to: quickPaths) }

    /// Sets the query and recomputes what the panel lists. A leading `/` or `~` makes it a path.
    func setSearch(_ text: String) {
        searchText = text
        rerunSearch()
    }

    private func rerunSearch() {
        if let query = PathInput.parse(searchText, home: home) {
            searchMode = .path
            pathQuery = query
            pathResults = PathCompletion.suggestions(
                for: query, context: system.context(), listing: system.listing
            )
            searchResults = []
        } else {
            searchMode = .frecent
            pathQuery = nil
            pathResults = []
            searchResults = FolderSearch.rank(query: searchText, in: searchPool)
        }
        searchSelection = rowCount == 0 ? 0 : min(searchSelection, rowCount - 1)
        // A new query starts at the top of the matches, like a new dialog starts at the top of
        // the list.
        resultTopRow = 0
    }

    /// ↑/↓ in the panel: through the matches while searching, through the folders otherwise.
    func moveSelection(by offset: Int) {
        if searchActive { moveSearchSelection(by: offset) } else { moveListSelection(by: offset) }
    }

    func moveSearchSelection(by offset: Int) {
        guard rowCount > 0 else { return }
        searchSelection = min(max(searchSelection + offset, 0), rowCount - 1)
        revealResultRow(at: searchSelection)
    }

    /// Tab while a path is typed: the highlighted folder plus a slash, ready for the next part.
    /// Shift-Tab goes up a folder instead. Returns whether the box changed.
    @discardableResult
    func tabComplete(backwards: Bool = false) -> Bool {
        guard searchMode == .path, let query = pathQuery else { return false }
        if backwards {
            let parent = (query.directory as NSString).deletingLastPathComponent
            guard !parent.isEmpty, parent != query.directory else { return false }
            return complete(to: parent)
        }
        let highlighted = searchSelection < pathResults.count ? pathResults[searchSelection].path : nil
        let typed = Paths.normalize(query.expanded).flatMap { system.checker.isFolder($0) ? $0 : nil }
        guard let path = highlighted ?? typed else { return false }
        return complete(to: path)
    }

    private func complete(to path: String) -> Bool {
        // A path started with `~` keeps that form, the way Finder's Go to Folder shows it.
        let shown = searchText.hasPrefix("~") ? Paths.abbreviate(path, home: home) : path
        setSearch(PathInput.completed(shown))
        searchSelection = 0
        return true
    }

    /// ⌃A…⌃L: go straight to the folder the key stands for. With ⌘ held as well, only go there: the
    /// folder isn't chosen, and the panel goes away so the dialog keeps the keyboard.
    func quickJump(_ letter: Character, completes: Bool = true) async {
        guard showsPanel, jumping == nil else { return }
        guard let path = quickKeys.first(where: { $0.value == letter })?.key else { return }
        await jump(to: path, completes: completes)
    }

    /// The chosen result goes through the very same `jump(to:)` as a click or the shortcut. With no
    /// path it uses the keyboard selection (Return); a click passes its own path so it jumps to the
    /// row that was clicked, not whichever one happened to be highlighted. While a path is typed, a
    /// folder named in full wins over the list, so Return goes where the text says. In the plain
    /// list it goes to the highlighted row, the first one on screen until ↑/↓ says otherwise.
    func chooseSearchResult(path clicked: String? = nil, completes: Bool = true) async {
        guard showsPanel, jumping == nil else { return }
        let path: String
        if searchMode == .path {
            let typed = pathQuery.flatMap { Paths.normalize($0.expanded) }
            let named = typed.flatMap { system.checker.isFolder($0) ? $0 : nil }
            let highlighted = searchSelection < pathResults.count ? pathResults[searchSelection].path : nil
            path = clicked ?? named ?? highlighted ?? ""
        } else if searchActive {
            path = clicked ?? (searchSelection < searchResults.count ? searchResults[searchSelection].path : "")
        } else {
            path = clicked ?? selectedListPath ?? ""
        }
        guard !path.isEmpty else { return }
        await jump(to: path, completes: completes)
        clearSearch()
    }

    // MARK: Dialogs

    func dialogOpened(_ dialog: Dialog) {
        guard dialog != self.dialog else { return }
        self.dialog = dialog
        // A dialog that lost and found itself again (Go to Folder opened and closed on it) is the
        // same dialog: a panel put away for it stays away. Only a new dialog asks for it back.
        dismissed = dismissedForDialog == dialog.id
        if !dismissed { dismissedByJumpOnly = false }
        generation += 1
        cycler.reset()
        message = nil
        clearSearch()
        clearListSelection()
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
        clearListSelection()
    }

    /// Escape in the panel: put it away and give the dialog its keyboard back. The next dialog, or
    /// the shortcut, brings it back.
    func dismiss() {
        dismissed = true
        dismissedForDialog = dialog?.id
        dismissedByJumpOnly = false
        clearSearch()
        clearListSelection()
    }

    /// A new dialog starts at the top of the list, with nothing chosen but the first row.
    private func clearListSelection() {
        listSelection = nil
        listTopRow = 0
    }

    private func clearSearch() {
        searchText = ""
        searchResults = []
        pathResults = []
        pathQuery = nil
        searchMode = .frecent
        searchSelection = 0
        resultTopRow = 0
    }

    // MARK: Jumping

    /// Sends the dialog to `path`. With `completes` false it only goes there: the folder isn't
    /// chosen once it opens, and the panel goes away so the dialog keeps the keyboard for its own
    /// Return.
    func jump(to path: String, completes: Bool = true) async {
        guard showsPanel, jumping == nil else { return }
        // A search result can be a favorite or recent beyond what the panel has room to display,
        // and a typed path needn't be listed at all, so the entry is worked out from the path.
        guard let entry = entry(for: path), entry.availability.canJump else {
            message = GoTo.Failure.unavailable.message
            return
        }
        // The row you picked stays highlighted, so the panel shows where the dialog went. A row
        // picked from a search may be outside the list's window; bring it into view.
        if let index = list.all.firstIndex(where: { $0.path == path }) {
            listSelection = path
            revealListRow(at: index)
        }
        // The dialog this jump belongs to. Go to Folder opening and closing can make the watcher
        // lose and find that same dialog again, so the id is taken before any keys go out.
        let dialogID = dialog?.id
        // If the search box has the keyboard, give it back to the dialog before sending any keys.
        yieldKeyboard()
        jumping = path
        message = nil
        cycler.picked(path)
        let started = generation
        let result = await jumper(path, completes)
        // `jumping` stays set until the jump is over, even if its dialog closed meanwhile, so two
        // jumps never send keys at the same time.
        jumping = nil
        switch result {
        case .done:
            // The folder was visited, whatever the dialog did afterwards: going to a folder can
            // make the watcher see a dialog it hasn't seen before, and the history must not depend
            // on that.
            recordUsage(path)
            recordZoxide(path)
            if remembersRecents {
                recents.add(path)
                preferences.recents = recents
            }
            if !completes {
                // Only went there: put the panel away and leave the keyboard with the dialog, so
                // its own Return chooses the folder. The next dialog, or ⌃⌥J, brings it back.
                dismissed = true
                dismissedForDialog = dialogID
                dismissedByJumpOnly = true
            }
        case let .failed(failure):
            // A failure belongs to the dialog that was up; once it's gone, its message isn't shown.
            guard generation == started else { return }
            message = failure.message
        }
        guard generation == started else { return }
        refresh()
    }

    /// What's known about a folder: from the panel's list, the search pool, or the folders found
    /// while a path was typed. A path named in full that's in none of them is looked at directly,
    /// which is what lets a typed path be jumped to.
    private func entry(for path: String) -> FolderEntry? {
        if let entry = list.entry(path) { return entry }
        if let entry = searchPool.first(where: { $0.path == path })?.entry { return entry }
        if let entry = pathResults.first(where: { $0.path == path }) { return entry }
        guard let normalized = Paths.normalize(path) else { return nil }
        let context = system.context()
        return FolderEntry(
            path: normalized, source: .recent, info: context.describe(normalized),
            availability: FolderList.availability(of: normalized, context: context, checker: system.checker),
            isOpenInFinder: false
        )
    }

    /// Adds the folder to zoxide's history too, so `z` in a shell finds it. When zoxide isn't
    /// installed the panel says so once, for a moment, and the app's own history carries on alone.
    private func recordZoxide(_ path: String) {
        guard remembersRecents, let zoxide else { return }
        if zoxide.isAvailable {
            zoxide.record(path)
            return
        }
        guard !mentionedMissingZoxide else { return }
        mentionedMissingZoxide = true
        note("zoxide isn't installed, so only Right Folder keeps this history.")
    }

    /// Shows a note for a moment, then takes it away. Errors stay until the next jump.
    private func note(_ text: String) {
        message = text
        noteTimer?.cancel()
        noteTimer = Task { [weak self] in
            let duration = self?.noteDuration ?? 2
            try? await Task.sleep(nanoseconds: UInt64(max(0, duration) * 1_000_000_000))
            guard !Task.isCancelled, let self, self.message == text else { return }
            self.message = nil
        }
    }

    /// The shortcut: on to the next folder, or back with Shift.
    func step(backwards: Bool) async {
        // Pressing the shortcut after Escape is a request for the panel back, not a no-op. After a
        // jump that only went there (⌘) it only brings the panel back: you asked to see the list
        // again, not to go somewhere else and choose it.
        if dismissed {
            dismissed = false
            dismissedForDialog = nil
            if dismissedByJumpOnly {
                dismissedByJumpOnly = false
                return
            }
        }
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

// MARK: The list's window and highlight

extension FolderModel {
    /// What the matches are: folders found by a typed path, or folders found by name.
    var resultEntries: [FolderEntry] {
        searchMode == .path ? pathResults : searchResults.map(\.entry)
    }

    /// The matches the panel draws: one screen slot per quick key, starting at `resultTopRow`.
    var visibleResultEntries: [FolderEntry] {
        Array(resultEntries.dropFirst(resultTopRow).prefix(QuickKeys.count))
    }

    /// The list's rows, top to bottom. Every row takes a screen slot, including one that can't be
    /// gone to, so a slot's key never stands for a different row than the one drawn in it.
    var listRows: [FolderEntry] { list.all }

    /// The rows the panel draws: one screen slot per quick key, starting at `listTopRow`. There are
    /// never half rows, so the first row on screen is always the first key.
    var visibleListRows: [FolderEntry] {
        Array(list.all.dropFirst(listTopRow).prefix(QuickKeys.count))
    }

    /// The folder the list shows as chosen: the one ↑/↓ last moved to, or the first row on screen.
    var selectedListPath: String? {
        let rows = list.all
        guard !rows.isEmpty else { return nil }
        if let listSelection, rows.contains(where: { $0.path == listSelection }) { return listSelection }
        return visibleListRows.first?.path ?? rows.first?.path
    }

    /// Scrolls what the panel is showing by whole rows, as its wheel and trackpad do. The window
    /// never lands between rows, so the first row on screen always takes the first key. Scrolling
    /// lets go of a highlight ↑/↓ made, and the first row on screen becomes the chosen one.
    /// Returns whether the panel took the scroll.
    @discardableResult
    func scrollList(byRows rows: Int) -> Bool {
        if searchActive {
            scrollResults(byRows: rows)
            return true
        }
        let count = min(list.all.count, QuickKeys.count)
        let maxTop = max(list.all.count - count, 0)
        let next = min(max(listTopRow + rows, 0), maxTop)
        guard next != listTopRow else { return true }
        listTopRow = next
        listSelection = nil
        return true
    }

    /// The same window, for the matches while a search or path is typed.
    private func scrollResults(byRows rows: Int) {
        let entries = resultEntries
        guard !entries.isEmpty else { return }
        let shown = min(entries.count, QuickKeys.count)
        let maxTop = max(entries.count - shown, 0)
        let next = min(max(resultTopRow + rows, 0), maxTop)
        guard next != resultTopRow else { return }
        resultTopRow = next
        searchSelection = next
    }

    /// ↑/↓ through the list's folders. A row that can't be gone to is stepped over, and the list
    /// moves one row at a time when the highlight would leave the screen, so the picked row is
    /// always shown whole.
    func moveListSelection(by offset: Int) {
        let rows = list.all
        guard !rows.isEmpty else { return }
        let current = selectedListPath.flatMap { path in rows.firstIndex { $0.path == path } } ?? 0
        let step = offset > 0 ? 1 : -1
        var index = current
        var remaining = abs(offset)
        while remaining > 0 {
            let next = index + step
            guard rows.indices.contains(next) else { return }
            index = next
            if rows[index].availability.canJump { remaining -= 1 }
        }
        let path = rows[index].path
        if listSelection != path { listSelection = path }
        revealListRow(at: index)
    }

    /// Moves the window just enough for the row to be on screen: at most one row per move, so a
    /// press of ↓ with the highlight on the last row scrolls exactly one row.
    private func revealListRow(at index: Int) {
        guard !list.all.isEmpty else { return }
        let count = min(list.all.count, QuickKeys.count)
        if index < listTopRow {
            listTopRow = index
        } else if index >= listTopRow + count {
            listTopRow = index - count + 1
        }
        let maxTop = max(list.all.count - count, 0)
        listTopRow = min(max(listTopRow, 0), maxTop)
    }

    /// The same for the matches: the highlighted match is always on screen, one row per move.
    private func revealResultRow(at index: Int) {
        let entries = resultEntries
        guard !entries.isEmpty else { return }
        let count = min(entries.count, QuickKeys.count)
        if index < resultTopRow {
            resultTopRow = index
        } else if index >= resultTopRow + count {
            resultTopRow = index - count + 1
        }
        let maxTop = max(entries.count - count, 0)
        resultTopRow = min(max(resultTopRow, 0), maxTop)
    }
}
