import AppKit
import Foundation
import SwiftUI
import XCTest
@testable import FolderCore
@testable import RightFolder

/// The search UI, rendered into a window that is never shown. Checks the real panel view draws a
/// search field and the ranked results, and saves a picture when SCREENSHOT_DIR is set.
@MainActor
final class SearchViewTests: XCTestCase {
    func testPanelAlwaysKeyableButOnlyTakesKeyIfNeeded() {
        // The bug was a canBecomeKey that flipped with focus: after the first search it went false
        // and later clicks could not focus the field. Now it is fixed. The panel takes the keyboard
        // once, when it appears (see PanelKeyboardTests); becomesKeyOnlyIfNeeded keeps a click on a
        // folder row from taking it back from the dialog afterwards.
        let panel = JumpWindow(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        XCTAssertTrue(panel.canBecomeKey)
        panel.becomesKeyOnlyIfNeeded = true
        XCTAssertTrue(panel.becomesKeyOnlyIfNeeded)
        let field = SearchInputField.Field()
        XCTAssertTrue(field.needsPanelToBecomeKey)
    }

    func testPanelMinimumHeight() {
        // One folder used to leave a tiny panel; search results were cut off. The controller now
        // has a floor as well as a ceiling.
        XCTAssertEqual(JumpPanelController.minHeight, 240)
        XCTAssertGreaterThan(JumpPanelController.maxHeight, JumpPanelController.minHeight)
    }

    func testSearchChangesWhatThePanelDraws() {
        // Same folders, only the search state differs. Before a search UI exists these render
        // identically; with it, the field and ranked results change the picture.
        let idle = Gallery.model()
        let searching = Gallery.model()
        searching.setSearch("lab")
        let idleImage = render(JumpView(model: idle, tint: WindowTests.blue), size: NSSize(width: 268, height: 320))
        let searchImage = render(JumpView(model: searching, tint: WindowTests.blue), size: NSSize(width: 268, height: 320))
        XCTAssertNotEqual(signature(idleImage), signature(searchImage))
    }

    func testSearchFieldAndResultsRender() {
        let model = Gallery.model()
        model.setSearch("lab")
        XCTAssertFalse(model.searchResults.isEmpty)
        let image = render(JumpView(model: model, tint: WindowTests.blue), size: NSSize(width: 268, height: 320))
        XCTAssert(colors(in: image) > 8)
    }

    func testNoMatchesRenders() {
        let model = Gallery.model()
        model.setSearch("zzzz")
        XCTAssertTrue(model.searchResults.isEmpty)
        let image = render(JumpView(model: model, tint: WindowTests.blue), size: NSSize(width: 268, height: 200))
        XCTAssert(colors(in: image) > 4)
    }

    func testSaveSearchScreenshot() {
        // SCREENSHOT_DIR=docs swift test --filter testSaveSearchScreenshot
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        let model = Gallery.model()
        model.setSearch("lab")
        let image = render(JumpView(model: model, tint: WindowTests.blue), size: NSSize(width: 268, height: 320))
        let url = URL(fileURLWithPath: folder).appendingPathComponent("screenshot-search.png")
        try? image.representation(using: .png, properties: [:])?.write(to: url)
    }

    func testSaveSearchSceneScreenshot() {
        // The dialog and the searching panel together, for the usage guide.
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        let model = Gallery.model()
        model.setSearch("lab")
        let scene = DialogScene(model: model)
        let image = render(scene, size: WindowTests.sceneSize)
        let url = URL(fileURLWithPath: folder).appendingPathComponent("screenshot-search-scene.png")
        try? image.representation(using: .png, properties: [:])?.write(to: url)
    }

    func testPathModeRendersItsFolders() {
        // SCREENSHOT_DIR=docs swift test --filter testPathModeRendersItsFolders
        let model = Gallery.model()
        model.setSearch("~/Do")
        XCTAssertFalse(model.pathResults.isEmpty)
        let image = render(JumpView(model: model, tint: WindowTests.blue), size: NSSize(width: 268, height: 400))
        XCTAssert(colors(in: image) > 8)
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("screenshot-path-mode.png")
        try? image.representation(using: .png, properties: [:])?.write(to: url)
    }

    func testScrollingMovesTheListWindow() {
        // Nine slots; scrolling swaps the rows under the keys instead of moving the keys.
        let extra = ["Notes", "Papers", "Photos", "Archive", "Teaching"].map { Gallery.home + "/Documents/" + $0 }
        let system = FakeSystem(folders: Set(Gallery.folders + extra))
        let model = Gallery.model(favorites: Gallery.favorites + extra, system: system)
        let size = NSSize(width: 268, height: 620)
        let top = render(JumpView(model: model, tint: WindowTests.blue), size: size)
        XCTAssertTrue(model.scrollList(byRows: 2))
        let scrolled = render(JumpView(model: model, tint: WindowTests.blue), size: size)
        XCTAssertNotEqual(signature(top), signature(scrolled), "the rows moved under the keys")
    }

    func testScrollingPathResultsMovesTheWindow() {
        // The matches use the same nine slots as the list: scrolling swaps rows under the keys.
        let many = (0..<12).map { Gallery.home + "/Many/F\($0)" }
        let system = FakeSystem(folders: Set(Gallery.folders + many))
        let model = Gallery.model(favorites: [], recents: [], system: system)
        model.setSearch(Gallery.home + "/Many/")
        let size = NSSize(width: 268, height: 620)
        let top = render(JumpView(model: model, tint: WindowTests.blue), size: size)
        XCTAssertTrue(model.scrollList(byRows: 2))
        let scrolled = render(JumpView(model: model, tint: WindowTests.blue), size: size)
        XCTAssertNotEqual(signature(top), signature(scrolled), "the matches moved under the keys")
    }

    func testTheListHighlightsTheChosenRow() {
        // The plain list draws a highlight on the chosen row, the way search results do.
        let plain = Gallery.model()
        let chosen = Gallery.model()
        chosen.moveSelection(by: 1)
        let size = NSSize(width: 268, height: 420)
        let plainImage = render(JumpView(model: plain, tint: WindowTests.blue), size: size)
        let chosenImage = render(JumpView(model: chosen, tint: WindowTests.blue), size: size)
        XCTAssertNotEqual(signature(plainImage), signature(chosenImage), "the highlight moved a row")
    }

    func testALongListRendersAndScrolls() {
        // More folders than the nine rows on screen: each still gets its key, and the rest scroll.
        let extra = ["Notes", "Papers", "Photos", "Archive", "Teaching"].map { Gallery.home + "/Documents/" + $0 }
        let system = FakeSystem(folders: Set(Gallery.folders + extra))
        let model = Gallery.model(favorites: Gallery.favorites + extra, system: system)
        XCTAssertGreaterThan(model.list.all.count, JumpView.visibleRows)
        let image = render(JumpView(model: model, tint: WindowTests.blue), size: NSSize(width: 268, height: 620))
        XCTAssert(colors(in: image) > 8)
        guard let folder = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"] else { return }
        let url = URL(fileURLWithPath: folder).appendingPathComponent("screenshot-quick-keys.png")
        try? image.representation(using: .png, properties: [:])?.write(to: url)
    }

    // MARK: Rendering (same approach as WindowTests; never on screen)

    private func render(_ view: some View, size: NSSize) -> NSBitmapImageRep {
        let host = NSHostingView(rootView: view.frame(width: size.width, height: size.height))
        host.frame = NSRect(origin: .zero, size: size)
        host.appearance = NSAppearance(named: .aqua)
        let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = host
        host.layoutSubtreeIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        host.layoutSubtreeIfNeeded()
        let image = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
        host.cacheDisplay(in: host.bounds, to: image)
        return image
    }

    private func signature(_ image: NSBitmapImageRep) -> String {
        var bytes = [UInt8]()
        for x in stride(from: 0, to: image.pixelsWide, by: 5) {
            for y in stride(from: 0, to: image.pixelsHigh, by: 5) {
                guard let color = image.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                bytes += [UInt8(color.redComponent * 255), UInt8(color.greenComponent * 255), UInt8(color.blueComponent * 255)]
            }
        }
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private func colors(in image: NSBitmapImageRep) -> Int {
        var seen = Set<UInt32>()
        for x in stride(from: 0, to: image.pixelsWide, by: 7) {
            for y in stride(from: 0, to: image.pixelsHigh, by: 7) {
                guard let color = image.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB) else { continue }
                let r = UInt32(color.redComponent * 31), g = UInt32(color.greenComponent * 31), b = UInt32(color.blueComponent * 31)
                seen.insert(r << 10 | g << 5 | b)
            }
        }
        return seen.count
    }
}
