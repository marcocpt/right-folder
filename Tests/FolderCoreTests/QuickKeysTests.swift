import Foundation
import XCTest
@testable import FolderCore

/// The nine keys that pick a folder without the mouse.
final class QuickKeysTests: XCTestCase {
    func testTheKeysAreTheHomeRow() {
        XCTAssertEqual(QuickKeys.letters, ["a", "s", "d", "f", "g", "h", "j", "k", "l"])
        XCTAssertEqual(QuickKeys.count, 9)
    }

    func testOnlyTheFirstNineFoldersGetAKey() {
        let paths = (0..<12).map { "/folder/\($0)" }
        let keys = QuickKeys.assign(to: paths)
        XCTAssertEqual(keys.count, 9)
        XCTAssertEqual(keys["/folder/0"], "a")
        XCTAssertEqual(keys["/folder/8"], "l")
        XCTAssertNil(keys["/folder/9"], "the tenth folder has no key")
    }

    func testALetterIsReadWhateverItsCase() {
        XCTAssertEqual(QuickKeys.letter(typed: "a"), "a")
        XCTAssertEqual(QuickKeys.letter(typed: "A"), "a")
        XCTAssertNil(QuickKeys.letter(typed: "b"), "b isn't one of the nine")
        XCTAssertNil(QuickKeys.letter(typed: "aa"))
        XCTAssertNil(QuickKeys.letter(typed: nil))
    }

    func testTheKeyIsWrittenTheWayItIsPressed() {
        XCTAssertEqual(QuickKeys.label("a"), "⌃A")
        XCTAssertEqual(QuickKeys.label("l"), "⌃L")
    }

    func testTheLetterAtIndex() {
        XCTAssertEqual(QuickKeys.letter(at: 0), "a")
        XCTAssertEqual(QuickKeys.letter(at: 8), "l")
        XCTAssertNil(QuickKeys.letter(at: 9))
        XCTAssertNil(QuickKeys.letter(at: -1))
    }

    // MARK: What's on screen

    func testTheKeysStandForTheRowsOnScreen() {
        // The list has scrolled: the first row is above the window, so it gets no key.
        let frames = [
            "/a": CGRect(x: 0, y: -60, width: 200, height: 38),
            "/b": CGRect(x: 0, y: 0, width: 200, height: 38),
            "/c": CGRect(x: 0, y: 40, width: 200, height: 38),
            "/d": CGRect(x: 0, y: 80, width: 200, height: 38),
        ]
        let onScreen = QuickKeys.onScreen(
            ["/a", "/b", "/c", "/d"], frames: frames,
            viewport: CGRect(x: 0, y: 0, width: 200, height: 120)
        )
        XCTAssertEqual(onScreen, ["/b", "/c", "/d"])
        XCTAssertEqual(QuickKeys.assign(to: onScreen)["/b"], "a", "the first row on screen is the first key")
    }

    func testScrollingMovesTheKeysWithTheRows() {
        let paths = ["/a", "/b", "/c"]
        let top = [
            "/a": CGRect(x: 0, y: 0, width: 200, height: 38),
            "/b": CGRect(x: 0, y: 40, width: 200, height: 38),
            "/c": CGRect(x: 0, y: 80, width: 200, height: 38),
        ]
        let scrolled = top.mapValues { $0.offsetBy(dx: 0, dy: -40) }
        let viewport = CGRect(x: 0, y: 0, width: 200, height: 80)
        XCTAssertEqual(QuickKeys.onScreen(paths, frames: top, viewport: viewport), ["/a", "/b"])
        XCTAssertEqual(QuickKeys.onScreen(paths, frames: scrolled, viewport: viewport), ["/b", "/c"])
    }

    func testARowThePanelNeverSawIsNotOnScreen() {
        let frames = ["/a": CGRect(x: 0, y: 0, width: 200, height: 38)]
        XCTAssertEqual(QuickKeys.onScreen(["/a", "/b"], frames: frames, viewport: CGRect(x: 0, y: 0, width: 200, height: 120)), ["/a"])
    }
}
