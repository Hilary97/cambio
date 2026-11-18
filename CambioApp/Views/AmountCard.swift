import CambioCore
import SwiftUI

/// A read-only amount. Tapping it only points the keypad here, so the phone never opens its
/// own keyboard over the screen.
@MainActor
struct AmountCard: View {
    let label: String
    let text: String
    let isActive: Bool
    let isInvalid: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.7)
                    .foregroundStyle(Theme.mutedText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                HStack(alignment: .firstTextBaseline, spacing: 2) {
                    Text("$")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(Theme.mutedText)
                    Text(text.isEmpty ? "0.00" : Money.groupedInput(text))
                        .font(.title2.weight(.heavy))
                        .monospacedDigit()
                        .foregroundStyle(text.isEmpty ? Theme.disabledText : Theme.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(isInvalid ? Theme.dangerSurface : Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius + 2))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.innerRadius + 2)
                    .strokeBorder(borderColor, lineWidth: isActive ? 2 : 1)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(CambioCopy.spokenValue(for: text))
    }

    private var borderColor: Color {
        if isInvalid { return Theme.dangerBorder }
        return isActive ? Theme.activeBorder : Theme.cardBorder
    }
}
