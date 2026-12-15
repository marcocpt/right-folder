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

    func testAFolderThatCantBeGoneToDoesNotUseUpAKey() {
        let system = FakeSystem()
        system.folders.remove(home + "/Documents/Lab Notes")
        let model = Gallery.model(system: system)
        XCTAssertNil(model.quickKeys[home + "/Documents/Lab Notes"], "a greyed-out favorite has no key")
        XCTAssertEqual(model.quickKeys[home + "/Library/Mobile Documents/com~apple~CloudDocs/Reading"], "d", "so the next folder takes the key it would have had")
        XCTAssertEqual(model.quickKeys[home + "/Desktop"], "j", "and the last one still has the last key")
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

    // MARK: The rows on screen, the highlight and Return

    func testTheQuickKeysFollowTheRowsOnScreen() {
        let model = Gallery.model()
        let cycle = model.list.cycle
        // Scrolled to the middle of the list: the keys stand for those rows, not the first nine.
        model.setVisibleListPaths([cycle[2], cycle[3]])
        XCTAssertEqual(model.quickKeys[cycle[2]], "a")
        XCTAssertEqual(model.quickKeys[cycle[3]], "s")
        XCTAssertNil(model.quickKeys[cycle[0]], "a row scrolled out of view has no key")
    }

    func testTheQuickKeysStartAtTheTopUntilThePanelSaysOtherwise() {
        let model = Gallery.model()
        XCTAssertEqual(model.quickKeys[model.list.cycle[0]], "a")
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
        XCTAssertEqual(model.listReveal, 2, "the panel scrolls for each move that actually happened")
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
        let model = Gallery.model(jumps: jumps)
        let cycle = model.list.cycle
        model.setVisibleListPaths([cycle[3], cycle[4]])
        await model.chooseSearchResult()
        XCTAssertEqual(jumps.paths, [cycle[3]])
    }

    func testAQuickKeyHighlightsTheRowItPicksWithoutScrolling() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        let cycle = model.list.cycle
        await model.quickJump("s")
        XCTAssertEqual(model.listSelection, cycle[1], "the picked row is left highlighted")
        XCTAssertEqual(model.listReveal, 0, "picking with a key never scrolls the list")
    }

    func testANewDialogStartsFromTheTopAgain() {
        let model = Gallery.model()
        model.moveSelection(by: 2)
        XCTAssertEqual(model.listSelection, model.list.cycle[2])
        model.dialogOpened(FolderModel.Dialog(kind: .open, appName: "Inkpad", bundleID: "com.example.inkpad", id: 2))
        XCTAssertNil(model.listSelection)
        XCTAssertEqual(model.selectedListPath, model.list.cycle.first)
    }

    func testANewDialogKeepsTheKeysOnTheRowsOnScreen() {
        // The panel keeps its scroll position when the next dialog opens, so the rows it last
        // reported are still the ones on screen. Wiping them would put the keys back on the top
        // of the list, out of sight.
        let model = Gallery.model()
        let cycle = model.list.cycle
        model.setVisibleListPaths([cycle[3], cycle[4]])
        model.dialogOpened(FolderModel.Dialog(kind: .save, appName: "Inkpad", bundleID: "com.example.inkpad", id: 2))
        XCTAssertEqual(model.quickKeys[cycle[3]], "a", "the first row on screen keeps the first key")
        XCTAssertNil(model.quickKeys[cycle[0]], "a row scrolled out of view has no key")
        XCTAssertEqual(model.selectedListPath, cycle[3], "the first row on screen is the one highlighted")
    }

    func testDismissingThePanelKeepsTheKeysOnTheRowsOnScreen() {
        let model = Gallery.model()
        let cycle = model.list.cycle
        model.setVisibleListPaths([cycle[2], cycle[3]])
        model.dismiss()
        XCTAssertEqual(model.quickKeys[cycle[2]], "a")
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
