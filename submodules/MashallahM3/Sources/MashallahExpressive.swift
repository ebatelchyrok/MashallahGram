import Foundation

/// M3 Expressive tokens for MashallahGram, from the installed skill refs
/// (`md.sys.*` token names). Values are platform-agnostic; dp == pt here.
/// These feed component work AFTER the theme engine lands and is verified.

// MARK: - Shape (md.sys.shape.corner.*)

/// 10-step corner radius scale, pt. Full = pill/circle (diameter/2).
public enum M3Shape {
    public static let none: Double = 0
    public static let extraSmall: Double = 4
    public static let small: Double = 8
    public static let medium: Double = 12
    public static let large: Double = 16
    public static let largeIncreased: Double = 20
    public static let extraLarge: Double = 28
    public static let extraLargeIncreased: Double = 32
    public static let extraExtraLarge: Double = 48
    /// Component mapping used by the fork:
    /// FAB 16 (large), dialogs 28 (extraLarge), sheets top 28,
    /// search pill = Full, switches = Full, segmented = Full.
    public static func full(diameter: Double) -> Double { diameter / 2.0 }
    /// Expressive inner corners: outer radius - padding = inner radius.
    public static func inner(outer: Double, padding: Double) -> Double {
        max(0.0, outer - padding)
    }
}

// MARK: - State layers (md.sys.state.*.state-layer-opacity)

/// State-layer opacity over the component's own color. Replaces the current
/// alpha-press (0.4<->1.0) with M3 ripple: tint + this opacity.
public enum M3StateLayer {
    public static let hover: Double = 0.08
    public static let focus: Double = 0.10
    public static let pressed: Double = 0.10
    public static let dragged: Double = 0.16
    public static let disabledContent: Double = 0.38
}

// MARK: - Motion (md.sys.motion.*)

/// Duration scale, seconds.
public enum M3MotionDuration {
    public static let short1 = 0.05, short2 = 0.10, short3 = 0.15, short4 = 0.20
    public static let medium1 = 0.25, medium2 = 0.30, medium3 = 0.35, medium4 = 0.40
    public static let long1 = 0.45, long2 = 0.50, long3 = 0.55, long4 = 0.60
    public static let extraLong1 = 0.70, extraLong2 = 0.80, extraLong3 = 0.90, extraLong4 = 1.00
}

/// Expressive springs as (damping ratio, stiffness), per the M3 motion spec.
/// Platform spring APIs (`CASpringAnimation.damping`) take ABSOLUTE damping,
/// so convert with `absoluteDamping(mass:)` — never pass `damping` through.
public struct M3Spring {
    public let damping: Double
    public let stiffness: Double
    public static let `default` = M3Spring(damping: 1.0, stiffness: 1600.0)
    public static let defaultSpatial = M3Spring(damping: 0.9, stiffness: 700.0)
    public static let fast = M3Spring(damping: 1.0, stiffness: 3800.0)
    public static let fastSpatial = M3Spring(damping: 0.9, stiffness: 1400.0)
    public static let slow = M3Spring(damping: 1.0, stiffness: 800.0)
    public static let slowSpatial = M3Spring(damping: 0.9, stiffness: 300.0)
    /// Absolute damping for a unit-mass caller: c = ratio * 2 * sqrt(m * k).
    public func absoluteDamping(mass: Double = 1.0) -> Double {
        damping * 2.0 * (mass * stiffness).squareRoot()
    }
}

/// Standard easing (cubic-bezier control points) for UIViewPropertyAnimator.
public enum M3Easing {
    /// Emphasized (M3 motion spec): cubic-bezier(0.05, 0.7, 0.1, 1).
    public static let emphasized: (Double, Double, Double, Double) = (0.05, 0.7, 0.1, 1.0)
    /// Emphasized accelerate, for exits (M3 motion spec).
    public static let emphasizedAccelerate: (Double, Double, Double, Double) = (0.3, 0.0, 0.8, 0.15)
    public static let standard: (Double, Double, Double, Double) = (0.2, 0.0, 0.0, 1.0)
    public static let legacy: (Double, Double, Double, Double) = (0.4, 0.0, 0.2, 1.0)
}

// MARK: - FAB (M3 Expressive: no small FAB, medium recommended)

/// Chat-list hero action (Expressive: max 1-2 hero moments per flow;
/// compose is ours). Sizes pt; container = container tone role.
public enum M3Fab {
    /// Regular FAB, 56x56, shape large (16). Compact windows.
    public static let size: Double = 56
    /// Medium FAB, most recommended, compact+medium windows.
    public static let mediumSize: Double = 48
    /// Large FAB, tablets/expanded.
    public static let largeSize: Double = 96
    public static let containerShape: Double = M3Shape.large
    /// Icon must keep 3:1 contrast vs container; filled glyph, no badge overlap.
    public static let iconContrast: Double = 3.0
}

// MARK: - Type scale roles (single scale; families stay central)

/// Central type scale, pt. Expressive adds weight/size variation for
/// hierarchy; labels stay on every interactive element.
public enum M3Type {
    public static let displayLarge: Double = 57
    public static let displayMedium: Double = 45
    public static let displaySmall: Double = 36
    public static let headlineLarge: Double = 32
    public static let headlineMedium: Double = 28
    public static let headlineSmall: Double = 24
    public static let titleLarge: Double = 22
    public static let titleMedium: Double = 16
    public static let titleSmall: Double = 14
    public static let labelLarge: Double = 14
    public static let labelMedium: Double = 12
    public static let labelSmall: Double = 11
    public static let bodyLarge: Double = 16
    public static let bodyMedium: Double = 14
    public static let bodySmall: Double = 12
}
