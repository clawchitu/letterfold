import SwiftUI
import FoldCore

/// Plays a chapter opener's small book once, then leaves its last frame as a still picture: the timeline is gone, nothing is redrawn while
/// the opener stays up. Reduce Motion: that still from the start, unless the book has its own reduced version (`playsReduced`, ch. 11 and 12).
struct OpenerFilm<Frame: View>: View {
    let duration: Double
    var playsReduced = false
    @ViewBuilder let frame: (Double) -> Frame
    @State private var start: Date?
    @State private var over = false

    private var clock: OpenerClock { OpenerClock(duration: duration, still: AppSettings.shared.motionReduced && !playsReduced) }

    var body: some View {
        ZStack {
            if let start, !over, !clock.still {
                TimelineView(.animation) { ctx in frame(clock.time(ctx.date.timeIntervalSince(start))) }
            } else {
                frame(over ? duration : clock.time(nil))
            }
        }
        .onAppear { if start == nil { start = Date() } }
        .task(id: start) {
            guard let start else { return }
            while case let left = clock.left(Date().timeIntervalSince(start)), left > 0 {
                do { try await Task.sleep(for: .seconds(left)) } catch { return }   // gone from the screen; it goes on if it comes back
            }
            over = true
        }
        .accessibilityHidden(true)
    }
}
