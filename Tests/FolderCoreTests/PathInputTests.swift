import Foundation
import XCTest
@testable import FolderCore

/// Typing a path in the search box: `/` or `~` first, then the folder to list and the start of a
/// name inside it.
final class PathInputTests: XCTestCase {
    let home = "/Users/robin"

    func testASlashOrTildeStartsAPath() {
        XCTAssertTrue(PathInput.isPath("/Users"))
        XCTAssertTrue(PathInput.isPath("~"))
        XCTAssertTrue(PathInput.isPath("~/Documents"))
        XCTAssertFalse(PathInput.isPath("lab"))
        XCTAssertFalse(PathInput.isPath(""))
        XCTAssertFalse(PathInput.isPath(" Users"))
    }

    func testParseSplitsTheFolderToLookInFromTheNameBeingTyped() {
        let query = PathInput.parse("/Users/ro", home: home)
        XCTAssertEqual(query?.directory, "/Users")
        XCTAssertEqual(query?.fragment, "ro")
        XCTAssertEqual(query?.expanded, "/Users/ro")
        XCTAssertEqual(query?.includesHidden, false)
    }

    func testATrailingSlashListsWhatIsInside() {
        let query = PathInput.parse("/Users/robin/Documents/", home: home)
        XCTAssertEqual(query?.directory, "/Users/robin/Documents")
        XCTAssertEqual(query?.fragment, "")
    }

    func testTheRootListsItsOwnContents() {
        let query = PathInput.parse("/", home: home)
        XCTAssertEqual(query?.directory, "/")
        XCTAssertEqual(query?.fragment, "")
    }

    func testTildeStandsForTheHomeFolder() {
        // "~" alone means the home folder itself, so its contents are listed.
        let bare = PathInput.parse("~", home: home)
        XCTAssertEqual(bare?.directory, home)
        XCTAssertEqual(bare?.fragment, "")
        XCTAssertEqual(bare?.expanded, home)

        let inside = PathInput.parse("~/Doc", home: home)
        XCTAssertEqual(inside?.directory, home)
        XCTAssertEqual(inside?.fragment, "Doc")
        XCTAssertEqual(inside?.expanded, home + "/Doc")
    }

    func testAnotherUsersHomeFolderIsNotWorkedOut() {
        XCTAssertNil(PathInput.expand("~someone", home: home))
        XCTAssertNil(PathInput.parse("~someone/notes", home: home))
    }

    func testADotInTheFragmentAsksForHiddenFolders() {
        XCTAssertEqual(PathInput.parse("~/.conf", home: home)?.includesHidden, true)
        XCTAssertEqual(PathInput.parse("~/Documents", home: home)?.includesHidden, false)
    }

    func testSearchTextIsNotAPath() {
        XCTAssertNil(PathInput.parse("lab", home: home))
    }

    func testCompletedAlwaysEndsInOneSlash() {
        XCTAssertEqual(PathInput.completed("/Users/robin"), "/Users/robin/")
        XCTAssertEqual(PathInput.completed("/"), "/")
    }
}

/// The folders the panel lists while a path is typed.
final class PathCompletionTests: XCTestCase {
    let home = "/Users/robin"
    let context = PathContext(home: "/Users/robin", mounts: [Mount(path: "/", name: "Macintosh HD", isLocal: true)])

    /// A folder tree with a file, a hidden folder and a name that differs only in case.
    struct Tree: DirectoryListing {
        var tree: [String: [DirectoryEntry]]
        func entries(of path: String) -> [DirectoryEntry]? { tree[path] }
    }

    func suggestions(_ text: String, _ tree: [String: [DirectoryEntry]]) -> [FolderEntry] {
        guard let query = PathInput.parse(text, home: home) else { return [] }
        return PathCompletion.suggestions(for: query, context: context, listing: Tree(tree: tree))
    }

    func testOnlyFoldersStartingWithWhatIsTyped() {
        let tree = [
            home: [
                DirectoryEntry(name: "Documents", isDirectory: true),
                DirectoryEntry(name: "Downloads", isDirectory: true),
                DirectoryEntry(name: "notes.txt", isDirectory: false),
                DirectoryEntry(name: "Music", isDirectory: true),
            ],
        ]
        let found = suggestions("~/Do", tree)
        XCTAssertEqual(found.map(\.info.name), ["Documents", "Downloads"])
        XCTAssertEqual(found.map(\.path), [home + "/Documents", home + "/Downloads"])
    }

    func testHiddenFoldersNeedADot() {
        let tree = [
            home: [
                DirectoryEntry(name: ".config", isDirectory: true),
                DirectoryEntry(name: "Documents", isDirectory: true),
            ],
        ]
        XCTAssertEqual(suggestions("~/", tree).map(\.info.name), ["Documents"])
        XCTAssertEqual(suggestions("~/.", tree).map(\.info.name), [".config"])
    }

    func testTheOrderIsTheOneFinderShows() {
        let tree = [
            "/Users": [
                DirectoryEntry(name: "robin", isDirectory: true),
                DirectoryEntry(name: "Alex", isDirectory: true),
                DirectoryEntry(name: "zoe", isDirectory: true),
            ],
        ]
        XCTAssertEqual(suggestions("/Users/", tree).map(\.info.name), ["Alex", "robin", "zoe"])
    }

    func testAFolderThatCantBeReadOffersNothing() {
        XCTAssertTrue(suggestions("/nowhere/", [:]).isEmpty)
    }

    func testOffLimitsFoldersAreLeftOut() {
        let tree = [
            home: [DirectoryEntry(name: ".Trash", isDirectory: true)],
        ]
        XCTAssertTrue(suggestions("~/.", tree).isEmpty, "the Trash is not somewhere a dialog can be sent")
    }
}

/// Judging a folder that was just read off the disk, without looking at it again.
final class KnownFolderAvailabilityTests: XCTestCase {
    let context = PathContext(
        home: "/Users/robin",
        mounts: [
            Mount(path: "/", name: "Macintosh HD", isLocal: true),
            Mount(path: "/Volumes/Field Drive", name: "Field Drive", isLocal: true),
            Mount(path: "/Volumes/lab-share", name: "lab-share", isLocal: false),
        ]
    )

    func testALocalFolderIsReady() {
        XCTAssertEqual(FolderList.availability(knownFolder: "/Users/robin/Documents", context: context), .ready)
        XCTAssertEqual(FolderList.availability(knownFolder: "/Volumes/Field Drive/2026 Survey", context: context), .ready)
    }

    func testANetworkFolderIsJudgedWithoutAskingIt() {
        XCTAssertEqual(FolderList.availability(knownFolder: "/Volumes/lab-share/imaging", context: context), .network)
        XCTAssertEqual(FolderList.availability(knownFolder: "/Network/servers/x", context: context), .network)
    }

    func testTheTrashAndPackagesStayOffLimits() {
        XCTAssertEqual(FolderList.availability(knownFolder: "/Users/robin/.Trash/old", context: context), .offLimits)
        XCTAssertEqual(FolderList.availability(knownFolder: "/Applications/Safari.app/Contents", context: context), .offLimits)
    }

    func testSomethingUnderVolumesWithNothingMountedIsDisconnected() {
        XCTAssertEqual(FolderList.availability(knownFolder: "/Volumes/Old Drive/Photos", context: context), .disconnected)
    }
}
