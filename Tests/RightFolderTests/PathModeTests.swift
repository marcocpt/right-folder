import Foundation
import XCTest
@testable import FolderCore
@testable import RightFolder

/// Typing a path in the search box, picking a folder with a quick key, and the folder being added
/// to zoxide's history as well as the app's own.
@MainActor
final class PathModeTests: XCTestCase {
    let home = Gallery.home

    // MARK: Typing a path

    func testALeadingSlashOrTildeTurnsTheSearchIntoAPath() {
        let model = Gallery.model()
        model.setSearch("lab")
        XCTAssertEqual(model.searchMode, .frecent)
        XCTAssertTrue(model.pathResults.isEmpty)

        model.setSearch("~/Do")
        XCTAssertEqual(model.searchMode, .path)
        XCTAssertEqual(model.pathResults.map(\.info.name), ["Documents", "Downloads"])
    }

    func testThePathListsOnlyFoldersInsideIt() {
        let model = Gallery.model()
        model.setSearch("~/")
        XCTAssertEqual(model.pathResults.map(\.info.name), ["Desktop", "Documents", "Downloads"])
        model.setSearch("/Users/")
        XCTAssertEqual(model.pathResults.map(\.path), [home])
    }

    func testTabCompletesTheHighlightedFolder() {
        let model = Gallery.model()
        model.setSearch("~/Doc")
        XCTAssertTrue(model.tabComplete())
        XCTAssertEqual(model.searchText, "~/Documents/")
        // The next level is what's offered now.
        XCTAssertEqual(model.pathResults.map(\.info.name), ["Lab Notes", "Thesis"])
    }

    func testShiftTabGoesUpAFolder() {
        let model = Gallery.model()
        model.setSearch("~/Documents/Thesis/")
        XCTAssertTrue(model.tabComplete(backwards: true))
        XCTAssertEqual(model.searchText, "~/Documents/")
    }

    func testTabDoesNothingWhileSearchingByName() {
        let model = Gallery.model()
        model.setSearch("lab")
        XCTAssertFalse(model.tabComplete())
        XCTAssertEqual(model.searchText, "lab")
    }

    func testTabDoesNothingWhenNothingMatches() {
        let model = Gallery.model()
        model.setSearch("~/zzz")
        XCTAssertTrue(model.pathResults.isEmpty)
        XCTAssertFalse(model.tabComplete())
        XCTAssertEqual(model.searchText, "~/zzz", "an empty list must not eat what was typed")
    }

    func testReturnGoesToAPathTypedInFull() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.setSearch("~/Documents/Thesis/")
        await model.chooseSearchResult()
        XCTAssertEqual(jumps.paths, [home + "/Documents/Thesis"])
        XCTAssertEqual(model.searchText, "", "the box clears once it's gone")
        XCTAssertEqual(model.searchMode, .frecent)
    }

    func testAPathNotInTheListsCanStillBeGoneTo() async {
        // The point of typing a path: folders you've never pinned or visited are reachable too.
        let jumps = RecordedJumps()
        let model = Gallery.model(favorites: [], recents: [], jumps: jumps)
        model.setSearch("~/Desktop/")
        await model.chooseSearchResult()
        XCTAssertEqual(jumps.paths, [home + "/Desktop"])
    }

    func testAFolderThatIsNotThereIsNotGoneTo() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.setSearch("~/Nothing Here/")
        await model.chooseSearchResult()
        XCTAssertTrue(jumps.paths.isEmpty)
    }

    // MARK: Quick keys

    func testQuickKeysFollowTheOrderTheListShows() {
        let model = Gallery.model()
        let cycle = model.list.cycle
        let keys = model.quickKeys
        XCTAssertEqual(keys[cycle[0]], "a")
        XCTAssertEqual(keys[cycle[1]], "s")
        XCTAssertEqual(keys[cycle[2]], "d")
        XCTAssertEqual(keys.count, min(9, cycle.count))
    }

    func testAGreyedRowKeepsItsSlotKey() {
        // Keys are fixed to the screen slots, so a folder that can't be gone to still owns its
        // key and the rows after it keep theirs.
        let system = FakeSystem()
        system.folders.remove(home + "/Documents/Lab Notes")
        let model = Gallery.model(system: system)
        XCTAssertEqual(model.quickKeys[home + "/Documents/Lab Notes"], "d", "a greyed-out favorite keeps its slot's key")
        XCTAssertEqual(model.quickKeys[home + "/Library/Mobile Documents/com~apple~CloudDocs/Reading"], "f", "the rows after it don't shift")
        XCTAssertEqual(model.quickKeys[home + "/Desktop"], "k", "and the last one keeps its key")
    }

    func testAQuickKeyGoesToThatFolder() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        await model.quickJump("d")
        XCTAssertEqual(jumps.paths, [model.list.cycle[2]])
    }

    func testQuickKeysWorkOnSearchResultsToo() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.setSearch("~/")
        await model.quickJump("s")
        XCTAssertEqual(jumps.paths, [home + "/Documents"])
    }

    func testAKeyWithNoFolderBehindItDoesNothing() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(finder: [], favorites: [], recents: [], jumps: jumps)
        await model.quickJump("l")
        XCTAssertTrue(jumps.paths.isEmpty)
    }

    // MARK: zoxide

    func testAJumpIsWrittenIntoZoxideToo() async {
        let zoxide = FakeZoxide(installed: true)
        let model = Gallery.model(zoxide: zoxide)
        await model.jump(to: home + "/Desktop")
        XCTAssertEqual(zoxide.written, [home + "/Desktop"])
    }

    func testWithoutZoxideThePanelSaysSoOnceAndKeepsItsOwnHistory() async {
        let zoxide = FakeZoxide(installed: false)
        let model = Gallery.model(zoxide: zoxide)
        model.noteDuration = 0.05
        await model.jump(to: home + "/Desktop")
        XCTAssertTrue(model.message?.contains("zoxide") == true, "the panel says zoxide isn't installed")
        XCTAssertTrue(zoxide.written.isEmpty)
        XCTAssertTrue(model.recents.paths.contains(home + "/Desktop"), "the app's own history still learns it")

        // The note goes away by itself, and isn't repeated on the next jump.
        try? await Task.sleep(nanoseconds: 200_000_000)
        XCTAssertNil(model.message)
        await model.jump(to: home + "/Documents")
        XCTAssertNil(model.message, "said once, not on every jump")
    }

    func testNothingIsWrittenWhenRememberingIsOff() async {
        let zoxide = FakeZoxide(installed: true)
        let model = Gallery.model(zoxide: zoxide)
        model.setRemembersRecents(false)
        await model.jump(to: home + "/Desktop")
        XCTAssertTrue(zoxide.written.isEmpty, "turning history off turns all of it off")
    }

    func testAFailedJumpWritesNothing() async {
        let zoxide = FakeZoxide(installed: true)
        let jumps = RecordedJumps()
        jumps.result = .failed(.dialogGone)
        let model = Gallery.model(jumps: jumps, zoxide: zoxide)
        await model.jump(to: home + "/Desktop")
        XCTAssertTrue(zoxide.written.isEmpty, "nothing was visited, so nothing is learned")
    }

    func testQuickKeysAreIgnoredOnceThePanelIsAway() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.dismiss()
        await model.quickJump("a")
        XCTAssertTrue(jumps.paths.isEmpty)
    }

    func testAJumpIsRecordedEvenIfTheDialogChangesMidway() async {
        // Going to a folder can make the watcher see a dialog it hasn't seen before. The visit
        // happened, so the history must learn it all the same.
        let jumps = RecordedJumps()
        jumps.delay = 0.05
        let zoxide = FakeZoxide(installed: true)
        let model = Gallery.model(jumps: jumps, zoxide: zoxide)
        let jump = Task { await model.jump(to: home + "/Downloads") }
        try? await Task.sleep(for: .seconds(0.01))
        model.dialogClosed()
        model.dialogOpened(FolderModel.Dialog(kind: .save, appName: "Inkpad", bundleID: "com.example.inkpad", id: 2))
        await jump.value
        XCTAssertEqual(zoxide.written, [home + "/Downloads"])
        XCTAssertTrue(model.recents.paths.contains(home + "/Downloads"))
    }

    func testThePanelShowsNineRowsAtOnce() {
        XCTAssertEqual(JumpView.visibleRows, 9, "one row for each quick key, and the rest scrolls")
    }

    // MARK: The list's window, the highlight and Return

    /// A list longer than the nine slots: the extra favorites make it scroll.
    private func longModel(jumps: RecordedJumps = RecordedJumps()) -> FolderModel {
        let extra = (0..<6).map { Gallery.home + "/Documents/Extra\($0)" }
        let system = FakeSystem(folders: Set(Gallery.folders + extra))
        return Gallery.model(favorites: Gallery.favorites + extra, system: system, jumps: jumps)
    }

    func testTheQuickKeysStandForTheRowsOnScreen() {
        let model = longModel()
        let rows = model.list.all
        XCTAssertGreaterThan(rows.count, JumpView.visibleRows)
        XCTAssertEqual(model.quickKeys[rows[0].path], "a")
        XCTAssertEqual(model.quickKeys[rows[8].path], "l")
        XCTAssertNil(model.quickKeys[rows[9].path], "the tenth row is below the window")
        // The rows move under the keys: the first row on screen always takes the first key.
        XCTAssertTrue(model.scrollList(byRows: 2))
        XCTAssertEqual(model.quickKeys[rows[2].path], "a")
        XCTAssertEqual(model.quickKeys[rows[10].path], "l")
        XCTAssertNil(model.quickKeys[rows[1].path], "a row scrolled out of view has no key")
    }

    func testScrollingStopsAtTheEndsOfTheList() {
        let model = longModel()
        let count = model.list.all.count
        model.scrollList(byRows: 99)
        XCTAssertEqual(model.listTopRow, count - JumpView.visibleRows)
        model.scrollList(byRows: -99)
        XCTAssertEqual(model.listTopRow, 0)
    }

    func testRemovingRowsAboveTheWindowPullsItBack() {
        // Unpinning from the panel shortens the list under the window; it must not end up past
        // the end with empty slots.
        let model = longModel()
        model.scrollList(byRows: 3)
        for path in model.list.favorites.prefix(3).map(\.path) { model.unpin(path) }
        XCTAssertEqual(model.visibleListRows.count, min(JumpView.visibleRows, model.list.all.count))
        XCTAssertEqual(model.listTopRow, max(model.list.all.count - JumpView.visibleRows, 0))
    }

    func testScrollingLetsGoOfTheHighlight() {
        let model = longModel()
        model.moveSelection(by: 2)
        XCTAssertNotNil(model.listSelection)
        model.scrollList(byRows: 1)
        XCTAssertNil(model.listSelection, "the first row on screen is the chosen one after scrolling")
        XCTAssertEqual(model.selectedListPath, model.list.all[1].path)
    }

    func testTheArrowsMoveTheHighlightThroughTheList() {
        let model = Gallery.model()
        let cycle = model.list.cycle
        XCTAssertEqual(model.selectedListPath, cycle[0], "the first row is highlighted to begin with")
        model.moveSelection(by: 1)
        XCTAssertEqual(model.selectedListPath, cycle[1])
        model.moveSelection(by: -1)
        XCTAssertEqual(model.selectedListPath, cycle[0])
        model.moveSelection(by: -1)
        XCTAssertEqual(model.selectedListPath, cycle[0], "it stops at the top")
    }

    func testTheArrowsScrollOneRowToKeepTheHighlightOnScreen() {
        let model = longModel()
        let rows = model.list.all
        for _ in 0..<JumpView.visibleRows { model.moveSelection(by: 1) }
        XCTAssertEqual(model.selectedListPath, rows[JumpView.visibleRows].path)
        XCTAssertEqual(model.listTopRow, 1, "moving past the last slot scrolls exactly one row")
        XCTAssertEqual(model.visibleListRows.first?.path, rows[1].path)
        XCTAssertEqual(model.visibleListRows.last?.path, rows[JumpView.visibleRows].path)
        model.moveSelection(by: 1)
        XCTAssertEqual(model.listTopRow, 2, "one more row, never a half row")
    }

    func testTheArrowsStepOverAGreyedRow() {
        // A favorite whose folder is gone stays listed, greyed, in its slot; the arrows just step
        // over it instead of selecting it.
        let gone = Gallery.home + "/Gone"
        let model = Gallery.model(favorites: [gone] + Gallery.favorites)
        let rows = model.list.all
        guard let index = rows.firstIndex(where: { $0.path == gone }) else { return XCTFail("the greyed favorite is listed") }
        XCTAssertFalse(rows[index].availability.canJump)
        model.moveSelection(by: 2)
        XCTAssertEqual(model.selectedListPath, rows[index + 1].path, "the arrows step over a row that can't be gone to")
    }

    func testReturnGoesToTheHighlightedRow() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.moveSelection(by: 2)
        await model.chooseSearchResult()
        XCTAssertEqual(jumps.paths, [model.list.cycle[2]])
    }

    func testReturnGoesToTheFirstRowOnScreen() async {
        let jumps = RecordedJumps()
        let model = longModel(jumps: jumps)
        model.scrollList(byRows: 2)
        await model.chooseSearchResult()
        XCTAssertEqual(jumps.paths, [model.list.all[2].path])
    }

    func testAQuickKeyHighlightsTheRowItPicksWithoutScrolling() async {
        let jumps = RecordedJumps()
        let model = longModel(jumps: jumps)
        model.scrollList(byRows: 2)
        await model.quickJump("s")
        XCTAssertEqual(model.listSelection, model.list.all[3].path, "the picked row is left highlighted")
        XCTAssertEqual(model.listTopRow, 2, "picking with a key never scrolls the list")
    }

    func testANewDialogStartsFromTheTopAgain() {
        let model = longModel()
        model.scrollList(byRows: 2)
        model.moveSelection(by: 1)
        model.dialogOpened(FolderModel.Dialog(kind: .open, appName: "Inkpad", bundleID: "com.example.inkpad", id: 2))
        XCTAssertNil(model.listSelection)
        XCTAssertEqual(model.listTopRow, 0)
        XCTAssertEqual(model.selectedListPath, model.list.all.first?.path)
    }

    func testEscapePutsTheListBackAtTheTop() {
        let model = longModel()
        model.scrollList(byRows: 2)
        model.moveSelection(by: 1)
        model.dismiss()
        XCTAssertNil(model.listSelection)
        XCTAssertEqual(model.listTopRow, 0)
    }

    func testTestsNeverWriteToARealZoxide() {
        // The model says nothing about zoxide unless the app wires one up.
        let model = Gallery.model()
        XCTAssertNil(model.zoxide)
    }
}

/// The real disk, for the one thing a fake can't show: that listing a folder works.
@MainActor
final class LiveListingTests: XCTestCase {
    func testTheHomeFolderIsListed() {
        let home = NSHomeDirectory()
        let entries = LiveListing().entries(of: home)
        XCTAssertNotNil(entries)
        XCTAssertTrue(entries?.contains { $0.name == "Library" } == true)
        let query = PathInput.parse(home + "/", home: home)
        XCTAssertEqual(query?.directory, home)
        let folders = PathCompletion.suggestions(
            for: query!, context: PathContext(home: home, mounts: [Mount(path: "/", name: "Macintosh HD", isLocal: true)]),
            listing: LiveListing()
        )
        XCTAssertTrue(folders.contains { $0.info.name == "Desktop" }, "got: \(folders.prefix(5).map(\.info.name))")
    }
}
