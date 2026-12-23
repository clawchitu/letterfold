import SwiftUI
import FoldCore

// 「寄」笺 (fold-proto design-ch20 §4): its two still beats, its icon and its bookmark glyph.

/// The step she waits out with the third page folded over the right one, and the book shut on it: 「第三页」 and 「合上」, as 三折笺 before it
/// (its measures too). Both are frames of the demo the engine has played (`SlipDemo.send`), so what is drawn here is what the rules do.
struct SendSlipPicture: View {
    private typealias T = TrifoldSlipPicture
    @Environment(\.highContrast) private var hc
    private static let film = try? SlipDemo.demo(.send).film()

    var body: some View {
        if let film = Self.film, let last = film.frames.last {
            let flat = film.frames[film.still]
            HStack(alignment: .bottom, spacing: 16) {
                beat("pre.third") {
                    page(flat, top: true)
                    Rectangle().fill(hc ? Color.black : Tok.edgeLower).frame(width: T.pageSize.width, height: 1).padding(.vertical, -T.between / 2 - 0.5)
                    page(flat, top: false)
                }
                beat("closeAll") { shut(last) }
            }
            .accessibilityHidden(true)
            .allowsHitTesting(false)
        }
    }

    private func beat<C: View>(_ key: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(spacing: 4) {
            VStack(spacing: T.between, content: content)
            Text(L10n.t(key)).font(.custom("Songti SC", size: 12)).foregroundStyle(hc ? Color.black : Tok.ink600).lineLimit(1).fixedSize()
        }
        .fixedSize()
    }

    /// A square on its page: the higher column further up on either, as in the book.
    private func at(_ c: Cell) -> CGPoint {
        let i = Double((c.c >= 4 ? 7 : 3) - c.c)
        return CGPoint(x: T.pad + Double(c.r) * (T.cell + T.gap) + T.cell / 2, y: T.pad + i * (T.cell + T.gap) + T.cell / 2)
    }
    private func cells(_ cols: Range<Int>, _ b: Board) -> [Cell] { cols.flatMap { c in (0..<b.h).map { Cell(c, $0) } } }

    private func page(_ f: SlipFrame, top: Bool) -> some View {
        let paper = PaperState.reply.color
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(hc ? Color.white : top ? paper.mix(with: Color(hex: 0xB98A4E), by: 0.10) : paper)
            Rectangle().strokeBorder(hc ? Color.black : Tok.edgeLower.opacity(0.5), style: StrokeStyle(lineWidth: hc ? 1.5 : 1, dash: hc && top ? [5, 3] : []))
            ForEach(cells(top ? 4..<8 : 0..<4, f.board).filter { f.board[$0] != .empty }, id: \.self) { c in
                square.position(at(c))
                // the right page, seen through a hole of the third
                if top && f.board.colOf(c.c, c.r) < 8 { inner(0.66, hc ? .black : Tok.tileEdge.opacity(0.7)).position(at(c)) }
            }
            if !top { thread(f.trail) }
            if let her = f.her, her.c >= 4, top { figure(her: true).position(standing(her)) }
            if !top { figure(her: false).position(standing(f.char)) }
        }
        .frame(width: T.pageSize.width, height: T.pageSize.height)
        .shadow(color: .black.opacity(hc ? 0 : 0.10), radius: 2, y: 1)
    }

    /// From above: the left page's stacks, the two of you side by side in one.
    private func shut(_ f: SlipFrame) -> some View {
        let met = Cell(f.char.c < 4 ? f.char.c : 7 - f.char.c, f.char.r)
        return ZStack(alignment: .topLeading) {
            Rectangle().fill(hc ? Color.white : Tok.paperBack)
            Rectangle().strokeBorder(hc ? Color.black : Tok.edgeLower.opacity(0.5), lineWidth: hc ? 1.5 : 1)
            ForEach(cells(0..<4, f.board), id: \.self) { c in
                let up = f.board[Cell(7 - c.c, c.r)] != .empty
                if up || f.board[c] != .empty { square.position(at(c)) }
                if up { inner((T.cell - 8) / T.cell, hc ? .black : Tok.edgeUpper).position(at(c)) }
            }
            thread(f.trail)
            figure(her: true).position(standing(met, 0.25))
            figure(her: false).position(standing(met, -0.25))
        }
        .frame(width: T.pageSize.width, height: T.pageSize.height)
        .shadow(color: .black.opacity(hc ? 0 : 0.10), radius: 2, y: 1)
    }

    private func standing(_ c: Cell, _ dx: Double = 0) -> CGPoint { CGPoint(x: at(c).x + T.cell * dx, y: at(c).y - T.cell * 0.12) }

    @ViewBuilder private func thread(_ trail: [Cell]) -> some View {
        let ink = hc ? Color.black : Tok.threadAged
        Path { p in p.addLines(trail.map(at)) }.stroke(ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round, dash: [6, 4]))
        if let start = trail.first { Circle().stroke(ink, lineWidth: 1.5).frame(width: 7, height: 7).position(at(start)) }
    }
    @ViewBuilder private func figure(her: Bool) -> some View {
        Group { if her { Recipient() } else { Puppet(frame: 0, facingLeft: false, rim: false) } }.frame(width: T.cell * 0.62, height: T.cell * 0.84)
    }
    private func inner(_ k: Double, _ ink: Color) -> some View {
        RoundedRectangle(cornerRadius: 2).strokeBorder(ink, style: StrokeStyle(lineWidth: 1, dash: [3, 2])).frame(width: T.cell * k, height: T.cell * k)
    }
    @ViewBuilder private var square: some View {
        Group {
            if hc { RoundedRectangle(cornerRadius: 3).fill(.white).overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.black, lineWidth: 1.5)) }
            else { CardPathTile(size: T.cell) }
        }
        .frame(width: T.cell, height: T.cell)
    }
}

/// The letter folded in three and shut, the two of you in it.
struct SendGlyph: View {
    let size: Double
    var hc = false

    var body: some View {
        let ink = hc ? Tok.hcInk : Tok.ink700
        ZStack {
            SendLetter().fill(hc ? Tok.hcPaper : PaperState.reply.color)
            SendLetter().stroke(ink, lineWidth: hc ? 1.6 : 1)
            SmallFigure(her: false).frame(width: size * 0.5, height: size * 0.65).offset(x: -size * 0.17, y: size * 0.12)
            SmallFigure(her: true).frame(width: size * 0.5, height: size * 0.65).offset(x: size * 0.17, y: size * 0.12)
        }
        .frame(width: size, height: size)
    }
}
/// Its three leaves from the front: the outer one whole, the edges of the other two above it.
private nonisolated struct SendLetter: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        var p = Path()
        p.addLines([pt(0.04, 0.26), pt(0.96, 0.26), pt(0.96, 0.96), pt(0.04, 0.96)]); p.closeSubpath()
        p.addLines([pt(0.1, 0.26), pt(0.1, 0.16), pt(0.9, 0.16), pt(0.9, 0.26)])
        p.addLines([pt(0.16, 0.16), pt(0.16, 0.06), pt(0.84, 0.06), pt(0.84, 0.16)])
        return p
    }
}
/// The same as a line drawing: the letter, two heads in it.
nonisolated struct SendOutline: Shape {
    func path(in r: CGRect) -> Path {
        var p = SendLetter().path(in: r)
        for x in [0.3, 0.7] {
            p.addEllipse(in: CGRect(x: r.minX + (x - 0.08) * r.width, y: r.minY + 0.4 * r.height, width: 0.16 * r.width, height: 0.16 * r.height))
            p.addLines([CGPoint(x: r.minX + x * r.width, y: r.minY + 0.56 * r.height), CGPoint(x: r.minX + x * r.width, y: r.minY + 0.84 * r.height)])
        }
        return p
    }
}
