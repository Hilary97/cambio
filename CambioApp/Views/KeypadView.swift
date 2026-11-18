import CambioCore
import SwiftUI

/// The only writer of amounts, laid out like a calculator: four columns, the digits in the
/// usual place, the two erasing keys in the right column and a wide `0` at the bottom. A cashier
/// types whole pesos, so the keypad offers no decimal separator; `00` turns `15` into `1500`.
/// Above the grid sits the arithmetic row that composes the total out of several prices.
@MainActor
struct KeypadView: View {
    let store: CambioStore

    private static let rows: [[Key]] = [
        [.digit("7"), .digit("8"), .digit("9"), .erase],
        [.digit("4"), .digit("5"), .digit("6"), .clear],
        [.digit("1"), .digit("2"), .digit("3"), .doubleZero]
    ]

    /// Left to right, so the thinnest operation sits under the right thumb's reach: divide, times,
    /// minus, plus. Reading order is the one a calculator has always had.
    private static let operations: [Calculator.Operation] = [.divide, .multiply, .subtract, .add]

    var body: some View {
        VStack(spacing: 8) {
            operatorRow
            ForEach(Array(Self.rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 8) {
                    ForEach(row) { key in
                        button(for: key)
                    }
                }
            }
            // The zero takes the left half of the bottom row, where the thumb rests; the green
            // key takes the right half and moves the operation forward.
            HStack(spacing: 8) {
                button(for: .zero)
                advanceKey
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Teclado numérico")
    }

    /// The arithmetic keys. They keep their place on every screen instead of coming and going, so
    /// the digits never shift under the thumb; off the total they are simply off. `=` fades until
    /// there is a right side to apply, the same way the green key fades for a short person.
    private var operatorRow: some View {
        HStack(spacing: 8) {
            ForEach(Self.operations, id: \.rawValue) { operation in
                KeypadKey(
                    title: operation.rawValue,
                    font: .title3.weight(.semibold),
                    emphasis: .operation,
                    height: Metrics.touchTarget + 4
                ) {
                    store.applyCalculatorOperation(operation)
                }
                .accessibilityLabel(CambioCopy.operatorLabel(operation))
            }
            KeypadKey(
                title: "=",
                font: .title3.weight(.bold),
                emphasis: .operation,
                height: Metrics.touchTarget + 4
            ) {
                store.resolveCalculator()
            }
            .disabled(!store.canResolveCalculation)
            .accessibilityLabel(CambioCopy.equalsKey)
        }
        .disabled(!store.isCalculatorAvailable)
    }

    /// The green key: on a split bill it charges the account in front of the cashier and moves to
    /// the next one; on a single bill it hands the keypad to the cash, which is what comes next.
    private var advanceKey: some View {
        KeypadKey(title: advanceTitle, font: .headline.weight(.bold), emphasis: .confirm) {
            if store.isSplit {
                store.chargeCurrentPerson()
            } else {
                store.select(.received)
            }
        }
        .disabled(isAdvanceDisabled)
        .accessibilityLabel(advanceTitle)
    }

    private var advanceTitle: String {
        store.isSplit ? CambioCopy.charge : CambioCopy.receivedKey
    }

    /// A person who has not covered their share cannot be charged, so the key says so by fading.
    private var isAdvanceDisabled: Bool {
        guard store.isSplit else { return false }
        return store.personStatus(store.personUnderEdit).change == nil
    }

    @ViewBuilder
    private func button(for key: Key) -> some View {
        switch key {
        case let .digit(digit):
            KeypadKey(title: digit) { store.appendDigit(Character(digit)) }
                .accessibilityLabel(digit)
        case .zero:
            KeypadKey(title: "0") { store.appendDigit("0") }
                .accessibilityLabel("0")
        case .doubleZero:
            KeypadKey(title: "00") { store.appendDoubleZero() }
                .accessibilityLabel("Doble cero")
        case .erase:
            RepeatEraseKey(label: CambioCopy.deleteLast) { store.deleteLastDigit() }
        case .clear:
            KeypadKey(title: nil, systemImage: "trash", font: .title2.weight(.semibold)) {
                store.clearCurrentField()
            }
            .accessibilityLabel(CambioCopy.clearAll)
        }
    }

    /// One key of the four column grid, named so the layout above reads like the pad it draws.
    enum Key: Hashable, Identifiable {
        case digit(String)
        case zero
        case doubleZero
        case erase
        case clear

        var id: String {
            switch self {
            case let .digit(digit): return "digit-\(digit)"
            case .zero: return "zero"
            case .doubleZero: return "double-zero"
            case .erase: return "erase"
            case .clear: return "clear"
            }
        }
    }
}

/// A key answers the thumb: it shrinks a little and gives a light tap, because nothing else in
/// this app moves and a missed or doubled key would go unnoticed.
@MainActor
struct KeypadKey: View {
    enum Emphasis {
        case plain
        /// Emerald: the key that confirms and moves on.
        case confirm
        /// Sky: an arithmetic key, in the colour of the field it writes into.
        case operation
    }

    let title: String?
    var systemImage: String?
    var font: Font = .title.weight(.semibold)
    var emphasis: Emphasis = .plain
    var height: CGFloat = Metrics.keyHeight
    let action: () -> Void

    @State private var pressTick = 0
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            pressTick += 1
            action()
        } label: {
            label
                .font(font)
                .foregroundStyle(foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(background)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.innerRadius)
                        .strokeBorder(border)
                }
                .opacity(isEnabled ? 1 : 0.45)
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .light), trigger: pressTick)
    }

    private var background: Color {
        switch emphasis {
        case .plain: return Theme.key
        case .confirm: return Theme.success
        case .operation: return Theme.activeRing
        }
    }

    private var foreground: Color {
        switch emphasis {
        case .plain: return Theme.text
        case .confirm: return Theme.successButtonText
        case .operation: return Theme.activeBorder
        }
    }

    private var border: Color {
        switch emphasis {
        case .plain: return Theme.keyBorder
        case .confirm: return Theme.success
        case .operation: return Theme.activeBorder
        }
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

/// The backspace deletes one digit per tap and keeps deleting while it is held: a twelve digit
/// amount should not cost twelve taps. The first step happens on touch-down, so a quick tap is
/// still exactly one digit, and the haptic answers once instead of buzzing on every repeat.
@MainActor
private struct RepeatEraseKey: View {
    let label: String
    let eraseOne: () -> Void

    @State private var isPressed = false
    @State private var pressTick = 0
    @State private var repeater: Task<Void, Never>?

    var body: some View {
        Image(systemName: "delete.left")
            .font(.title2.weight(.semibold))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: Metrics.keyHeight)
            .background(Theme.key)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.innerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.innerRadius)
                    .strokeBorder(Theme.keyBorder)
            }
            .scaleEffect(isPressed ? 0.96 : 1)
            .opacity(isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.09), value: isPressed)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        guard !isPressed else { return }
                        isPressed = true
                        pressTick += 1
                        eraseOne()
                        startRepeating()
                    }
                    .onEnded { _ in
                        isPressed = false
                        repeater?.cancel()
                        repeater = nil
                    }
            )
            .sensoryFeedback(.impact(weight: .light), trigger: pressTick)
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { eraseOne() }
            .onDisappear {
                repeater?.cancel()
                repeater = nil
            }
    }

    /// Holds still for a moment before repeating, so a deliberate short press still means one
    /// digit; then it erases about eleven digits a second.
    private func startRepeating() {
        repeater?.cancel()
        repeater = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            while !Task.isCancelled {
                eraseOne()
                try? await Task.sleep(for: .milliseconds(90))
            }
        }
    }
}
