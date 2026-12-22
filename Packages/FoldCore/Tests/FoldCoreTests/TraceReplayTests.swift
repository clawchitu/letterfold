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

    /// docs/trace-format.md §4.
    func testTheHash() { XCTAssertEqual(TraceDriver.fnv("S..G"), 174202171) }

    /// Every level the app ships is in the fixtures, as it ships, with its three kinds of trajectory.
    func testEveryShippedLevelIsReplayed() throws {
        let all = try (1...4).flatMap { try file($0).trajectories }
        let byID = Dictionary(grouping: all) { String($0.name.prefix { $0 != "#" }) }
        for lv in try LevelPack.bundled().shipped {
            let own = byID[lv.id, default: []].filter { $0.level.map == lv.map }
            XCTAssertEqual(own.map { $0.name.drop { $0 != "#" }.dropFirst() }.filter { !$0.hasPrefix("neg:") }, ["best", "s15", "rnd0", "rnd1", "rnd2"], lv.id)
            for t in own { XCTAssertEqual([t.level.lamp ?? "R", "\(t.level.isTrifold)", "\(t.level.thaw == true)"], [lv.lamp ?? "R", "\(lv.isTrifold)", "\(lv.thaw == true)"], lv.id) }
        }
    }

    private func file(_ volume: Int) throws -> TraceFile {
        try TraceFile(XCTUnwrap(Bundle.module.url(forResource: "vol\(volume)", withExtension: "jsonl", subdirectory: "Fixtures/traces")))
    }

    private func replay(_ volume: Int) throws {
        let file = try file(volume), clock = ContinuousClock(), t0 = clock.now
        var actions = 0, failed: [String] = []
        for t in file.trajectories {
            var driver = try TraceDriver(level: t.level)
            if driver.state != t.start { failed.append(report(t, 0, nil, .init(outcome: "", events: [], state: t.start, grid: t.level.map), .init(outcome: "", events: [], state: driver.state, grid: driver.grid))); continue }
            for (i, line) in t.lines.enumerated() {
                actions += 1
                let got = try driver.act(line.action)
                // the first difference ends the trajectory: what follows it only repeats it
                if got != line.want { failed.append(report(t, i + 1, line.text, line.want, got)); break }
            }
        }
        print("vol\(volume): \(file.trajectories.count) trajectories, \(actions) actions, \(failed.count) differ, \(clock.now - t0), fold-proto \(file.proto.prefix(7))")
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
