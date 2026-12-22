import SwiftUI
import FoldCore

/// The whole tree across the crease with the player's route wound round it (docs/xmas-1.1.1.md): the ending and the
/// shared picture. `progress` 0…1 draws the ribbon on.
struct HalfTreeView: View {
    var ribbon: [Cell]
    var progress: Double = 1
    var body: some View { Night.paper }
}
