import SwiftUI

// 卷五《回信》 (fold-proto design-vol5.md §3). The paper itself is step E1 of docs/plan-1.2.md: for now a plain letter paper, a shade
// warmer than the vellum, that lets a fifth of the light through.
extension PaperState {
    /// 回信笺.
    static let reply = PaperState(color: Color(hex: 0xF4EFE4), translucency: 0.2, inkSaturation: 0.86, backlit: true, thread: Day.threadAged,
                                  backlight: 0.5, skin: .letter)
}
