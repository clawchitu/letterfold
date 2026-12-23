import SwiftUI

// 「渡」笺 (fold-proto design-ch18 §4): its icon and its bookmark glyph. The film is SlipDemo's; her dot is ch. 17's (Chapter17Book.swift).

/// Her on the shadow that carries her: ch. 3's 乘影 with her in your place.
struct FerryGlyph: View {
    let size: Double
    var hc = false

    var body: some View {
        ZStack {
            ShadeMark(size: size * 0.8).offset(y: size * 0.12)
            SmallFigure(her: true).frame(width: size * 0.72, height: size * 0.94).offset(x: size * 0.08, y: -size * 0.12)
        }
        .frame(width: size, height: size)
    }
}

/// The same as a line drawing: a hatched square, her with her lamp on it.
nonisolated struct FerryOutline: Shape {
    func path(in r: CGRect) -> Path {
        func pt(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        var p = Path()
        p.addRect(CGRect(x: r.minX + 0.06 * r.width, y: r.minY + 0.56 * r.height, width: 0.88 * r.width, height: 0.4 * r.height))
        p.move(to: pt(0.06, 0.8)); p.addLine(to: pt(0.3, 0.56)); p.move(to: pt(0.7, 0.96)); p.addLine(to: pt(0.94, 0.72))
        p.addEllipse(in: CGRect(x: r.minX + 0.47 * r.width, y: r.minY, width: 0.17 * r.width, height: 0.17 * r.height))
        p.move(to: pt(0.5, 0.25)); p.addLine(to: pt(0.42, 0.82)); p.addLine(to: pt(0.7, 0.82)); p.addLine(to: pt(0.61, 0.25)); p.closeSubpath()
        p.move(to: pt(0.46, 0.36)); p.addLine(to: pt(0.27, 0.26)); p.addLine(to: pt(0.27, 0.33))
        p.addRect(CGRect(x: r.minX + 0.2 * r.width, y: r.minY + 0.33 * r.height, width: 0.14 * r.width, height: 0.18 * r.height))
        return p
    }
}
