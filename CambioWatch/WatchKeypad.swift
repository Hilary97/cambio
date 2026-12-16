import CambioCore
import SwiftUI

/// One watch key. The three kinds are the three things a key can do, so the keypad's actions are
/// exhaustive by construction rather than a `switch` over loose labels.
enum WatchKey: Hashable {
    case digit(Character)
    case doubleZero
    case erase
}

/// The watch keypad: four rows of three, `1…9`, `00`, `0` and erase. It is the single writer of
/// every amount on the watch, exactly as on the iPhone, so the app never depends on the system
/// keyboard (and never covers the screen with one).
///
/// The rows are flexible: on a 41 mm watch the whole screen is ~197 points tall, and the keypad is
/// what has to give, so each row takes an equal share of whatever is left after the readouts. That
/// way nothing is ever clipped and no screen size needs its own layout.
@MainActor
struct WatchKeypad: View {
    let store: CambioStore

    private static let rows: [[WatchKey]] = [
        [.digit("1"), .digit("2"), .digit("3")],
        [.digit("4"), .digit("5"), .digit("6")],
        [.digit("7"), .digit("8"), .digit("9")],
        [.doubleZero, .digit("0"), .erase]
    ]

    var body: some View {
        Grid(horizontalSpacing: 4, verticalSpacing: 4) {
            ForEach(Array(Self.rows.enumerated()), id: \.offset) { _, row in
                GridRow {
                    ForEach(row, id: \.self) { key in
                        button(for: key)
                    }
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func button(for key: WatchKey) -> some View {
        Button {
            press(key)
        } label: {
            Text(title(for: key))
                .font(.system(size: key == .erase ? 15 : 17, weight: .medium, design: .rounded))
                .monospacedDigit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(WatchKeyStyle())
        .accessibilityLabel(accessibilityLabel(for: key))
    }

    private func press(_ key: WatchKey) {
        switch key {
        case let .digit(digit): store.appendDigit(digit)
        case .doubleZero: store.appendDoubleZero()
        case .erase: store.deleteLastDigit()
        }
    }

    private func title(for key: WatchKey) -> String {
        switch key {
        case let .digit(digit): String(digit)
        case .doubleZero: "00"
        case .erase: "⌫"
        }
    }

    /// The erase key draws a glyph, so it needs a spoken name: a watch is used without looking.
    private func accessibilityLabel(for key: WatchKey) -> String {
        switch key {
        case let .digit(digit): String(digit)
        case .doubleZero: "Doble cero"
        case .erase: CambioCopy.deleteLast
        }
    }
}

/// A key that visibly goes down. Nothing on the watch animates for decoration, but a press has to
/// leave a trace, or the cashier cannot tell a missed tap from a slow tap.
private struct WatchKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(WatchStyle.text)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(configuration.isPressed ? WatchStyle.keyPressed : WatchStyle.key)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(WatchStyle.border, lineWidth: 1)
            )
    }
}
