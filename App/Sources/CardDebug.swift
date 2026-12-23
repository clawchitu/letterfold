#if DEBUG
import SwiftUI
import FoldCore

/// Screenshots (debug only). -stage <w>x<h>: the app laid out in a window of that size, shrunk to fit this one (a small
/// iPhone, the Duo's inner display). -cardShot <file.png>: the picture that is sent, written there. -resetCard YES (or
/// -resetProgress YES): the card's own save is wiped first. -cardSend YES: the ending's button alone, on night blue.
struct CardDebug: ViewModifier {
    private let stage: CGSize? = UserDefaults.standard.string(forKey: "stage").flatMap { s in
        let p = s.split(separator: "x").compactMap { Double($0) }
        return p.count == 2 ? CGSize(width: p[0], height: p[1]) : nil
    }
    init() {
        Self.prepare
        if let stage, DuoScreen.hingeX(in: stage) != nil { DuoScreen.forced = stage }   // its crease on the hinge line
        if stage != nil { DuoScreen.space = .named("stage") }
    }
    /// Once per launch, before anything reads the card's save (so `-fold.xmas.solved "(xmas.1)"` still counts after a reset).
    private static let prepare: Void = {
        let d = UserDefaults.standard
        guard d.bool(forKey: "resetProgress") || d.bool(forKey: "resetCard") else { return }
        for k in [CardProgress.solvedKey, CardProgress.finishedKey, CardProgress.ribbonKey, CardProgress.offeredKey] { d.removeObject(forKey: k) }
    }()
    func body(content: Content) -> some View {
        Group {
            if let stage {
                GeometryReader { g in
                    content.frame(width: stage.width, height: stage.height).clipped().coordinateSpace(.named("stage"))
                        .scaleEffect(min(1, g.size.width / stage.width, g.size.height / stage.height))
                        .position(x: g.size.width / 2, y: g.size.height / 2)
                }
                .background(Color.gray.ignoresSafeArea())
            } else if UserDefaults.standard.bool(forKey: "cardSend") {
                CardShareButton(ribbon: []).padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(CardInk.desk.ignoresSafeArea())
            } else { content }
        }
        .task {
            guard let path = UserDefaults.standard.string(forKey: "cardShot") else { return }
            try? await Task.sleep(for: .seconds(1.5))
            let way = [(2, 6), (3, 6), (4, 6), (5, 6), (5, 5), (4, 5), (3, 5), (3, 4), (4, 4), (4, 3)].map { Cell($0.0, $0.1) }
            try? CardShareImage.render(ribbon: CardProgress.shared.ribbon.isEmpty ? way : CardProgress.shared.ribbon)?.pngData()?.write(to: URL(fileURLWithPath: path))
        }
    }
}
#endif
