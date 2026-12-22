import SwiftUI
import FoldCore

/// The Christmas card 《半棵树》 (docs/xmas-1.1.1.md): its cover, the four levels, the ending.
struct CardView: View {
    let router: Router
    var body: some View {
        ZStack {
            Night.table.ignoresSafeArea()
            HalfTreeView(ribbon: []).frame(width: 300, height: 380)
            Button(L10n.t("xmas.back")) { router.closeCard() }.accessibilityIdentifier("card.back")
        }
    }
}
