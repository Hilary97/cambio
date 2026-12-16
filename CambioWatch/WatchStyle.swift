import CambioCore
import SwiftUI

/// The watch draws on black, at arm's length, with no cards and no chips. It therefore keeps its
/// own small palette instead of the iPhone's card-based `Theme`: same brand voice, tuned for an
/// OLED screen that is always dark. Values are fixed rather than adaptive, because a watch has no
/// light appearance to adapt to.
///
/// Source of truth for the brand hues is `CambioApp/Views/Theme.swift`; these are its dark-mode
/// values, which are the ones an always-black canvas needs.
enum WatchStyle {
    static let canvas = Color(hex: 0x000000)
    static let surface = Color(hex: 0x1C1C1E)
    static let border = Color(hex: 0x3A3A3C)

    static let text = Color(hex: 0xF1F5F9)
    static let secondary = Color(hex: 0x94A3B8)

    /// The active field is the one the keypad writes to, so it is the one thing that must be
    /// unmistakable at a glance.
    static let active = Color(hex: 0x38BDF8)
    static let activeSurface = Color(hex: 0x0C4A6E)

    static let brand = Color(hex: 0xF87171)
    static let success = Color(hex: 0x34D399)

    static let key = Color(hex: 0x1C1C1E)
    static let keyPressed = Color(hex: 0x2C2C2E)

    /// One Digital Crown detent moves the amount by $10. The crown is for round amounts a cashier
    /// actually says out loud; the centavos only ever arrive from the iPhone.
    static let crownStepCents = 1_000

    /// The largest amount the domain accepts. It is `Money`'s ceiling and not a fourth opinion
    /// about it: the crown stops exactly where the keypad and `parseAmount` stop.
    static let maxCents = Money.maxCents
}

extension Color {
    /// A fixed sRGB colour from a 24-bit literal. The watch target has no dynamic colour provider
    /// in play, so one value per token is enough.
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}
