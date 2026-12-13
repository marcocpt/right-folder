import AppKit
import Foundation
import SwiftUI
import XCTest
@testable import FolderCore
@testable import RightFolder

/// The panel's keyboard: it arrives with the cursor in the search box, Escape puts it away and
/// gives the dialog its keyboard back, and the shortcut brings it back.
@MainActor
final class PanelKeyboardTests: XCTestCase {
    func testPanelAppearsWithTheCursorInTheSearchBox() {
        // Typing used to go to the dialog: the panel only took the keyboard once you clicked the
        // field, so the first letters of a search went nowhere.
        let model = Gallery.model()
        let controller = JumpPanelController(view: JumpView(model: model))
        controller.show(beside: nil)
        XCTAssertTrue(controller.isEditingSearch, "the search field should have the cursor as soon as the panel appears")
        controller.hide()
    }

    func testEscapePutsThePanelAwayUntilTheNextDialog() {
        let model = Gallery.model()
        XCTAssertTrue(model.showsPanel)
        model.dismiss()
        XCTAssertFalse(model.showsPanel, "Escape takes the panel away")
        XCTAssertTrue(model.offersPanel, "the dialog is still open, so the shortcut can bring it back")
        XCTAssertEqual(model.searchText, "", "and the search it was showing is gone")

        // The next dialog starts with the panel again.
        model.dialogOpened(FolderModel.Dialog(kind: .open, appName: "Inkpad", bundleID: "com.example.inkpad", id: 2))
        XCTAssertTrue(model.showsPanel)
    }

    func testTheShortcutBringsThePanelBack() async {
        let jumps = RecordedJumps()
        let model = Gallery.model(jumps: jumps)
        model.dismiss()
        XCTAssertFalse(model.showsPanel)
        await model.step(backwards: false)
        XCTAssertTrue(model.showsPanel, "asking for the next folder is a request for the panel back")
        XCTAssertEqual(jumps.paths.count, 1)
    }

    func testClosingTheDialogForgetsTheEscape() {
        let model = Gallery.model()
        model.dismiss()
        model.dialogClosed()
        model.dialogOpened(Gallery.inkpad)
        XCTAssertTrue(model.showsPanel)
    }
}
