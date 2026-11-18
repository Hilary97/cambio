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
    /// A line the keypad is composing — an expression in progress or the reason it was refused —
    /// is not an amount: it drops the peso symbol and it is read out as it stands.
    var isExpression: Bool = false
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
                    if !isExpression {
                        Text("$")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Theme.mutedText)
                    }
                    Text(displayText)
                        .font(font)
                        .monospacedDigit()
                        .foregroundStyle(textColor)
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
        .accessibilityValue(CambioCopy.spokenValue(for: text, isExpression: isExpression))
    }

    /// An expression is drawn exactly as the keypad composed it; an amount is grouped as it is
    /// typed and falls back to `0.00` when there is nothing yet.
    private var displayText: String {
        if isExpression { return text }
        return text.isEmpty ? "0.00" : Money.groupedInput(text)
    }

    /// A refusal is a sentence, not a number: it needs a size a whole line of words fits in.
    private var font: Font {
        isExpression && isInvalid ? .subheadline.weight(.semibold) : .title2.weight(.heavy)
    }

    private var textColor: Color {
        if isInvalid { return Theme.danger }
        return text.isEmpty ? Theme.disabledText : Theme.text
    }

    private var borderColor: Color {
        if isInvalid { return Theme.dangerBorder }
        return isActive ? Theme.activeBorder : Theme.cardBorder
    }
}
