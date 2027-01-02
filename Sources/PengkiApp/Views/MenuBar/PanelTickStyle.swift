import SwiftUI

/// A tick in the color of what it ticks, as Calendar's sidebar has them, so
/// it is the legend too. The system's checkbox takes only the accent color.
/// A click anywhere on the row changes it, and VoiceOver reads the system's
/// own toggle. It can't be used only while a clean runs, and looks the same
/// then: a quick clean would dim it and bring it back in a flash.
struct PanelTickStyle: ToggleStyle {
    static let side: CGFloat = 14
    /// Between the tick and its label.
    static let spacing: CGFloat = 8

    let color: Color

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: Self.spacing) {
                self.box(isOn: configuration.isOn)
                configuration.label
            }
        }
        .buttonStyle(PanelMenuItemStyle(dimsWhenDisabled: false))
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }

    private func box(isOn: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        return shape
            .strokeBorder(self.color, lineWidth: 1.5)
            .overlay {
                if isOn {
                    shape.fill(self.color)
                    Image(systemName: "checkmark")
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: Self.side, height: Self.side)
    }
}
