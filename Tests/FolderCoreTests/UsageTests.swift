import XCTest
@testable import FolderCore

/// z-style usage: how often and how recently a folder was used. Pure, no disk, no clock reading.
final class UsageTests: XCTestCase {
    let home = Mac.home
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func testRecordsVisitsAndKeepsNewestFirst() {
        var usage = FolderUsage()
        usage.record(home + "/Documents", at: now)
        usage.record(home + "/Downloads", at: now.addingTimeInterval(10))
        usage.record(home + "/Documents", at: now.addingTimeInterval(20))
        XCTAssertEqual(usage.visits(home + "/Documents"), 2)
        XCTAssertEqual(usage.lastUsed(home + "/Documents"), now.addingTimeInterval(20))
        XCTAssertEqual(usage.paths.prefix(2), [home + "/Documents", home + "/Downloads"])
    }

    func testNormalizesAndIgnoresBadPaths() {
        var usage = FolderUsage()
        usage.record(home + "/Documents/", at: now)
        usage.record("relative", at: now)
        XCTAssertEqual(usage.visits(home + "/Documents"), 1)
        XCTAssertEqual(usage.paths, [home + "/Documents"])
    }

    func testFrecentDecaysWithAge() {
        var usage = FolderUsage()
        usage.record("/a", at: now)
        usage.record("/b", at: now.addingTimeInterval(-60 * 60 * 24 * 30))
        XCTAssertGreaterThan(usage.score("/a", at: now), usage.score("/b", at: now))
        // A folder visited once today outranks an old one visited several times.
        XCTAssertGreaterThan(usage.score("/a", at: now), usage.score("/b", at: now))
    }

    func testMoreVisitsScoreHigherAtSameTime() {
        var usage = FolderUsage()
        usage.record("/a", at: now)
        usage.record("/b", at: now)
        usage.record("/b", at: now)
        XCTAssertGreaterThan(usage.score("/b", at: now), usage.score("/a", at: now))
    }

    func testImportSeedLines() {
        var usage = FolderUsage()
        let seed = """
        \(home)/Working/Keyboard/Macim
        \(home)/Working/Competition/ClipMind
        \(home)/Working/Keyboard/Macim
        relative/path

        """
        let count = usage.importSeed(seed, at: now)
        XCTAssertEqual(count, 3, "three usable lines, one duplicate merged, one relative dropped")
        XCTAssertEqual(usage.visits(home + "/Working/Keyboard/Macim"), 2)
        XCTAssertEqual(usage.visits(home + "/Working/Competition/ClipMind"), 1)
    }

    func testImportIsIdempotentByTrackingCompletion() {
        var usage = FolderUsage()
        XCTAssertFalse(usage.seedImported)
        usage.markSeedImported()
        XCTAssertTrue(usage.seedImported)
    }

    func testCapKeepsMostUsed() {
        var usage = FolderUsage()
        for i in 0..<FolderUsage.limit + 20 { usage.record("/dir/\(i)", at: now) }
        XCTAssertEqual(usage.count, FolderUsage.limit)
    }

    func testDamagedSavedDataIsIgnored() {
        let json = #"{"entries":"not-an-array","seedImported":"nope"}"#.data(using: .utf8)!
        let usage = try? JSONDecoder().decode(FolderUsage.self, from: json)
        XCTAssertNotNil(usage)
        XCTAssertEqual(usage?.count ?? -1, 0)
        XCTAssertFalse(usage?.seedImported ?? true)
    }

    func testUsedFoldersJoinTheSearchPoolAndBoostRanking() {
        var usage = FolderUsage()
        usage.record(home + "/Keyboard/Macim", at: now)
        usage.record(home + "/Keyboard/Macim", at: now)
        usage.record(home + "/Documents", at: now)
        let checker = FakeChecker(folders: [home + "/Keyboard/Macim", home + "/Documents"])
        let pool = FolderList.searchCandidates(
            favorites: [], recents: [], context: Mac.context, checker: checker, usage: usage, now: now
        )
        XCTAssertEqual(Set(pool.map(\.path)), [home + "/Keyboard/Macim", home + "/Documents"])
        let hits = FolderSearch.rank(query: "m", in: pool)
        XCTAssertEqual(hits.first?.path, home + "/Keyboard/Macim", "more-used folder ranks first")
    }

    func testRoundTrips() throws {
        var usage = FolderUsage()
        usage.record(home + "/Documents", at: now)
        usage.markSeedImported()
        let data = try JSONEncoder().encode(usage)
        let back = try JSONDecoder().decode(FolderUsage.self, from: data)
        XCTAssertEqual(back.visits(home + "/Documents"), 1)
        XCTAssertEqual(back.lastUsed(home + "/Documents"), now)
        XCTAssertTrue(back.seedImported)
    }
}
