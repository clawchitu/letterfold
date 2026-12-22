import SwiftUI
import FoldCore

// Stand-ins until origin/xmas-1.1.1 (Router's card case, Night, HalfTreeView) is merged: then this file goes.

enum Night {
    static let paper = Color(hex: 0x17335F)
    static let ink = Color(hex: 0xEEF3FC)
    static let ink700 = Color(hex: 0xC9D6EC)
    static let ink600 = Color(hex: 0xAFC0DE)
    static let snow = Color(hex: 0xF6FAFF)
    static let lamp = Color(hex: 0xFFD08A)
    static let edge = Color(hex: 0x8FA8D3)
    static let panel = Color(hex: 0x234372)
    static let hcPaper = Color(hex: 0x050D1C)
}

struct HalfTreeView: View {
    let ribbon: [Cell]
    let progress: Double
    var body: some View { Text(verbatim: "HalfTreeView").foregroundStyle(Night.ink).frame(maxWidth: .infinity, maxHeight: .infinity).border(Night.edge) }
}

struct CardStubScreen: View {
    let router: Router
    var body: some View {
        VStack(spacing: 40) {
            Button(L10n.t("nav.book")) { router.closeCard() }.accessibilityIdentifier("nav.book")
            CardShareButton(ribbon: [])
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity).background(Night.paper.ignoresSafeArea())
    }
}
