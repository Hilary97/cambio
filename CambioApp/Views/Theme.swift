import SwiftUI

#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// The visual language: slate canvas, white cards, brand red actions, emerald for a settled
/// change. Every colour resolves itself, so dark mode needs no JavaScript-like switch.
public enum Theme {
    public static let canvas = Color.adaptive(light: 0xF8FAFC, dark: 0x020617)
    public static let card = Color.adaptive(light: 0xFFFFFF, dark: 0x0F172A)
    public static let cardBorder = Color.adaptive(light: 0xE2E8F0, dark: 0x1E293B)

    public static let text = Color.adaptive(light: 0x0F172A, dark: 0xF1F5F9)
    public static let secondaryText = Color.adaptive(light: 0x334155, dark: 0xCBD5E1)
    public static let mutedText = Color.adaptive(light: 0x64748B, dark: 0x94A3B8)

    public static let brand = Color.adaptive(light: 0xB91C1C, dark: 0xF87171)
    public static let primaryButton = Color.adaptive(light: 0x0F172A, dark: 0x334155)
    public static let primaryButtonText = Color.adaptive(light: 0xF8FAFC, dark: 0xF1F5F9)

    public static let success = Color.adaptive(light: 0x047857, dark: 0x34D399)
    /// Text over the confirm key: white on emerald in light mode, near-black on the bright
    /// emerald of dark mode, so the label never washes out.
    public static let successButtonText = Color.adaptive(light: 0xFFFFFF, dark: 0x022C22)
    public static let successSurface = Color.adaptive(light: 0xECFDF5, dark: 0x022C22)
    public static let successBorder = Color.adaptive(light: 0x6EE7B7, dark: 0x047857)

    public static let danger = Color.adaptive(light: 0xB91C1C, dark: 0xFCA5A5)
    public static let dangerSurface = Color.adaptive(light: 0xFEF2F2, dark: 0x450A0A)
    public static let dangerBorder = Color.adaptive(light: 0xFCA5A5, dark: 0xB91C1C)

    public static let warning = Color.adaptive(light: 0xB45309, dark: 0xFBBF24)

    public static let activeBorder = Color.adaptive(light: 0x0369A1, dark: 0x38BDF8)
    public static let activeRing = Color.adaptive(light: 0xBAE6FD, dark: 0x0C4A6E)

    public static let key = Color.adaptive(light: 0xFFFFFF, dark: 0x1E293B)
    public static let keyBorder = Color.adaptive(light: 0xCBD5E1, dark: 0x334155)
    public static let disabledSurface = Color.adaptive(light: 0xE2E8F0, dark: 0x1E293B)
    public static let disabledText = Color.adaptive(light: 0x94A3B8, dark: 0x64748B)
}

/// Sizes that carry meaning: nothing interactive goes below the 44 point touch target.
public enum Metrics {
    public static let cardRadius: CGFloat = 16
    public static let innerRadius: CGFloat = 12
    public static let chipRadius: CGFloat = 10
    public static let touchTarget: CGFloat = 44
    public static let keyHeight: CGFloat = 64
    public static let keypadMaxWidth: CGFloat = 420
    public static let heroSize: CGFloat = 46
}

/// A tap has to be seen: nothing in this app animates, so the only proof a key was pressed is
/// the key itself. Used by every key, chip and action button.
public struct PressableStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.09), value: configuration.isPressed)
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
