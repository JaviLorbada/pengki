#if DEBUG
import SwiftUI

/// What a debug launch puts behind the menu bar panel, whose glass takes on
/// what is there: white, black, or bright colors side by side.
struct BackdropView: View {
    let name: String

    var body: some View {
        switch self.name {
        case "black":
            Color.black
        case "colors":
            self.squares
        default:
            Color.white
        }
    }

    private var squares: some View {
        let colors: [Color] = [.red, .black, .yellow, .blue, .white, .green, .gray, .orange]
        return VStack(spacing: 0) {
            ForEach(0..<8) { row in
                HStack(spacing: 0) {
                    ForEach(0..<4) { column in
                        colors[(row * 3 + column * 5) % colors.count]
                    }
                }
            }
        }
    }
}
#endif
