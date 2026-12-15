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
}
