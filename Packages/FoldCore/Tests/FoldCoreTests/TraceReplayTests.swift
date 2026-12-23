import XCTest
import FoldCore

/// The web prototype's engine and FoldGame are the same machine: every trajectory of Fixtures/traces (fold-proto `node
/// tools/trace.js`, at the commit in tools/proto.lock) replayed here, with every field and every event compared after every action.
/// The files are written by tools/check-generated.sh; never edit them.
final class TraceReplayTests: XCTestCase {
    func testVol1() throws { try replay(1) }
    func testVol2() throws { try replay(2) }
    func testVol3() throws { try replay(3) }
    func testVol4() throws { try replay(4) }
    func testVol5() throws { try replay(5) }

    /// The last chapter FoldGame plays. The fixtures hold the whole book; what is after this chapter is not replayed yet.
    static let lastChapter = 20

    /// Every chapter up to `lastChapter` really is replayed: skipping one takes a change of that number.
    func testEveryPlayedChapterHasTraces() throws {
        let played = Dictionary(grouping: try (1...5).flatMap { try file($0).trajectories }.filter(isPlayed)) { chapter($0) ?? 0 }
        XCTAssertEqual(played.keys.sorted(), Array(1...Self.lastChapter))
        for (n, own) in played {
            let levels = Self.chapters.filter { $0.value == n }.map(\.key)
            XCTAssertEqual(Set(own.map(levelID)), Set(levels), "chapter \(n)")
        }
        let shipped = try XCTUnwrap(LevelPack.bundled().levels.last?.chapter)
        XCTAssertGreaterThanOrEqual(Self.lastChapter, shipped, "levels.json has a chapter whose traces are skipped")
    }

    /// docs/trace-format.md §4.
    func testTheHash() { XCTAssertEqual(TraceDriver.fnv("S..G"), 174202171) }

    /// Every level the app ships is in the fixtures, as it ships, with its three kinds of trajectory (the special cases have names of their own: `neg:`, `undo:`, `case:`, `walk`).
    func testEveryShippedLevelIsReplayed() throws {
        let byID = Dictionary(grouping: try (1...5).flatMap { try file($0).trajectories }, by: levelID)
        for lv in try LevelPack.bundled().levels {
            let own = byID[lv.id, default: []].filter { $0.level.map == lv.map }
            // step by step: Swift 6.3 gives up on it in one expression
            let names: [String] = own.map { t in String(t.name.drop { $0 != "#" }.dropFirst()) }
            let kinds = names.filter { $0 == "best" || $0 == "s15" || $0.hasPrefix("rnd") }
            let random: [String] = (0..<(lv.isReply ? 8 : 3)).map { "rnd\($0)" }
            XCTAssertEqual(kinds, ["best", "s15"] + random, lv.id)
            let shipped: [String] = [lv.lamp ?? "R", "\(lv.isTrifold)", "\(lv.thaw == true)", "\(lv.isReply)"]
            for t in own {
                let kept: [String] = [t.level.lamp ?? "R", "\(t.level.isTrifold)", "\(t.level.thaw == true)", "\(t.level.isReply)"]
                XCTAssertEqual(kept, shipped, lv.id)
            }
        }
    }

    /// traces/chapters.json: which chapter each level of the prototype is in.
    private static let chapters: [String: Int] = {
        let url = Bundle.module.url(forResource: "chapters", withExtension: "json", subdirectory: "Fixtures/traces")!
        return try! JSONDecoder().decode([String: Int].self, from: Data(contentsOf: url))
    }()
    private func levelID(_ t: TraceFile.Trajectory) -> String { String(t.name.prefix { $0 != "#" }) }
    private func chapter(_ t: TraceFile.Trajectory) -> Int? { Self.chapters[levelID(t)] }
    private func isPlayed(_ t: TraceFile.Trajectory) -> Bool { chapter(t).map { $0 <= Self.lastChapter } ?? true }

    private func file(_ volume: Int) throws -> TraceFile {
        try TraceFile(XCTUnwrap(Bundle.module.url(forResource: "vol\(volume)", withExtension: "jsonl", subdirectory: "Fixtures/traces")))
    }

    private func replay(_ volume: Int) throws {
        let file = try file(volume), clock = ContinuousClock(), t0 = clock.now
        var actions = 0, failed: [String] = []
        let played = file.trajectories.filter(isPlayed)
        for t in played {
            var driver = try TraceDriver(level: t.level)
            if driver.state != t.start { failed.append(report(t, 0, nil, .init(outcome: "", events: [], state: t.start, grid: t.level.map), .init(outcome: "", events: [], state: driver.state, grid: driver.grid))); continue }
            for (i, line) in t.lines.enumerated() {
                actions += 1
                let got = try driver.act(line.action)
                // the first difference ends the trajectory: what follows it only repeats it
                if got != line.want { failed.append(report(t, i + 1, line.text, line.want, got)); break }
            }
        }
        print("vol\(volume): \(played.count) of \(file.trajectories.count) trajectories, \(actions) actions, \(failed.count) differ, \(clock.now - t0), fold-proto \(file.proto.prefix(7))")
        for f in failed.prefix(20) { XCTFail(f) }
        if failed.count > 20 { XCTFail("vol\(volume): … and \(failed.count - 20) more trajectories differ") }
    }

    /// Level, trajectory, action number; each field that differs, expected and got; both boards side by side.
    private func report(_ t: TraceFile.Trajectory, _ i: Int, _ line: String?, _ want: TraceDriver.Result, _ got: TraceDriver.Result) -> String {
        var out = ["\(t.name), action \(i)" + (line.map { ": " + $0 } ?? " (the opening)")]
        func say(_ name: String, _ w: String, _ g: String) { if w != g { out.append("  \(name): expected \(w), got \(g)") } }
        say("outcome", want.outcome, got.outcome)
        say("events", "\(want.events)", "\(got.events)")
        for (name, (w, g)) in zip(TraceDriver.State.names, zip(want.state.fields, got.state.fields)) { say(name, w, g) }
        let width = max(8, want.grid.map(\.count).max() ?? 0) + 3
        out.append("  " + "expected".padding(toLength: width, withPad: " ", startingAt: 0) + "got")
        for r in 0..<max(want.grid.count, got.grid.count) {
            let w = r < want.grid.count ? want.grid[r] : "", g = r < got.grid.count ? got.grid[r] : ""
            out.append("  " + w.padding(toLength: width, withPad: " ", startingAt: 0) + g + (w == g ? "" : "   <"))
        }
        return out.joined(separator: "\n")
    }
}
