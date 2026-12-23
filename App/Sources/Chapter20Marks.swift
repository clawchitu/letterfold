import SwiftUI
import FoldCore

// Ch. 20 「寄」 (fold-proto design-ch20.md; docs/plan-1.2.md §4.4): the third page (Chapter12Marks.swift) with her on it. Its three views place
// the two of you by the columns in view; this file is what a reply level adds to them.

extension Rules {
    /// The third page lying open beyond the right one: a column of its own only with the book's crease in hand (face 0).
    func isThird(_ c: Cell, _ b: Board) -> Bool { b.trifold && b.face == 0 && c.c >= 2 * n }
}

extension GameModel {
    // MARK: the leaning leaf, one page or two

    /// Where she answers, the leaf is read through while it leans: the lifted page, and the third page if it still hangs off it.
    private var thirdHangs: Bool { level.isReply && board.trifold && board.face == 0 }
    var liftedColumns: Range<Int> { config.columnsPerPage..<config.columnsPerPage * (thirdHangs ? 3 : 2) }
    /// How many pages long it is, for what is masked to it.
    var liftedLeaves: Double { thirdHangs ? 2 : 1 }
    /// The perspective of the side-on turn (landscape, the Duo). Two pages long, the leaf would come so near the eye that whoever is on its end left the
    /// screen: half of it then, and the end stays in the window at every lean.
    var sideDepth: Double { thirdHangs ? 0.16 : 0.32 }
    /// Someone stands on the third page: what stops her there decides how many stacks apart you end up, so all of its squares show.
    var thirdPageStood: Bool { rules.isThird(figureCell, board) || her.map { rules.isThird($0, board) } == true }

    /// The square in view that a seal is stuck to while the third page parts the two: sealed wax in this row, itself in view, whose other half this is.
    func partedFromSeal(_ c: Cell) -> Bool {
        guard level.isReply, board.trifold, c.r >= 0, c.r < board.h else { return false }
        let n = config.columnsPerPage, mine = mapCol(c.c, c.r)
        return (board.face == 2 ? -n..<2 * n : board.face == 0 ? 0..<3 * n : 0..<2 * n).contains { x in
            let w = Cell(x, c.r), t = shownTile(w)
            return t.isSeal && sealView(w) == .apart && rules.waxMate(board, mapCol(x, c.r), t) == mine
        }
    }

    /// Where a figure is drawn on the shut book. Off the book, on the third page swung out past the left one, she is not in any stack.
    func shutCenter(_ c: Cell, _ geo: BookGeometry) -> CGPoint {
        rules.isThird(c, board) ? geo.center(Cell(rules.mirror(c.c), c.r)) : geo.stackCenter(c)
    }

    /// Past the angles that `looksAtLiftedPage` covers, the third page comes down beyond the near edge of the book, and whoever is on it leaves the
    /// screen with it. Once the page rests there the book moves up by as much as the leaf's end hangs over, in page heights.
    func restLift(_ a: Double) -> Double {
        guard level.isReply, thirdPageStood, orientation == .horizontalCrease, a > 124, a < config.foldMin else { return 0 }
        let t = a * .pi / 180, p = Self.handPitch * .pi / 180, end = 2 * (-cos(t) * cos(p) - sin(t) * sin(p)) / (1 - 2 * sin(t) / 8)
        return max(0, end - 0.95)
    }

    // MARK: words

    /// The page a figure is on: two banks, or on a trifold one of the letter's three pages.
    func pageWord(_ c: Cell) -> String {
        guard isTrifold else { return L10n.t(rules.isRight(c.c) ? "page.folding" : "page.fixed") }
        let m = mapCol(c.c, c.r), n = config.columnsPerPage
        return L10n.t(m < n ? "leftPage" : m < 2 * n ? "rightPage" : "thirdPage")
    }
}
