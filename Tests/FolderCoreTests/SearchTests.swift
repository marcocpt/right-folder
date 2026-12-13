import XCTest
@testable import FolderCore

/// Made-up folders and the z-style search over them. Nothing here reads a real disk.
final class SearchTests: XCTestCase {
    let home = Mac.home

    func candidate(
        _ path: String, name: String? = nil, location: String = "~", source: FolderEntry.Source = .recent,
        favorite: Bool = false, recency: Int? = nil, availability: Availability = .ready
    ) -> SearchCandidate {
        let info = FolderInfo(name: name ?? (path as NSString).lastPathComponent, location: location, place: .folder)
        let entry = FolderEntry(
            path: path, source: favorite ? .favorite : source, info: info,
            availability: availability, isOpenInFinder: false
        )
        return SearchCandidate(entry: entry, recency: recency, favoriteRank: favorite ? 0 : nil)
    }

    // MARK: AC-1 subsequence

    func testSubsequenceMatchesButNonSubsequenceDoesNot() {
        XCTAssertNotNil(FolderSearch.matchScore(query: "lab", in: "Lab Notes"))
        XCTAssertNotNil(FolderSearch.matchScore(query: "LT", in: "Lab Notes"))   // letters in order, not contiguous
        XCTAssertNotNil(FolderSearch.matchScore(query: "ln", in: "Lab Notes"))
        XCTAssertNil(FolderSearch.matchScore(query: "xz", in: "Lab Notes"))
        XCTAssertNil(FolderSearch.matchScore(query: "labx", in: "Lab Notes"))
    }

    func testCaseAndDiacriticInsensitive() {
        XCTAssertNotNil(FolderSearch.matchScore(query: "cafe", in: "Café"))
        XCTAssertNotNil(FolderSearch.matchScore(query: "LAB", in: "lab notes"))
    }

    func testEmptyQueryMatchesNothing() {
        XCTAssertNil(FolderSearch.matchScore(query: "", in: "Lab Notes"))
        XCTAssertTrue(FolderSearch.rank(query: "", in: [candidate(home + "/Lab Notes")]).isEmpty)
    }

    // MARK: AC-2 ranking quality

    func testNameHitBeatsLocationOnlyHit() {
        let byName = candidate(home + "/a/Lab Notes", name: "Lab Notes", location: "Elsewhere")
        let byLocation = candidate(home + "/b/Other", name: "Other", location: "Lab Notes Archive")
        let hits = FolderSearch.rank(query: "lab", in: [byLocation, byName])
        XCTAssertEqual(hits.first?.path, byName.entry.path)
    }

    func testConsecutiveAndWordStartBeatScattered() {
        let consecutive = candidate(home + "/a", name: "Lab Notes")
        let scattered = candidate(home + "/b", name: "Lots of Big Alibis")
        let hits = FolderSearch.rank(query: "lab", in: [scattered, consecutive])
        XCTAssertEqual(hits.first?.path, consecutive.entry.path)
    }

    func testFrecencyBreaksTies() {
        let plain = candidate(home + "/plain", name: "Notes", recency: 8)
        let recent = candidate(home + "/recent", name: "Notes", recency: 0)
        let favorite = candidate(home + "/favorite", name: "Notes", favorite: true, recency: 5)
        let hits = FolderSearch.rank(query: "notes", in: [plain, recent, favorite])
        XCTAssertEqual(Set(hits.prefix(2).map(\.path)), [recent.entry.path, favorite.entry.path])
        XCTAssertEqual(hits.last?.path, plain.entry.path)
    }

    // MARK: AC-3 full candidate pool

    func testCoversAllFavoritesAndRecentsBeyondDisplayCaps() {
        let manyFavorites = (0..<12).map { home + "/Fav/F\($0)" }
        let manyRecents = (0..<12).map { home + "/Rec/R\($0)" }
        let checker = FakeChecker(folders: Set(manyFavorites + manyRecents))
        let pool = FolderList.searchCandidates(favorites: manyFavorites, recents: manyRecents, context: Mac.context, checker: checker)
        XCTAssertEqual(pool.count, 24)
        XCTAssertTrue(pool.allSatisfy { $0.entry.availability == .ready })
    }

    func testCandidateDedupKeepsFavoriteAndRecencyRank() {
        let shared = home + "/Shared"
        let pool = FolderList.searchCandidates(
            favorites: [home + "/Other", shared], recents: [shared, home + "/Last"],
            context: Mac.context, checker: FakeChecker(folders: [shared, home + "/Other", home + "/Last"])
        )
        XCTAssertEqual(pool.count, 3)
        let one = pool.first { $0.entry.path == shared }!
        XCTAssertEqual(one.entry.source, .favorite)
        XCTAssertEqual(one.recency, 0)
        XCTAssertEqual(one.favoriteRank, 1)
    }

    func testUnavailableFavoritesAreKeptButMarked() {
        let gone = home + "/Gone"
        let pool = FolderList.searchCandidates(favorites: [gone], recents: [], context: Mac.context, checker: FakeChecker(folders: []))
        XCTAssertEqual(pool.count, 1)
        XCTAssertEqual(pool[0].entry.availability, .missing)
        XCTAssertFalse(pool[0].entry.availability.canJump)
    }

    // MARK: AC-4 limit and deterministic order

    func testLimitAndDeterministicTies() {
        let same = (0..<10).map { candidate(home + "/same/F\($0)", name: "Same") }
        let first = FolderSearch.rank(query: "same", in: same)
        let second = FolderSearch.rank(query: "same", in: same.reversed())
        XCTAssertEqual(first.count, FolderSearch.defaultLimit)
        XCTAssertEqual(first.map(\.path), second.map(\.path))
    }

    func testNonMatchingAreDropped() {
        let hits = FolderSearch.rank(query: "zzz", in: [candidate(home + "/Lab Notes")])
        XCTAssertTrue(hits.isEmpty)
    }
}
