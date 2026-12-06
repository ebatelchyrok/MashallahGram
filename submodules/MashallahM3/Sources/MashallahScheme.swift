import Foundation

/// Material 3 dynamic scheme for MashallahGram (post-2021 role set:
/// surfaceDim/Bright/Container*, contrast level 0).
///
/// Palette chromas and role->tone mappings are the published M3 facts
/// (verified in `m3hct.py` against upstream vectors + scheme anchors).
/// TonalSpot is the default baseline; Expressive is the M3 Expressive variant.

public enum M3SchemeVariant {
    /// Default M3 baseline: calm, seed-faithful.
    case tonalSpot
    /// M3 Expressive: bolder, hue-shifted palettes (skill: expressive tactics).
    case expressive
}

/// One seed color -> full tonal palettes.
public struct M3Palettes {
    public let primary: M3TonalPalette
    public let secondary: M3TonalPalette
    public let tertiary: M3TonalPalette
    public let neutral: M3TonalPalette
    public let neutralVariant: M3TonalPalette
    /// Error is a fixed red palette in every variant.
    public let error: M3TonalPalette

    public init(seedHue: Double, seedChroma: Double, variant: M3SchemeVariant, vc: M3ViewingConditions) {
        let h = m3SanitizeDegrees(seedHue)
        switch variant {
        case .tonalSpot:
            primary = M3TonalPalette(hue: h, chroma: 36.0, vc: vc)
            secondary = M3TonalPalette(hue: h, chroma: 16.0, vc: vc)
            tertiary = M3TonalPalette(hue: m3SanitizeDegrees(h + 60.0), chroma: 24.0, vc: vc)
            neutral = M3TonalPalette(hue: h, chroma: 6.0, vc: vc)
            neutralVariant = M3TonalPalette(hue: h, chroma: 8.0, vc: vc)
        case .expressive:
            primary = M3TonalPalette(hue: m3SanitizeDegrees(h + 240.0), chroma: 40.0, vc: vc)
            secondary = M3TonalPalette(hue: rotatedExpressiveHue(h, rotations: [45, 95, 45, 20, 45, 90, 45, 45, 45]), chroma: 24.0, vc: vc)
            tertiary = M3TonalPalette(hue: rotatedExpressiveHue(h, rotations: [120, 120, 20, 45, 20, 15, 20, 120, 120]), chroma: 32.0, vc: vc)
            neutral = M3TonalPalette(hue: m3SanitizeDegrees(h + 15.0), chroma: 8.0, vc: vc)
            neutralVariant = M3TonalPalette(hue: m3SanitizeDegrees(h + 15.0), chroma: 12.0, vc: vc)
        }
        error = M3TonalPalette(hue: 25.0, chroma: 84.0, vc: vc)
    }
}

/// M3 expressive hue rotation. Tables mirror material-color-utilities (9 entries
/// over 8 buckets; the trailing duplicate is M3's own defensive entry).
private func rotatedExpressiveHue(_ h: Double, rotations: [Double]) -> Double {
    let hues = [0.0, 21.0, 51.0, 121.0, 151.0, 191.0, 271.0, 321.0, 360.0]
    // m3SanitizeDegrees returns [0, 360), so hh always lands in a bucket below.
    let hh = m3SanitizeDegrees(h)
    for i in 0..<(hues.count - 1) {
        if hh >= hues[i] && hh < hues[i + 1] {
            return m3SanitizeDegrees(hh + rotations[i])
        }
    }
    return hh
}

/// Full 2021 role set, ARGB. `dark` selects the dark tone column.
public struct M3Scheme {
    public let primary: UInt32
    public let onPrimary: UInt32
    public let primaryContainer: UInt32
    public let onPrimaryContainer: UInt32
    public let secondary: UInt32
    public let onSecondary: UInt32
    public let secondaryContainer: UInt32
    public let onSecondaryContainer: UInt32
    public let tertiary: UInt32
    public let onTertiary: UInt32
    public let tertiaryContainer: UInt32
    public let onTertiaryContainer: UInt32
    public let error: UInt32
    public let onError: UInt32
    public let errorContainer: UInt32
    public let onErrorContainer: UInt32
    public let surfaceDim: UInt32
    public let surface: UInt32
    public let surfaceBright: UInt32
    public let surfaceContainerLowest: UInt32
    public let surfaceContainerLow: UInt32
    public let surfaceContainer: UInt32
    public let surfaceContainerHigh: UInt32
    public let surfaceContainerHighest: UInt32
    public let onSurface: UInt32
    public let onSurfaceVariant: UInt32
    public let outline: UInt32
    public let outlineVariant: UInt32
    public let inverseSurface: UInt32
    public let inverseOnSurface: UInt32
    public let inversePrimary: UInt32
    public let surfaceTint: UInt32
    public let primaryFixed: UInt32
    public let onPrimaryFixed: UInt32

    public init(palettes p: M3Palettes, dark: Bool) {
        if dark {
            primary = p.primary.tone(80); onPrimary = p.primary.tone(20)
            primaryContainer = p.primary.tone(30); onPrimaryContainer = p.primary.tone(90)
            secondary = p.secondary.tone(80); onSecondary = p.secondary.tone(20)
            secondaryContainer = p.secondary.tone(30); onSecondaryContainer = p.secondary.tone(90)
            tertiary = p.tertiary.tone(80); onTertiary = p.tertiary.tone(20)
            tertiaryContainer = p.tertiary.tone(30); onTertiaryContainer = p.tertiary.tone(90)
            error = p.error.tone(80); onError = p.error.tone(20)
            errorContainer = p.error.tone(30); onErrorContainer = p.error.tone(90)
            surfaceDim = p.neutral.tone(6); surface = p.neutral.tone(6)
            surfaceBright = p.neutral.tone(24)
            surfaceContainerLowest = p.neutral.tone(4); surfaceContainerLow = p.neutral.tone(10)
            surfaceContainer = p.neutral.tone(12); surfaceContainerHigh = p.neutral.tone(17)
            surfaceContainerHighest = p.neutral.tone(22)
            onSurface = p.neutral.tone(90); onSurfaceVariant = p.neutralVariant.tone(80)
            outline = p.neutralVariant.tone(60); outlineVariant = p.neutralVariant.tone(30)
            inverseSurface = p.neutral.tone(90); inverseOnSurface = p.neutral.tone(20)
            inversePrimary = p.primary.tone(40); surfaceTint = p.primary.tone(80)
            primaryFixed = p.primary.tone(90); onPrimaryFixed = p.primary.tone(10)
        } else {
            primary = p.primary.tone(40); onPrimary = p.primary.tone(100)
            primaryContainer = p.primary.tone(90); onPrimaryContainer = p.primary.tone(30)
            secondary = p.secondary.tone(40); onSecondary = p.secondary.tone(100)
            secondaryContainer = p.secondary.tone(90); onSecondaryContainer = p.secondary.tone(30)
            tertiary = p.tertiary.tone(40); onTertiary = p.tertiary.tone(100)
            tertiaryContainer = p.tertiary.tone(90); onTertiaryContainer = p.tertiary.tone(30)
            error = p.error.tone(40); onError = p.error.tone(100)
            errorContainer = p.error.tone(90); onErrorContainer = p.error.tone(30)
            surfaceDim = p.neutral.tone(87); surface = p.neutral.tone(98)
            surfaceBright = p.neutral.tone(98)
            surfaceContainerLowest = p.neutral.tone(100); surfaceContainerLow = p.neutral.tone(96)
            surfaceContainer = p.neutral.tone(94); surfaceContainerHigh = p.neutral.tone(92)
            surfaceContainerHighest = p.neutral.tone(90)
            onSurface = p.neutral.tone(10); onSurfaceVariant = p.neutralVariant.tone(30)
            outline = p.neutralVariant.tone(50); outlineVariant = p.neutralVariant.tone(80)
            inverseSurface = p.neutral.tone(20); inverseOnSurface = p.neutral.tone(95)
            inversePrimary = p.primary.tone(80); surfaceTint = p.primary.tone(40)
            primaryFixed = p.primary.tone(90); onPrimaryFixed = p.primary.tone(10)
        }
    }
}

/// What the fork overrides when M3 is on. Built from experimental settings
/// at the presentation-data entry point; nil = M3 off (current behavior).
public struct M3Override {
    public var enabled: Bool
    public var seedArgb: UInt32
    public var expressive: Bool

    public init(enabled: Bool, seedArgb: UInt32, expressive: Bool) {
        self.enabled = enabled
        self.seedArgb = seedArgb
        self.expressive = expressive
    }

    /// Default seed: M3 baseline purple. Replace with user seed / photo seed.
    public static let defaultSeed: UInt32 = 0xFF6750A4
}

/// Inputs for the existing accent/bubble recolour machinery
/// (`customizeDefaultDayTheme` / `customizeDefaultDarkPresentationTheme`),
/// derived from the scheme. Contrast-safe by construction: every pair is an
/// M3-specified tone pair (e.g. container 90 + on-container 30).
public struct M3RecolorInputs {
    /// Maps to `accentColor`.
    public let accentArgb: UInt32
    /// Maps to `bubbleColors` (outgoing variants).
    public let bubbleArgb: [UInt32]
    // No wallpaper field: M3 dynamic color never forces wallpaper (callers pass
    // wallpaper: nil explicitly).

    public init(scheme: M3Scheme) {
        accentArgb = scheme.primary
        bubbleArgb = [scheme.primaryContainer, scheme.secondaryContainer, scheme.tertiaryContainer]
    }
}

/// Builds the scheme: seed -> HCT -> palettes -> roles.
public func m3Scheme(seedArgb: UInt32, dark: Bool, expressive: Bool) -> M3Scheme {
    let vc = M3ViewingConditions.srgbDefault()
    let hct = M3Hct.fromInt(seedArgb, vc: vc)
    let palettes = M3Palettes(seedHue: hct.hue, seedChroma: hct.chroma,
                              variant: expressive ? .expressive : .tonalSpot, vc: vc)
    return M3Scheme(palettes: palettes, dark: dark)
}
