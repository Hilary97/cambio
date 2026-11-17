import CambioCore
import SwiftUI

/// The only writer of amounts: digits, one decimal separator, backspace and clear all.
/// Rows are fixed at a comfortable height so the number being typed stays visible.
@MainActor
struct KeypadView: View {
    let store: CambioStore

    private static let digitRows: [[String]] = [
        ["7", "8", "9"],
        ["4", "5", "6"],
        ["1", "2", "3"]
    ]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Self.digitRows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { digit in
                        KeypadKey(title: digit) { store.appendDigit(Character(digit)) }
                            .accessibilityLabel(digit)
                    }
                }
            }
            HStack(spacing: 8) {
                KeypadKey(title: ".") { store.appendDecimalSeparator() }
                    .accessibilityLabel(CambioCopy.decimalSeparator)
                KeypadKey(title: "0") { store.appendDigit("0") }
                    .accessibilityLabel("0")
                KeypadKey(title: nil, systemImage: "delete.left") { store.deleteLastDigit() }
                    .accessibilityLabel(CambioCopy.deleteLast)
            }
            KeypadKey(title: CambioCopy.clearAll, font: .headline.weight(.semibold)) {
                store.clearCurrentField()
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Teclado numérico")
    }
}

@MainActor
struct KeypadKey: View {
    let title: String?
    var systemImage: String?
    var font: Font = .title2.weight(.semibold)
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .font(font)
                .foregroundStyle(Theme.text)
                .frame(maxWidth: .infinity, minHeight: Metrics.keyHeight)
                .background(Theme.key)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.innerRadius)
                        .strokeBorder(Theme.keyBorder)
                }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var label: some View {
        if let systemImage {
            Image(systemName: systemImage)
        } else {
            Text(title ?? "")
        }
    }
}
