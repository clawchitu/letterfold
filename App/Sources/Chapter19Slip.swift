import SwiftUI
import FoldCore

// 「封」笺 (fold-proto design-ch19 §4): its icon, its bookmark glyph, and the wax in the small book. The film is SlipDemo's.

/// A drop of wax under the crease, its bridge over it.
struct SealSlipGlyph: View {
    let size: Double
    var hc = false

    var body: some View {
        let red = hc ? Tok.hcInk : Tok.sealMuted
        ZStack {
            Path { p in p.move(to: CGPoint(x: 0, y: size * 0.34)); p.addLine(to: CGPoint(x: size, y: size * 0.34)) }
                .stroke(hc ? Tok.hcInk : Tok.ink700.opacity(0.7), lineWidth: hc ? 1.6 : 1)
            Path { p in p.move(to: CGPoint(x: size * 0.5, y: size * 0.02)); p.addLine(to: CGPoint(x: size * 0.5, y: size * 0.5)) }
                .stroke(red, lineWidth: max(1.6, size * 0.09))
            WaxTile(size: size * 1.36).offset(y: size * 0.2)   // the drop is 0.44 of its square
        }
        .frame(width: size, height: size)
    }
}

/// The same as a line drawing.
nonisolated struct SealSlipOutline: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        var p = Path()
        p.move(to: pt(0, 0.3)); p.addLine(to: pt(1, 0.3))
        p.move(to: pt(0.5, 0)); p.addLine(to: pt(0.5, 0.42))
        p.addEllipse(in: CGRect(x: r.minX + 0.22 * r.width, y: r.minY + 0.42 * r.height, width: 0.56 * r.width, height: 0.56 * r.height))
        p.addRect(CGRect(x: r.minX + 0.4 * r.width, y: r.minY + 0.6 * r.height, width: 0.2 * r.width, height: 0.2 * r.height))
        return p
    }
}

/// What a sealed pair shows in the small book, under the square's glyph: as on the board: the drop in its ring, open and shut; open, the
/// bridge as far as the crease.
struct MiniWax: View {
    /// The bridge leaves this square downwards (the top page) or upwards (the bottom page, and the top one seen from behind).
    let down: Bool
    /// The square lies at the crease: the bridge goes on over the page's margin, to the crease itself.
    let atCrease: Bool
    let shut: Bool
    /// The half the drop is on.
    var drop = false
    @Environment(\.highContrast) private var hc

    var body: some View {
        let t = MiniBook.tile, red = hc ? Tok.hcInk : Tok.sealMuted, end = t / 2 + (atCrease ? MiniBook.pad : 0)
        ZStack {
            if shut { WaxTile(size: t) }   // whole, over the tracing paper
            if shut || drop { Circle().stroke(red, lineWidth: hc ? 2 : 1.4).frame(width: t * 0.68, height: t * 0.68) }
            if !shut {
                Path { p in p.move(to: CGPoint(x: t / 2, y: t / 2 + (drop ? down ? 1 : -1 : 0) * t * 0.34)); p.addLine(to: CGPoint(x: t / 2, y: t / 2 + (down ? end : -end))) }
                    .stroke(red, lineWidth: hc ? 3 : 2.6)
            }
        }
        .frame(width: t, height: t)
    }
}
