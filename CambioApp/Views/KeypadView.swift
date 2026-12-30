import CambioCore
import SwiftUI

/// The only writer of amounts, laid out like a calculator: four columns, the digits in the
/// usual place, the two erasing keys in the right column, a wide `0` at the bottom and, next to
/// it, the one key that moves the operation forward. A cashier types whole pesos, so the keypad
/// offers no decimal separator; `00` turns `15` into `1500`.
@MainActor
struct KeypadView: View {
    let store: CambioStore
    let keyHeight: CGFloat

    /// Counts charges so each one is answered with a success tap.
    @State private var chargeTick = 0

    private static let rows: [[Key]] = [
        [.digit("7"), .digit("8"), .digit("9"), .erase],
        [.digit("4"), .digit("5"), .digit("6"), .clear],
        [.digit("1"), .digit("2"), .digit("3"), .doubleZero]
    ]

    var body: some View {
        VStack(spacing: 8) {
            ForEach(Array(Self.rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 8) {
                    ForEach(row) { key in
                        button(for: key)
                    }
                }
            }
            // The zero takes the left half of the bottom row, where the thumb rests; the
            // contextual key takes the right half.
            HStack(spacing: 8) {
                button(for: .zero)
                primaryKey
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(CambioCopy.keypad)
        .sensoryFeedback(.success, trigger: chargeTick)
    }

    private var primaryKey: some View {
        let primary = store.primaryKey
        let title = CambioCopy.primaryKeyTitle(primary)
        return KeypadKey(
            title: title,
            font: .headline.weight(.bold),
            emphasis: primary == .newOperation ? .ink : .confirm,
            height: keyHeight
        ) {
            if case .charge = primary { chargeTick += 1 }
            store.pressPrimaryKey()
        }
        .disabled(!primary.isEnabled)
        .accessibilityLabel(title)
    }

    @ViewBuilder
    private func button(for key: Key) -> some View {
        switch key {
        case let .digit(digit):
            KeypadKey(title: digit, height: keyHeight) { store.appendDigit(Character(digit)) }
                .accessibilityLabel(digit)
        case .zero:
            KeypadKey(title: "0", height: keyHeight) { store.appendDigit("0") }
                .accessibilityLabel("0")
        case .doubleZero:
            KeypadKey(title: "00", font: .title2.weight(.medium), emphasis: .alternate, height: keyHeight) {
                store.appendDoubleZero()
            }
            .accessibilityLabel(CambioCopy.doubleZero)
        case .erase:
            RepeatEraseKey(label: CambioCopy.deleteLast, height: keyHeight) { store.deleteLastDigit() }
        case .clear:
            KeypadKey(
                title: nil,
                systemImage: "trash",
                font: .title2.weight(.semibold),
                emphasis: .alternate,
                height: keyHeight
            ) {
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

/// A key answers the thumb: it shrinks a little and gives a light tap, because a missed or
/// doubled key would go unnoticed.
@MainActor
struct KeypadKey: View {
    enum Emphasis {
        case plain
        /// The erasing keys and `00`, set back from the digits.
        case alternate
        /// Emerald: the key that confirms and moves on.
        case confirm
        /// The key that closes the operation.
        case ink
    }

    let title: String?
    var systemImage: String?
    var font: Font = .title.weight(.medium)
    var emphasis: Emphasis = .plain
    let height: CGFloat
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
                .multilineTextAlignment(.center)
                .lineLimit(isAction ? 2 : 1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, isAction ? 6 : 0)
                .frame(maxWidth: .infinity, minHeight: height)
                .background(fill)
                .clipShape(RoundedRectangle(cornerRadius: Metrics.keyRadius))
                .overlay {
                    RoundedRectangle(cornerRadius: Metrics.keyRadius)
                        .strokeBorder(emphasis == .plain ? Theme.keyBorder : Color.clear)
                }
                .opacity(isEnabled || isAction ? 1 : 0.45)
        }
        .buttonStyle(PressableStyle())
        .sensoryFeedback(.impact(weight: .light), trigger: pressTick)
    }

    /// An action key says in words why it is off, so it keeps full opacity to stay readable.
    private var isAction: Bool { emphasis == .confirm || emphasis == .ink }

    private var fill: Color {
        if isAction, !isEnabled { return Theme.soft }
        switch emphasis {
        case .plain: return Theme.key
        case .alternate: return Theme.soft
        case .confirm: return Theme.success
        case .ink: return Theme.ink
        }
    }

    private var foreground: Color {
        if isAction, !isEnabled { return Theme.mutedText }
        switch emphasis {
        case .plain, .alternate: return Theme.text
        case .confirm: return Theme.successButtonText
        case .ink: return Theme.onInk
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
    let height: CGFloat
    let eraseOne: () -> Void

    @State private var isPressed = false
    @State private var pressTick = 0
    @State private var repeater: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(systemName: "delete.left")
            .font(.title2.weight(.semibold))
            .foregroundStyle(Theme.text)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(Theme.soft)
            .clipShape(RoundedRectangle(cornerRadius: Metrics.keyRadius))
            .scaleEffect(isPressed && !reduceMotion ? 0.96 : 1)
            .opacity(isPressed ? 0.75 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: isPressed)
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
