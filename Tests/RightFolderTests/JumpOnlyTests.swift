import Foundation
import XCTest
@testable import FolderCore
@testable import RightFolder

/// ⌘Return and ⌘⌃A…⌃L only take the dialog to the folder: the folder isn't chosen, and the panel
/// goes away so the dialog keeps the keyboard for its own Return.
@MainActor
final class JumpOnlyTests: XCTestCase {
    let home = Gallery.home

    // MARK: Reading the key

    func testControlAndALetterIsAQuickKeyThatAlsoChooses() {
        let press = QuickKeys.press(typed: "a", control: true, command: false, option: false)
        XCTAssertEqual(press, QuickPress(letter: "a", completes: true))
    }

    func testCommandWithItOnlyGoesThere() {
        let press = QuickKeys.press(typed: "s", control: true, command: true, option: false)
        XCTAssertEqual(press, QuickPress(letter: "s", completes: false))
    }

    func testOptionIsNotPartOfAQuickKey() {
        XCTAssertNil(QuickKeys.press(typed: "a", control: true, command: false, option: true))
        XCTAssertNil(QuickKeys.press(typed: "a", control: true, command: true, option: true))
    }

    func testWithoutControlItIsNotAQuickKey() {
        XCTAssertNil(QuickKeys.press(typed: "a", control: false, command: false, option: false))
        XCTAssertNil(QuickKeys.press(typed: "a", control: false, command: true, option: false))
    }

    func testOnlyTheHomeRowLettersCount() {
        XCTAssertNil(QuickKeys.press(typed: "b", control: true, command: false, option: false))
        XCTAssertNil(QuickKeys.press(typed: "/", control: true, command: false, option: false))
    }

    // MARK: Model

    func testACommandQuickKeyOnlyGoesToTheFolder() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        let path = model.list.cycle[0]
        await model.quickJump("a", completes: false)
        XCTAssertEqual(jumps.paths, [path])
        XCTAssertEqual(jumps.completes, [false], "⌘⌃A must not ask for the folder to be chosen")
        XCTAssertFalse(model.showsPanel, "the panel goes away so the dialog keeps the keyboard")
    }

    func testAPlainQuickKeyStillChooses() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        await model.quickJump("a")
        XCTAssertEqual(jumps.completes, [true])
        XCTAssertTrue(model.showsPanel, "a plain ⌃A leaves the panel up, as before")
    }

    func testCommandReturnOnlyGoesToTheFolder() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.setSearch("~/Doc")
        await model.chooseSearchResult(completes: false)
        XCTAssertEqual(jumps.paths, [home + "/Documents"])
        XCTAssertEqual(jumps.completes, [false])
        XCTAssertFalse(model.showsPanel)
        XCTAssertEqual(model.searchText, "", "the box still clears")
    }

    func testPlainReturnStillChooses() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.setSearch("~/Doc")
        await model.chooseSearchResult()
        XCTAssertEqual(jumps.completes, [true])
        XCTAssertTrue(model.showsPanel)
    }

    func testAFailedJumpOnlyLeavesThePanelUpWithItsMessage() async {
        let jumps = RecordedJumps()
        jumps.result = .failed(.noField)
        let model = Gallery.model(jumps: jumps)
        await model.quickJump("a", completes: false)
        XCTAssertTrue(model.showsPanel, "nothing was visited, so there is no reason to hide the panel")
        XCTAssertNotNil(model.message)
    }

    // MARK: Staying hidden

    func testTheSameDialogFoundAgainKeepsThePanelAway() async {
        // Go to Folder opening and closing loses the dialog for a moment and finds it again.
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        await model.quickJump("a", completes: false)
        XCTAssertFalse(model.showsPanel)
        model.dialogClosed()
        model.dialogOpened(Gallery.inkpad)
        XCTAssertFalse(model.showsPanel, "the same dialog found again must not bring the panel back")
    }

    func testANewDialogBringsThePanelBack() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        await model.quickJump("a", completes: false)
        model.dialogClosed()
        model.dialogOpened(FolderModel.Dialog(kind: .open, appName: "Inkpad", bundleID: "com.example.inkpad", id: 2))
        XCTAssertTrue(model.showsPanel)
    }

    func testTheShortcutBringsThePanelBackAfterAJumpOnly() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        await model.quickJump("a", completes: false)
        XCTAssertFalse(model.showsPanel)
        let before = jumps.paths.count
        await model.step(backwards: false)
        XCTAssertTrue(model.showsPanel, "⌃⌥J is a request for the panel back")
        XCTAssertEqual(jumps.paths.count, before, "and only that: it must not jump somewhere else")
    }

    func testTheShortcutStepsAgainOnceThePanelIsBack() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        await model.quickJump("a", completes: false)
        await model.step(backwards: false)
        let before = jumps.paths.count
        await model.step(backwards: false)
        XCTAssertEqual(jumps.paths.count, before + 1, "with the panel back, the next press steps through the folders")
        XCTAssertEqual(jumps.completes.last, true, "and a plain step still chooses")
    }

    func testEscapeThenTheShortcutStillSteps() async {
        // Escape is a different story: the shortcut has always brought the panel back and stepped.
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.dismiss()
        await model.step(backwards: false)
        XCTAssertTrue(model.showsPanel)
        XCTAssertEqual(jumps.paths.count, 1)
    }

    // MARK: zoxide

    func testAQuickKeyJumpIsWrittenIntoZoxide() async {
        let zoxide = FakeZoxide(installed: true)
        let model = Gallery.model(zoxide: zoxide)
        await model.quickJump("a")
        XCTAssertEqual(zoxide.written, [model.list.cycle[0]], "picking with ⌃A learns the folder too")
    }

    func testAJumpOnlyIsWrittenIntoZoxideToo() async {
        let zoxide = FakeZoxide(installed: true)
        let model = Gallery.model(zoxide: zoxide)
        await model.quickJump("a", completes: false)
        XCTAssertEqual(zoxide.written, [model.list.cycle[0]], "only visiting is still visiting")
    }

    func testAReturnOnASearchResultIsWrittenIntoZoxide() async {
        let zoxide = FakeZoxide(installed: true)
        let model = Gallery.model(zoxide: zoxide)
        model.setSearch("lab")
        await model.chooseSearchResult()
        XCTAssertEqual(zoxide.written, [home + "/Documents/Lab Notes"])
    }
}
