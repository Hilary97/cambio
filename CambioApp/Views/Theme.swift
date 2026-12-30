import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The visual language: the Solarized Osaka palette (craftzdog/solarized-osaka.nvim), cream by day
/// and deep teal by night. Green is change to hand over, red is money missing, blue is the field
/// being typed and orange is arithmetic. Every colour resolves itself, so dark mode needs no
/// JavaScript-like switch, and every text pair keeps at least 4.5:1.
public enum Theme {
    public static let canvas = Color.adaptive(light: 0xFDF6E2, dark: 0x00141A)
    public static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x002D38)
    /// Chips, secondary keys and anything off or waiting.
    public static let soft = Color.adaptive(light: 0xEDE7D4, dark: 0x073541)

    public static let text = Color.adaptive(light: 0x073541, dark: 0xEDE7D4)
    public static let secondaryText = Color.adaptive(light: 0x154F51, dark: 0xADB8B8)
    public static let mutedText = Color.adaptive(light: 0x1A6365, dark: 0x9FABAD)

    /// The strongest neutral: the selected person, `Exacto`, the closing key and the toast.
    public static let ink = Color.adaptive(light: 0x073541, dark: 0xEDE7D4)
    public static let onInk = Color.adaptive(light: 0xFDF6E2, dark: 0x00141A)

    public static let success = Color.adaptive(light: 0x586600, dark: 0x859900)
    /// Text over the confirm key: cream on the dark green of light mode, near-black on the bright
    /// green of dark mode, so the label never washes out.
    public static let successButtonText = Color.adaptive(light: 0xFDF6E2, dark: 0x00141A)
    /// A note or a coin, drawn over the success block.
    public static let piece = Color.adaptive(light: 0xFDF6E2, dark: 0x00141A)
    public static let pieceText = Color.adaptive(light: 0x424D00, dark: 0xEDE7D4)

    public static let danger = Color.adaptive(light: 0x871917, dark: 0xFF9B99)
    public static let dangerSurface = Color.adaptive(light: 0xFFD2D1, dark: 0x380605)

    public static let activeBorder = Color.adaptive(light: 0x1B6498, dark: 0x47ADF5)
    public static let focusSurface = Color.adaptive(light: 0xD7EEFF, dark: 0x062439)

    /// The operator keys: they compose the total instead of typing it.
    public static let operation = Color.adaptive(light: 0xA23C11, dark: 0xFC723B)

    public static let key = Color.adaptive(light: 0xFFFFFF, dark: 0x002D38)
    public static let keyBorder = Color.adaptive(light: 0xADB8B8, dark: 0x073541)
}

/// Sizes that carry meaning: nothing interactive goes below the 44 point touch target.
public enum Metrics {
    public static let innerRadius: CGFloat = 12
    public static let keyRadius: CGFloat = 14
    public static let blockRadius: CGFloat = 20
    public static let touchTarget: CGFloat = 44
    public static let stripHeight: CGFloat = 48
    public static let screenPadding: CGFloat = 14
    public static let screenMaxWidth: CGFloat = 430
}

/// A tap has to be seen: the only proof a key was pressed is the key itself. Used by every key,
/// chip and action button.
public struct PressableStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        PressedLabel(configuration: configuration)
    }

    private struct PressedLabel: View {
        let configuration: Configuration
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
                .opacity(configuration.isPressed ? 0.75 : 1)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: configuration.isPressed)
        }
    }
}

extension Color {
    /// One colour, two appearances.
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        #if canImport(UIKit)
        return Color(
            UIColor { traits in
                UIColor(rgb: traits.userInterfaceStyle == .dark ? dark : light)
            }
        )
        #elseif canImport(AppKit)
        return Color(
            NSColor(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                return NSColor(rgb: isDark ? dark : light)
            }
        )
        #else
        return Color(rgbComponents: light)
        #endif
    }
}

#if canImport(UIKit)
private extension UIColor {
    convenience init(rgb: UInt32) {
        self.init(
            red: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
#elseif canImport(AppKit)
private extension NSColor {
    convenience init(rgb: UInt32) {
        self.init(
            srgbRed: CGFloat((rgb >> 16) & 0xFF) / 255,
            green: CGFloat((rgb >> 8) & 0xFF) / 255,
            blue: CGFloat(rgb & 0xFF) / 255,
            alpha: 1
        )
    }
}
#endif

extension Color {
    /// Fallback for platforms without a dynamic colour provider.
    init(rgbComponents rgb: UInt32) {
        self.init(
            .sRGB,
            red: Double((rgb >> 16) & 0xFF) / 255,
            green: Double((rgb >> 8) & 0xFF) / 255,
            blue: Double(rgb & 0xFF) / 255,
            opacity: 1
        )
    }
}
