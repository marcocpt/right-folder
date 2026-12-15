import Foundation
import XCTest
@testable import FolderCore
@testable import RightFolder

@MainActor
final class SearchModelTests: XCTestCase {
    let home = Gallery.home

    func testSearchFiltersAndRanks() {
        let model = Gallery.model()
        XCTAssertFalse(model.searchActive)
        model.setSearch("lab")
        XCTAssertTrue(model.searchActive)
        XCTAssertTrue(model.searchResults.contains { $0.path == home + "/Documents/Lab Notes" })
        XCTAssertFalse(model.searchResults.contains { $0.path == home + "/Downloads" })
        XCTAssertEqual(model.searchSelection, 0)
    }

    func testSearchCoversFoldersBeyondTheDisplayCap() {
        let extras = (0..<11).map { home + "/Recent/R\($0)" }
        let system = FakeSystem(folders: Set(Gallery.folders + extras))
        let model = Gallery.model(favorites: [], recents: extras, system: system)
        model.setSearch("r10")
        XCTAssertEqual(model.searchResults.first?.path, home + "/Recent/R10")
    }

    func testMoveSelectionClamps() {
        let model = Gallery.model()
        model.setSearch("notes")
        model.moveSearchSelection(by: -5)
        XCTAssertEqual(model.searchSelection, 0)
        model.moveSearchSelection(by: 100)
        XCTAssertEqual(model.searchSelection, max(0, model.searchResults.count - 1))
    }

    // MARK: The matches' window

    /// Twelve folders inside one path, so the path results are longer than the nine slots.
    private func manyResultsModel() -> FolderModel {
        let many = (0..<12).map { home + "/Many/F\($0)" }
        let system = FakeSystem(folders: Set(Gallery.folders + many))
        let model = Gallery.model(favorites: [], recents: [], system: system)
        model.setSearch(home + "/Many/")
        return model
    }

    func testTheResultKeysStayOnTheirSlotsWhenScrolling() {
        let model = manyResultsModel()
        XCTAssertEqual(model.pathResults.count, 12)
        XCTAssertEqual(model.quickKeys[model.pathResults[0].path], "a")
        XCTAssertNil(model.quickKeys[model.pathResults[9].path], "the tenth match is below the window")
        XCTAssertTrue(model.scrollList(byRows: 2))
        XCTAssertEqual(model.quickKeys[model.pathResults[2].path], "a", "the first match on screen takes the first key")
        XCTAssertEqual(model.quickKeys[model.pathResults[10].path], "l")
        XCTAssertNil(model.quickKeys[model.pathResults[1].path], "a match scrolled out of view has no key")
    }

    func testTheResultArrowsScrollOneRowToKeepTheHighlightOnScreen() {
        let model = manyResultsModel()
        for _ in 0..<JumpView.visibleRows { model.moveSearchSelection(by: 1) }
        XCTAssertEqual(model.searchSelection, 9)
        XCTAssertEqual(model.resultTopRow, 1, "moving past the last slot scrolls exactly one row")
        XCTAssertEqual(model.visibleResultEntries.first?.path, model.pathResults[1].path)
        XCTAssertEqual(model.visibleResultEntries.last?.path, model.pathResults[9].path)
        model.moveSearchSelection(by: 1)
        XCTAssertEqual(model.resultTopRow, 2)
    }

    func testScrollingResultsChoosesTheFirstVisibleMatch() {
        let model = manyResultsModel()
        model.moveSearchSelection(by: 2)
        model.scrollList(byRows: 1)
        XCTAssertEqual(model.resultTopRow, 1)
        XCTAssertEqual(model.searchSelection, 1, "the first match on screen becomes the chosen one")
    }

    func testClickingAResultJumpsThatRowNotTheHighlightedOne() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.setSearch("e")
        guard model.searchResults.count >= 2 else { return XCTFail("need two results") }
        let second = model.searchResults[1].path
        await model.chooseSearchResult(path: second)
        XCTAssertEqual(jumps.paths, [second], "a click must not jump to the keyboard-selected row")
    }

    func testChoosingResultYieldsKeyboardBeforeJumping() async {
        var events: [String] = []
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.yieldKeyboard = { events.append("yield") }
        model.jumper = { path, completes in
            events.append("jump")
            return await jumps.jump(path, completes: completes)
        }
        model.setSearch("lab")
        guard let first = model.searchResults.first else { return XCTFail("no result") }
        await model.chooseSearchResult()
        XCTAssertEqual(events, ["yield", "jump"])
        XCTAssert(jumps.paths == [first.path])
        XCTAssertFalse(model.searchActive, "search clears after choosing")
    }

    func testChoosingUsesTheSameUnavailableGuard() async {
        let jumps = RecordedJumps()
        let system = FakeSystem()
        system.folders.remove(home + "/Documents/Lab Notes")
        let model = Gallery.model(system: system, jumps: jumps)
        model.setSearch("lab")
        await model.chooseSearchResult()
        XCTAssertTrue(jumps.paths.isEmpty)
        XCTAssertEqual(model.message, GoTo.Failure.unavailable.message)
    }

    func testSearchClearsOnDialogChangeAndClose() {
        let model = Gallery.model()
        model.setSearch("lab")
        model.dialogClosed()
        XCTAssertFalse(model.searchActive)
        XCTAssertTrue(model.searchResults.isEmpty)
        model.setSearch("lab")
        model.dialogOpened(FolderModel.Dialog(kind: .open, appName: "Inkpad", bundleID: "com.example.inkpad", id: 2))
        XCTAssertFalse(model.searchActive)
    }

    func testEmptySearchIsInactive() {
        let model = Gallery.model()
        model.setSearch("   ")
        XCTAssertFalse(model.searchActive)
        XCTAssertTrue(model.searchResults.isEmpty)
    }

    func testSeedIsImportedOnce() async {
        let preferences = testPreferences()
        let seed = home + "/Documents/Thesis\n" + home + "/Downloads\n"
        let model = Gallery.model(preferences: preferences, seedText: seed)
        model.setSearch("thesis")
        XCTAssertTrue(model.searchResults.contains { $0.path == home + "/Documents/Thesis" })
        // The seed is marked done so a later model with no seed keeps the imported usage.
        let again = Gallery.model(preferences: preferences, seedText: nil)
        again.setSearch("thesis")
        XCTAssertTrue(again.searchResults.contains { $0.path == home + "/Documents/Thesis" })
    }

    func testAllFinderFoldersFeedUsageNotJustTheFront() async {
        let preferences = testPreferences()
        let finder = [home + "/Documents/Thesis", home + "/Downloads", home + "/Desktop"]
        let system = FakeSystem(folders: Set(finder + Gallery.folders))
        let model = Gallery.model(finder: finder, system: system, preferences: preferences)
        model.setSearch("down")
        XCTAssertTrue(model.searchResults.contains { $0.path == home + "/Downloads" })
        model.setSearch("desk")
        XCTAssertTrue(model.searchResults.contains { $0.path == home + "/Desktop" })
    }

    func testSuccessfulJumpIncreasesUsageRank() async {
        let preferences = testPreferences()
        let jumps = RecordedJumps()
        let model = Gallery.model(preferences: preferences, jumps: jumps)
        await model.jump(to: home + "/Downloads")
        let stored = preferences.usage
        XCTAssertGreaterThan(stored.visits(home + "/Downloads"), 0)
    }
}
