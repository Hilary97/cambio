import SwiftUI

/// A read-only amount across the full width. Tapping it only points the keypad here, so the phone
/// never opens its own keyboard over the screen.
@MainActor
struct AmountRow: View {
    let label: String
    var detail: String?
    var spokenLabel: String?
    let text: String
    let spokenValue: String
    let isActive: Bool
    let isEmpty: Bool
    let isInvalid: Bool
    let minHeight: CGFloat
    let action: () -> Void

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            content
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .background(isActive ? Theme.focusSurface : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.keyRadius))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spokenLabel ?? label)
        .accessibilityValue([spokenValue, detail].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(isActive ? [.isSelected] : [])
    }

    @ViewBuilder
    private var content: some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .trailing, spacing: 2) {
                titles.frame(maxWidth: .infinity, alignment: .leading)
                value
            }
        } else {
            HStack(spacing: 12) {
                titles
                value.frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
    }

    private var titles: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
            if let detail {
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(Theme.mutedText)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .fixedSize(horizontal: !typeSize.isAccessibilitySize, vertical: false)
    }

    /// A refusal is a sentence, not a number: it needs a size a whole line of words fits in.
    private var value: some View {
        HStack(spacing: 3) {
            Text(text)
                .font(isInvalid ? .subheadline.weight(.semibold) : .title.weight(isEmpty ? .medium : .semibold))
                .monospacedDigit()
                .foregroundStyle(isInvalid ? Theme.danger : isEmpty ? Theme.mutedText : Theme.text)
                .multilineTextAlignment(.trailing)
                .lineLimit(isInvalid ? 2 : 1)
                .minimumScaleFactor(isInvalid ? 0.8 : 0.4)
            if isActive {
                Rectangle()
                    .fill(Theme.activeBorder)
                    .frame(width: 2, height: 26)
                    .accessibilityHidden(true)
            }
        }
    }
}
