import Foundation
import UIKit
import Display
import TelegramUIPreferences
import PresentationStrings
import MashallahM3

public extension PresentationFontSize {
    init(systemFontSize: CGFloat) {
        var closestIndex = 0
        let allSizes = PresentationFontSize.allCases
        for i in 0 ..< allSizes.count {
            if abs(allSizes[i].baseDisplaySize - systemFontSize) < abs(allSizes[closestIndex].baseDisplaySize - systemFontSize) {
                closestIndex = i
            }
        }
        self = allSizes[closestIndex]
    }
}

public extension PresentationFontSize {
    var baseDisplaySize: CGFloat {
        switch self {
        case .extraSmall:
            return 14.0
        case .small:
            return 15.0
        case .medium:
            return 16.0
        case .regular:
            return 17.0
        case .large:
            return 19.0
        case .extraLarge:
            return 23.0
        case .extraLargeX2:
            return 26.0
        }
    }
}

public extension ToolbarTheme {
    convenience init(rootControllerTheme: PresentationTheme) {
        let theme = rootControllerTheme.rootController.tabBar
        self.init(barBackgroundColor: theme.backgroundColor, barSeparatorColor: theme.separatorColor, barTextColor: theme.textColor, barSelectedTextColor: theme.selectedTextColor)
    }
}

public extension NavigationBarTheme {
    convenience init(rootControllerTheme: PresentationTheme, hideBadge: Bool = false, edgeEffectColor: UIColor? = nil, glassStyle: NavigationBar.GlassStyle = .default) {
        let theme = rootControllerTheme.rootController.navigationBar
        let buttonColor = rootControllerTheme.chat.inputPanel.panelControlColor
        let badgeTextColor: UIColor = rootControllerTheme.overallDarkAppearance ? .black : rootControllerTheme.list.itemCheckColors.foregroundColor
        self.init(overallDarkAppearance: rootControllerTheme.overallDarkAppearance, buttonColor: buttonColor, disabledButtonColor: buttonColor.withMultipliedAlpha(0.5), primaryTextColor: theme.primaryTextColor, badgeBackgroundColor: hideBadge ? .clear : buttonColor, badgeTextColor: hideBadge ? .clear : badgeTextColor, edgeEffectColor: edgeEffectColor ?? rootControllerTheme.list.plainBackgroundColor, accentButtonColor: rootControllerTheme.list.itemCheckColors.fillColor, accentDisabledButtonColor: rootControllerTheme.chat.inputPanel.panelControlDisabledColor, accentForegroundColor: rootControllerTheme.list.itemCheckColors.foregroundColor, glassStyle: glassStyle, pressOverlayColor: rootControllerTheme.m3Active ? rootControllerTheme.list.itemPrimaryTextColor.withAlphaComponent(CGFloat(MashallahM3.M3StateLayer.pressed)) : nil)
    }
}

/// M3 overlay motion from the motion tokens (emphasized enter spring, emphasized
/// accelerate exit). Stock themes keep `.stockSheet`/`.stockDialog` (exact).
private func m3OverlayMotion() -> M3MotionStyle {
    let accelerate = MashallahM3.M3Easing.emphasizedAccelerate
    return M3MotionStyle(
        presentDuration: 0.5,
        // Expressive enter: the `default` spring's stiffness with spatial
        // damping 0.9 (slight overshoot); a ratio of 1.0 would settle
        // monotonically with no expressive effect.
        presentCurve: .customSpring(mass: 1.0, stiffness: CGFloat(MashallahM3.M3Spring.default.stiffness), damping: CGFloat(0.9 * MashallahM3.M3Spring.default.absoluteDamping()), initialVelocity: 0.0),
        dismissDuration: 0.3,
        dismissCurve: .custom(Float(accelerate.0), Float(accelerate.1), Float(accelerate.2), Float(accelerate.3))
    )
}

/// M3 Expressive motion for in-component transitions (tab selection pulse,
/// slider knob, gallery chrome): medium3 duration on the emphasized curve.
/// Stock call sites keep their own transitions untouched.
public func m3ComponentTransition() -> ContainedViewLayoutTransition {
    let emphasized = MashallahM3.M3Easing.emphasized
    return .animated(duration: MashallahM3.M3MotionDuration.medium3, curve: .custom(Float(emphasized.0), Float(emphasized.1), Float(emphasized.2), Float(emphasized.3)))
}

/// M3 Expressive type roles bound to the components SAM-54 reworks.
/// Fixed-size UI (empty states, labels) adopts the role size when M3 is on;
/// user-scaled surfaces keep their scale steps (see `baseDisplaySize`).
public enum M3TypeRole {
    case displaySmall
    case headlineSmall
    case titleLarge
    case titleMedium
    case titleSmall
    case labelLarge
    case labelMedium
    case labelSmall
    case bodyLarge
    case bodyMedium
    case bodySmall
}

public func m3TypePointSize(_ role: M3TypeRole) -> CGFloat {
    switch role {
    case .displaySmall:
        return CGFloat(MashallahM3.M3Type.displaySmall)
    case .headlineSmall:
        return CGFloat(MashallahM3.M3Type.headlineSmall)
    case .titleLarge:
        return CGFloat(MashallahM3.M3Type.titleLarge)
    case .titleMedium:
        return CGFloat(MashallahM3.M3Type.titleMedium)
    case .titleSmall:
        return CGFloat(MashallahM3.M3Type.titleSmall)
    case .labelLarge:
        return CGFloat(MashallahM3.M3Type.labelLarge)
    case .labelMedium:
        return CGFloat(MashallahM3.M3Type.labelMedium)
    case .labelSmall:
        return CGFloat(MashallahM3.M3Type.labelSmall)
    case .bodyLarge:
        return CGFloat(MashallahM3.M3Type.bodyLarge)
    case .bodyMedium:
        return CGFloat(MashallahM3.M3Type.bodyMedium)
    case .bodySmall:
        return CGFloat(MashallahM3.M3Type.bodySmall)
    }
}

/// M3 FAB/hero container for a theme: the primary-container tone. Outgoing
/// fills carry it at index 0 — except on neutral themes, whose fills are the
/// user's gray bubbles; there the accent-derived check fill stands in.
public func m3FabContainerColor(theme: PresentationTheme) -> UIColor {
    switch theme.referenceTheme {
    case .neutral, .neutralNight:
        return theme.list.itemCheckColors.fillColor
    default:
        return theme.chat.message.outgoing.bubble.withWallpaper.fill.first ?? theme.list.itemCheckColors.fillColor
    }
}

public extension NavigationBarStrings {
    convenience init(presentationStrings: PresentationStrings) {
        self.init(back: presentationStrings.Common_Back, close: presentationStrings.Common_Close, more: presentationStrings.Common_More, done: presentationStrings.Common_Done)
    }
}

public extension NavigationBarPresentationData {
    convenience init(presentationData: PresentationData, glassStyle: NavigationBar.GlassStyle = .default) {
        self.init(theme: NavigationBarTheme(rootControllerTheme: presentationData.theme, glassStyle: glassStyle), strings: NavigationBarStrings(presentationStrings: presentationData.strings))
    }

    /// `hideBackground`: no backdrop (a clear edge effect).
    convenience init(presentationData: PresentationData, hideBackground: Bool, hideBadge: Bool, glassStyle: NavigationBar.GlassStyle = .default, edgeEffectColor: UIColor? = nil) {
        self.init(theme: NavigationBarTheme(rootControllerTheme: presentationData.theme, hideBadge: hideBadge, edgeEffectColor: hideBackground ? .clear : edgeEffectColor, glassStyle: glassStyle), strings: NavigationBarStrings(presentationStrings: presentationData.strings))
    }

    convenience init(presentationTheme: PresentationTheme, presentationStrings: PresentationStrings, glassStyle: NavigationBar.GlassStyle = .default) {
        self.init(theme: NavigationBarTheme(rootControllerTheme: presentationTheme, glassStyle: glassStyle), strings: NavigationBarStrings(presentationStrings: presentationStrings))
    }
}

public extension ActionSheetControllerTheme {
    convenience init(presentationData: PresentationData) {
        let presentationTheme = presentationData.theme
        
        let actionSheet = presentationTheme.actionSheet
        self.init(dimColor: actionSheet.dimColor, backgroundType: actionSheet.backgroundType == .light ? .light : .dark, itemBackgroundColor: actionSheet.itemBackgroundColor, itemHighlightedBackgroundColor: actionSheet.itemHighlightedBackgroundColor, standardActionTextColor: actionSheet.standardActionTextColor, destructiveActionTextColor: actionSheet.destructiveActionTextColor, disabledActionTextColor: actionSheet.disabledActionTextColor, primaryTextColor: actionSheet.primaryTextColor, secondaryTextColor: actionSheet.secondaryTextColor, controlAccentColor: actionSheet.controlAccentColor, controlColor: presentationTheme.list.disclosureArrowColor, switchFrameColor: presentationTheme.list.itemSwitchColors.frameColor, switchContentColor: presentationTheme.list.itemSwitchColors.contentColor, switchHandleColor: presentationTheme.list.itemSwitchColors.handleColor, baseFontSize: presentationData.listsFontSize.baseDisplaySize, groupCornerRadius: presentationTheme.m3Active ? CGFloat(MashallahM3.M3Shape.extraLarge) : 16.0, motion: presentationTheme.m3Active ? m3OverlayMotion() : .stockSheet)
    }
    
    convenience init(presentationTheme: PresentationTheme, fontSize: PresentationFontSize) {
        let actionSheet = presentationTheme.actionSheet
        self.init(dimColor: actionSheet.dimColor, backgroundType: actionSheet.backgroundType == .light ? .light : .dark, itemBackgroundColor: actionSheet.itemBackgroundColor, itemHighlightedBackgroundColor: actionSheet.itemHighlightedBackgroundColor, standardActionTextColor: actionSheet.standardActionTextColor, destructiveActionTextColor: actionSheet.destructiveActionTextColor, disabledActionTextColor: actionSheet.disabledActionTextColor, primaryTextColor: actionSheet.primaryTextColor, secondaryTextColor: actionSheet.secondaryTextColor, controlAccentColor: actionSheet.controlAccentColor, controlColor: presentationTheme.list.disclosureArrowColor, switchFrameColor: presentationTheme.list.itemSwitchColors.frameColor, switchContentColor: presentationTheme.list.itemSwitchColors.contentColor, switchHandleColor: presentationTheme.list.itemSwitchColors.handleColor, baseFontSize: fontSize.baseDisplaySize, groupCornerRadius: presentationTheme.m3Active ? CGFloat(MashallahM3.M3Shape.extraLarge) : 16.0, motion: presentationTheme.m3Active ? m3OverlayMotion() : .stockSheet)
    }
}

public extension ActionSheetController {
    convenience init(presentationData: PresentationData, allowInputInset: Bool = false) {
        self.init(theme: ActionSheetControllerTheme(presentationData: presentationData), allowInputInset: allowInputInset)
    }
}

public extension AlertControllerTheme {
    convenience init(presentationTheme: PresentationTheme, fontSize: PresentationFontSize) {
        let actionSheet = presentationTheme.actionSheet
        self.init(backgroundType: actionSheet.backgroundType == .light ? .light : .dark, backgroundColor: actionSheet.itemBackgroundColor, separatorColor: presentationTheme.m3Active ? presentationTheme.list.itemBlocksSeparatorColor : actionSheet.itemHighlightedBackgroundColor, highlightedItemColor: actionSheet.itemHighlightedBackgroundColor, primaryColor: actionSheet.primaryTextColor, secondaryColor: actionSheet.secondaryTextColor, accentColor: actionSheet.controlAccentColor, contrastColor: presentationTheme.list.itemCheckColors.foregroundColor, destructiveColor: actionSheet.destructiveActionTextColor, disabledColor: actionSheet.disabledActionTextColor, controlBorderColor: presentationTheme.list.itemCheckColors.strokeColor, baseFontSize: fontSize.baseDisplaySize, containerCornerRadius: presentationTheme.m3Active ? CGFloat(MashallahM3.M3Shape.extraLarge) : 14.0, motion: presentationTheme.m3Active ? m3OverlayMotion() : .stockDialog)
    }
    
    convenience init(presentationData: PresentationData) {
        let presentationTheme = presentationData.theme
        let actionSheet = presentationTheme.actionSheet
        self.init(backgroundType: actionSheet.backgroundType == .light ? .light : .dark, backgroundColor: actionSheet.itemBackgroundColor, separatorColor: presentationData.theme.m3Active ? presentationData.theme.list.itemBlocksSeparatorColor : actionSheet.itemHighlightedBackgroundColor, highlightedItemColor: actionSheet.itemHighlightedBackgroundColor, primaryColor: actionSheet.primaryTextColor, secondaryColor: actionSheet.secondaryTextColor, accentColor: actionSheet.controlAccentColor, contrastColor: presentationData.theme.list.itemCheckColors.foregroundColor, destructiveColor: actionSheet.destructiveActionTextColor, disabledColor: actionSheet.disabledActionTextColor, controlBorderColor: presentationData.theme.list.itemCheckColors.strokeColor, baseFontSize: presentationData.listsFontSize.baseDisplaySize, containerCornerRadius: presentationData.theme.m3Active ? CGFloat(MashallahM3.M3Shape.extraLarge) : 14.0, motion: presentationData.theme.m3Active ? m3OverlayMotion() : .stockDialog)
    }
}

public extension NavigationControllerTheme {
    convenience init(presentationTheme: PresentationTheme) {
        let navigationStatusBar: NavigationStatusBarStyle
        switch presentationTheme.rootController.statusBarStyle {
        case .black:
            navigationStatusBar = .black
        case .white:
            navigationStatusBar = .white
        }
        self.init(statusBar: navigationStatusBar, navigationBar: NavigationBarTheme(rootControllerTheme: presentationTheme), emptyAreaColor: presentationTheme.chatList.backgroundColor, separatorColor: presentationTheme.rootController.navigationBar.separatorColor, opaqueBackgroundColor: presentationTheme.rootController.navigationBar.opaqueBackgroundColor)
    }
}

public extension PresentationThemeBubbleColorComponents {
    var hasSingleFillColor: Bool {
        if self.fill.count == 1 {
            return true
        }
        for i in 0 ..< self.fill.count - 1 {
            if self.fill[i].argb != self.fill[i + 1].argb {
                return false
            }
        }
        return true
    }
}
