import XCTest
@testable import FoldCore

/// plan.md §12.3 as tiered by difficulty-postmortem.md §1.4: teach–mid ≤ 3 posture changes, hard ≤ 4, final ≤ 5,
/// 「暗信」 ≤ 6; full closes ≤ 2 on the main path, ≤ 3 on a final and in 「暗信」 (the budget tools/check.js asserts in fold-proto). Also pins the physical-angle export (review-2 §4.3).
final class ParTests: XCTestCase {
    func testEveryLevelWithinPar() throws {
        let pack = try LevelPack.bundled()
        let solver = Solver(pack.config)
        for lv in pack.levels {
            let s = try XCTUnwrap(solver.solve(lv), lv.id)
            XCTAssertLessThanOrEqual(s.cost, Difficulty.parMax(for: lv), lv.id)
            var closes = 0, prev: Posture? = nil
            for st in s.steps { if st.posture == .closed && prev != .closed { closes += 1 }; prev = st.posture }
            XCTAssertLessThanOrEqual(closes, Difficulty.closesMax(optional: lv.isOptional, tier: lv.tier, wet: Difficulty.isWetChapter(lv)), lv.id)
        }
    }

    func testPhysicalThresholds() throws {
        let pack = try LevelPack.bundled()
        XCTAssertEqual(pack.version, 2)
        XCTAssertEqual(pack.config, FoldConfig.standard)   // closedMax 25 / shadeMax 89 decode to fold 155 / 91
    }
}
