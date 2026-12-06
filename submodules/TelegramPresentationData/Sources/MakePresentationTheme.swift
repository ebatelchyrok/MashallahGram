import Foundation
import UIKit
import Display
import Postbox
import TelegramUIPreferences
import TelegramCore
import MashallahM3

/// Neutral: your own messages in quiet gray bubbles.
public func neutralOutgoingBubbleColor(dark: Bool) -> UInt32 {
    return dark ? 0x2f2f2f : 0xf4f4f4
}

/// Only the bubbles are gray: the night half keeps Telegram's blue accent instead of Night's white.
private let neutralNightAccentColor = UIColor(rgb: 0x3e88f7)

private func makeDefaultNeutralPresentationTheme(dark: Bool, extendingThemeReference: PresentationThemeReference?, serviceBackgroundColor: UIColor?, preview: Bool) -> PresentationTheme {
    let reference = extendingThemeReference ?? .builtin(dark ? .neutralNight : .neutral)
    let theme: PresentationTheme
    if dark {
        theme = customizeDefaultDarkPresentationTheme(theme: makeDefaultDarkPresentationTheme(extendingThemeReference: reference, preview: preview), editing: true, title: nil, accentColor: neutralNightAccentColor, backgroundColors: [], bubbleColors: [neutralOutgoingBubbleColor(dark: true)], animateBubbleColors: false, wallpaper: .color(0x000000))
    } else {
        theme = customizeDefaultDayTheme(theme: makeDefaultDayPresentationTheme(extendingThemeReference: reference, serviceBackgroundColor: serviceBackgroundColor, day: true, preview: preview), editing: true, title: nil, accentColor: nil, outgoingAccentColor: nil, backgroundColors: [], bubbleColors: [neutralOutgoingBubbleColor(dark: false)], animateBubbleColors: false, serviceBackgroundColor: serviceBackgroundColor)
    }
    return neutralizedOutgoingColors(theme)
}

/// Gives your own messages the colors the other side's have: tints derived from a gray bubble are too pale for text,
/// links and controls. The bubble itself keeps its own fill; read checks take the accent, as on Telegram's light bubbles.
func neutralizedOutgoingColors(_ theme: PresentationTheme) -> PresentationTheme {
    let message = theme.chat.message
    let incoming = message.incoming
    let outgoing = message.outgoing.withUpdated(primaryTextColor: incoming.primaryTextColor, secondaryTextColor: incoming.secondaryTextColor, linkTextColor: incoming.linkTextColor, linkHighlightColor: incoming.linkHighlightColor, scamColor: incoming.scamColor, textHighlightColor: incoming.textHighlightColor, accentTextColor: incoming.accentTextColor, accentControlColor: incoming.accentControlColor, accentControlDisabledColor: incoming.accentControlDisabledColor, mediaActiveControlColor: incoming.mediaActiveControlColor, mediaInactiveControlColor: incoming.mediaInactiveControlColor, pendingActivityColor: incoming.pendingActivityColor, fileTitleColor: incoming.fileTitleColor, fileDescriptionColor: incoming.fileDescriptionColor, fileDurationColor: incoming.fileDurationColor, mediaPlaceholderColor: incoming.mediaPlaceholderColor, polls: incoming.polls, textSelectionColor: incoming.textSelectionColor, textSelectionKnobColor: incoming.textSelectionKnobColor)
    return theme.withUpdated(chat: theme.chat.withUpdated(message: message.withUpdated(outgoing: outgoing, outgoingCheckColor: incoming.accentControlColor)))
}

public func makeDefaultPresentationTheme(reference: PresentationBuiltinThemeReference, extendingThemeReference: PresentationThemeReference? = nil, serviceBackgroundColor: UIColor?, preview: Bool = false) -> PresentationTheme {
    let theme: PresentationTheme
    switch reference {
        case .dayClassic:
            theme = makeDefaultDayPresentationTheme(extendingThemeReference: extendingThemeReference, serviceBackgroundColor: serviceBackgroundColor, day: false, preview: preview)
        case .day:
            theme = makeDefaultDayPresentationTheme(extendingThemeReference: extendingThemeReference, serviceBackgroundColor: serviceBackgroundColor, day: true, preview: preview)
        case .night:
            theme = makeDefaultDarkPresentationTheme(extendingThemeReference: extendingThemeReference, preview: preview)
        case .nightAccent:
            theme = makeDefaultDarkTintedPresentationTheme(extendingThemeReference: extendingThemeReference, preview: preview)
        case .neutral:
            theme = makeDefaultNeutralPresentationTheme(dark: false, extendingThemeReference: extendingThemeReference, serviceBackgroundColor: serviceBackgroundColor, preview: preview)
        case .neutralNight:
            theme = makeDefaultNeutralPresentationTheme(dark: true, extendingThemeReference: extendingThemeReference, serviceBackgroundColor: serviceBackgroundColor, preview: preview)
    }
    return theme
}

public func customizePresentationTheme(_ theme: PresentationTheme, editing: Bool, title: String? = nil, accentColor: UIColor?, outgoingAccentColor: UIColor?, backgroundColors: [UInt32], bubbleColors: [UInt32], animateBubbleColors: Bool?, wallpaper: TelegramWallpaper? = nil, baseColor: PresentationThemeBaseColor? = nil) -> PresentationTheme {
    if accentColor == nil && bubbleColors.isEmpty && backgroundColors.isEmpty && wallpaper == nil {
        return theme
    }
    switch theme.referenceTheme {
        case .day, .dayClassic, .neutral:
            return customizeDefaultDayTheme(theme: theme, editing: editing, title: title, accentColor: accentColor, outgoingAccentColor: outgoingAccentColor, backgroundColors: backgroundColors, bubbleColors: bubbleColors, animateBubbleColors: animateBubbleColors ?? false, wallpaper: wallpaper, serviceBackgroundColor: nil)
        case .night, .neutralNight:
            return customizeDefaultDarkPresentationTheme(theme: theme, editing: editing, title: title, accentColor: accentColor, backgroundColors: backgroundColors, bubbleColors: bubbleColors, animateBubbleColors: animateBubbleColors ?? false, wallpaper: wallpaper, baseColor: baseColor)
        case .nightAccent:
            return customizeDefaultDarkTintedPresentationTheme(theme: theme, editing: editing, title: title, accentColor: accentColor, backgroundColors: backgroundColors, bubbleColors: bubbleColors, animateBubbleColors: animateBubbleColors ?? false, wallpaper: wallpaper, baseColor: baseColor)
    }
}

public func makePresentationTheme(settings: TelegramThemeSettings, title: String? = nil, serviceBackgroundColor: UIColor? = nil) -> PresentationTheme? {
    let defaultTheme = makeDefaultPresentationTheme(reference: PresentationBuiltinThemeReference(baseTheme: settings.baseTheme), extendingThemeReference: nil, serviceBackgroundColor: serviceBackgroundColor, preview: false)
    return customizePresentationTheme(defaultTheme, editing: true, title: title, accentColor: UIColor(argb: settings.accentColor), outgoingAccentColor: settings.outgoingAccentColor.flatMap { UIColor(argb: $0) }, backgroundColors: [], bubbleColors: settings.messageColors, animateBubbleColors: settings.animateMessageColors, wallpaper: settings.wallpaper)
}

public func makePresentationTheme(cloudTheme: TelegramTheme, dark: Bool = false) -> PresentationTheme? {
    let settings: TelegramThemeSettings?
    if let exactSettings = cloudTheme.settings?.first(where: { dark ? ($0.baseTheme == .night || $0.baseTheme == .tinted) : ($0.baseTheme == .classic || $0.baseTheme == .day) }) {
        settings = exactSettings
    } else if let firstSettings = cloudTheme.settings?.first {
        settings = firstSettings
    } else {
        settings = nil
    }
    guard let settings else {
        return nil
    }
    let defaultTheme = makeDefaultPresentationTheme(reference: PresentationBuiltinThemeReference(baseTheme: settings.baseTheme), extendingThemeReference: .cloud(PresentationCloudTheme(theme: cloudTheme, resolvedWallpaper: nil, creatorAccountId: nil)), serviceBackgroundColor: nil, preview: false)
    return customizePresentationTheme(defaultTheme, editing: true, accentColor: UIColor(argb: settings.accentColor), outgoingAccentColor: settings.outgoingAccentColor.flatMap { UIColor(argb: $0) }, backgroundColors: [], bubbleColors: settings.messageColors, animateBubbleColors: settings.animateMessageColors, wallpaper: settings.wallpaper)
}

public func makePresentationTheme(chatTheme: ChatTheme, dark: Bool = false) -> PresentationTheme? {
    guard case let .gift(_, themeSettings) = chatTheme else {
        return nil
    }
    let settings: TelegramThemeSettings?
    if let exactSettings = themeSettings.first(where: { dark ? ($0.baseTheme == .night || $0.baseTheme == .tinted) : ($0.baseTheme == .classic || $0.baseTheme == .day) }) {
        settings = exactSettings
    } else if let firstSettings = themeSettings.first {
        settings = firstSettings
    } else {
        settings = nil
    }
    guard let settings else {
        return nil
    }
    let defaultTheme = makeDefaultPresentationTheme(reference: PresentationBuiltinThemeReference(baseTheme: settings.baseTheme), serviceBackgroundColor: nil, preview: false)
    let theme = customizePresentationTheme(defaultTheme, editing: false, accentColor: UIColor(rgb: settings.accentColor), outgoingAccentColor: settings.outgoingAccentColor.flatMap { UIColor(rgb: $0) }, backgroundColors: [], bubbleColors: settings.messageColors, animateBubbleColors: settings.animateMessageColors, wallpaper: settings.wallpaper)
    if case let .gift(starGiftValue, _) = chatTheme {
        theme.starGift = starGiftValue
    }
    return theme
}

public func makePresentationTheme(cloudTheme: TelegramTheme, baseTheme: TelegramBaseTheme? = nil) -> PresentationTheme? {
    let settings: TelegramThemeSettings?
    if let exactSettings = cloudTheme.settings?.first(where: { $0.baseTheme == baseTheme }) {
        settings = exactSettings
    } else if let firstSettings = cloudTheme.settings?.first {
        settings = firstSettings
    } else {
        settings = nil
    }
    guard let settings = settings else {
        return nil
    }
    let defaultTheme = makeDefaultPresentationTheme(reference: PresentationBuiltinThemeReference(baseTheme: settings.baseTheme), extendingThemeReference: nil, serviceBackgroundColor: nil, preview: false)
    return customizePresentationTheme(defaultTheme, editing: true, accentColor: UIColor(argb: settings.accentColor), outgoingAccentColor: settings.outgoingAccentColor.flatMap { UIColor(argb: $0) }, backgroundColors: [], bubbleColors: settings.messageColors, animateBubbleColors: settings.animateMessageColors, wallpaper: settings.wallpaper)
}

public func makePresentationTheme(mediaBox: MediaBox, themeReference: PresentationThemeReference, baseTheme: TelegramBaseTheme? = nil, extendingThemeReference: PresentationThemeReference? = nil, accentColor: UIColor? = nil, outgoingAccentColor: UIColor? = nil, backgroundColors: [UInt32] = [], bubbleColors: [UInt32] = [], animateBubbleColors: Bool? = nil, wallpaper: TelegramWallpaper? = nil, baseColor: PresentationThemeBaseColor? = nil, serviceBackgroundColor: UIColor? = nil, preview: Bool = false, m3: MashallahM3.M3Override? = nil) -> PresentationTheme? {
    var accentColor = accentColor
    if accentColor == .clear {
        accentColor = nil
    }
    let theme: PresentationTheme
    switch themeReference {
        case let .builtin(reference):
            let defaultTheme = makeDefaultPresentationTheme(reference: reference, extendingThemeReference: extendingThemeReference, serviceBackgroundColor: serviceBackgroundColor, preview: preview)
            // Neutral keeps its gray bubbles under a picked accent, which would otherwise color them.
            if reference.isNeutral && bubbleColors.isEmpty && accentColor != nil {
                let customizedTheme = customizePresentationTheme(defaultTheme, editing: true, accentColor: accentColor, outgoingAccentColor: outgoingAccentColor, backgroundColors: backgroundColors, bubbleColors: [neutralOutgoingBubbleColor(dark: reference == .neutralNight)], animateBubbleColors: animateBubbleColors, wallpaper: wallpaper ?? (reference == .neutralNight ? .color(0x000000) : nil), baseColor: baseColor)
                theme = neutralizedOutgoingColors(customizedTheme)
            } else {
                theme = customizePresentationTheme(defaultTheme, editing: true, accentColor: accentColor, outgoingAccentColor: outgoingAccentColor, backgroundColors: backgroundColors, bubbleColors: bubbleColors, animateBubbleColors: animateBubbleColors, wallpaper: wallpaper, baseColor: baseColor)
            }
        case let .local(info):
            if let path = mediaBox.completedResourcePath(info.resource), let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedRead), let loadedTheme = makePresentationTheme(data: data, themeReference: themeReference, resolvedWallpaper: info.resolvedWallpaper) {
                theme = customizePresentationTheme(loadedTheme, editing: false, accentColor: accentColor, outgoingAccentColor: outgoingAccentColor, backgroundColors: backgroundColors, bubbleColors: bubbleColors, animateBubbleColors: animateBubbleColors, wallpaper: wallpaper)
            } else {
                return nil
            }
        case let .cloud(info):
            let settings: TelegramThemeSettings?
            if let exactSettings = info.theme.settings?.first(where: { $0.baseTheme == baseTheme }) {
                settings = exactSettings
            } else if let firstSettings = info.theme.settings?.first {
                settings = firstSettings
            } else {
                settings = nil
            }
            if let settings = settings {
                if let loadedTheme = makePresentationTheme(mediaBox: mediaBox, themeReference: .builtin(PresentationBuiltinThemeReference(baseTheme: settings.baseTheme)), extendingThemeReference: themeReference, accentColor: accentColor ?? UIColor(argb: settings.accentColor), outgoingAccentColor: outgoingAccentColor ?? settings.outgoingAccentColor.flatMap { UIColor(argb: $0) }, backgroundColors: [], bubbleColors: bubbleColors.isEmpty ? settings.messageColors : bubbleColors, animateBubbleColors: animateBubbleColors ?? settings.animateMessageColors, wallpaper: wallpaper ?? settings.wallpaper, serviceBackgroundColor: serviceBackgroundColor, preview: preview) {
                    theme = loadedTheme
                } else {
                    return nil
                }
            } else if let file = info.theme.file, let path = mediaBox.completedResourcePath(file.resource), let data = try? Data(contentsOf: URL(fileURLWithPath: path), options: .mappedRead), let loadedTheme = makePresentationTheme(data: data, themeReference: themeReference, resolvedWallpaper: info.resolvedWallpaper) {
                theme = customizePresentationTheme(loadedTheme, editing: false, accentColor: accentColor, outgoingAccentColor: outgoingAccentColor, backgroundColors: backgroundColors, bubbleColors: bubbleColors, animateBubbleColors: animateBubbleColors, wallpaper: wallpaper)
            } else {
                return nil
            }
    }
    if let m3 = m3 {
        return applyMashallahM3(to: theme, override: m3)
    }
    return theme
}

/// Mashallah M3 hook. Builds the override from experimental settings; nil = off.
/// The recolour reuses the stock accent/bubble machinery (.attheme path), so a
/// seed change repaints the client with no component edits. Separators use
/// outlineVariant, sheet/menu containers surfaceContainer, dark list/chat
/// surfaces the ladder, incoming bubbles the neutral container; full per-role
/// mapping stays out (thin patch layer).
public func m3OverrideFromExperimentalSettings(_ settings: ExperimentalUISettings) -> MashallahM3.M3Override? {
    guard settings.m3EnabledOverride == true else {
        return nil
    }
    return MashallahM3.M3Override(
        enabled: true,
        seedArgb: settings.m3SeedArgb ?? MashallahM3.M3Override.defaultSeed,
        // SAM-54: Expressive is mandatory, not an option — on unless pinned off.
        expressive: settings.m3Expressive ?? true
    )
}

private func applyMashallahM3(to theme: PresentationTheme, override m3: MashallahM3.M3Override) -> PresentationTheme {
    guard m3.enabled else {
        return theme
    }
    let dark: Bool
    switch theme.referenceTheme {
        case .day, .dayClassic:
            dark = false
        case .night, .nightAccent:
            dark = true
        default:
            // .neutral / .neutralNight keep stock colors (follow-up).
            return theme
    }
    let scheme = MashallahM3.m3Scheme(seedArgb: m3.seedArgb, dark: dark, expressive: m3.expressive)
    let inputs = MashallahM3.M3RecolorInputs(scheme: scheme)
    let accent = UIColor(argb: inputs.accentArgb)
    let result: PresentationTheme
    if dark && theme.referenceTheme == .nightAccent {
        result = customizeDefaultDarkTintedPresentationTheme(theme: theme, editing: true, title: nil, accentColor: accent, backgroundColors: [], bubbleColors: inputs.bubbleArgb, animateBubbleColors: false, wallpaper: nil, baseColor: nil)
    } else if dark {
        result = customizeDefaultDarkPresentationTheme(theme: theme, editing: true, title: nil, accentColor: accent, backgroundColors: [], bubbleColors: inputs.bubbleArgb, animateBubbleColors: false, wallpaper: nil, baseColor: nil)
    } else {
        result = customizeDefaultDayTheme(theme: theme, editing: true, title: nil, accentColor: accent, outgoingAccentColor: nil, backgroundColors: [], bubbleColors: inputs.bubbleArgb, animateBubbleColors: false, wallpaper: nil, serviceBackgroundColor: nil)
    }
    return applyMashallahM3Surfaces(to: result, scheme: scheme, dark: dark)
}

/// SAM-54: M3 surfaces in one place. Separators use outlineVariant (quiet
/// separation, incl. tab/nav/search/input chrome); sheet/menu containers use
/// surfaceContainer (spec roles); search bar and input field use their spec
/// containers; dark grouped/modal/chat surfaces use the surfaceContainer
/// ladder so the seed repaints them. Pure-black pages stay black (AMOLED + M3-on-OLED:
/// surface is black, elevation comes from tonal containers). Incoming bubbles
/// are the neutral container (first-party M3-expressive chat pattern);
/// outgoing already come from container roles via M3RecolorInputs.
private func applyMashallahM3Surfaces(to theme: PresentationTheme, scheme: MashallahM3.M3Scheme, dark: Bool) -> PresentationTheme {
    let separator = UIColor(argb: scheme.outlineVariant)
    var list = theme.list.withUpdated(
        itemBlocksSeparatorColor: separator,
        itemPlainSeparatorColor: separator
    )
    var chatList = theme.chatList.withUpdated(
        itemSeparatorColor: separator
    )
    // M3 chrome: quiet hairlines everywhere; search bar = surfaceContainerHigh
    // (spec container role); input field = surfaceContainerHighest (spec filled
    // text field). Stock alphas kept (input field 0.95 dark / 0.8 light).
    // M3 search bar roles: field container = surfaceContainerHigh (the pill
    // reads inputFillColor — SearchBarNode.swift:1154), text = onSurface,
    // supporting text/icons = onSurfaceVariant.
    let rootController = theme.rootController.withUpdated(
        tabBar: theme.rootController.tabBar.withUpdated(separatorColor: separator),
        navigationBar: theme.rootController.navigationBar.withUpdated(separatorColor: separator),
        navigationSearchBar: theme.rootController.navigationSearchBar.withUpdated(
            backgroundColor: UIColor(argb: scheme.surfaceContainerHigh),
            inputFillColor: UIColor(argb: scheme.surfaceContainerHigh),
            inputTextColor: UIColor(argb: scheme.onSurface),
            inputPlaceholderTextColor: UIColor(argb: scheme.onSurfaceVariant),
            inputIconColor: UIColor(argb: scheme.onSurfaceVariant),
            inputClearButtonColor: UIColor(argb: scheme.onSurfaceVariant),
            separatorColor: separator
        )
    )
    var chat = theme.chat.withUpdated(
        inputPanel: theme.chat.inputPanel.withUpdated(
            panelSeparatorColor: separator,
            inputBackgroundColor: UIColor(argb: scheme.surfaceContainerHighest).withAlphaComponent(dark ? 0.95 : 0.8)
        ),
        inputMediaPanel: theme.chat.inputMediaPanel.withUpdated(
            panelSeparatorColor: separator
        )
    )
    // Sheet/menu containers = surfaceContainer (dialog shares the sheet field —
    // one rung below its spec role, see checklist). Stock translucency is kept
    // (0.8 sheets, 0.78 menus, both themes).
    // M3 pressed state layer (spec: on-surface at 10% over the container).
    // Overlay-pattern fields keep their translucent structure (ContextActionNode
    // animates the overlay node alpha; ActionSheetButtonItem swaps the bg);
    // the opaque sheet highlight is pre-composited over the container.
    // List/chatList flat fills stay stock: their light cells are not M3
    // containers (see checklist).
    let container = UIColor(argb: scheme.surfaceContainer)
    let pressedAlpha = CGFloat(MashallahM3.M3StateLayer.pressed)
    let pressedOverlay = UIColor(argb: scheme.onSurface).withAlphaComponent(pressedAlpha)
    let actionSheet = theme.actionSheet.withUpdated(
        opaqueItemBackgroundColor: container,
        itemBackgroundColor: container.withAlphaComponent(0.8),
        opaqueItemHighlightedBackgroundColor: UIColor(argb: scheme.onSurface).blitOver(container, alpha: pressedAlpha),
        itemHighlightedBackgroundColor: pressedOverlay
    )
    let contextMenu = theme.contextMenu.withUpdated(
        backgroundColor: container.withAlphaComponent(0.78),
        containerCornerRadius: CGFloat(MashallahM3.M3Shape.extraSmall),
        itemHighlightedBackgroundColor: pressedOverlay
    )
    if dark {
        list = list.withUpdated(
            modalBlocksBackgroundColor: UIColor(argb: scheme.surfaceContainerLow),
            modalPlainBackgroundColor: UIColor(argb: scheme.surfaceContainerLow),
            itemBlocksBackgroundColor: UIColor(argb: scheme.surfaceContainerLow),
            itemModalBlocksBackgroundColor: UIColor(argb: scheme.surfaceContainer)
        )
        chatList = chatList.withUpdated(
            pinnedItemBackgroundColor: UIColor(argb: scheme.surfaceContainerLow)
        )
        let incomingFill = [UIColor(argb: scheme.surfaceContainerHigh).withAlphaComponent(0.9)]
        let incomingBubble = theme.chat.message.incoming.bubble.withUpdated(
            withWallpaper: theme.chat.message.incoming.bubble.withWallpaper.withUpdated(fill: incomingFill),
            withoutWallpaper: theme.chat.message.incoming.bubble.withoutWallpaper.withUpdated(fill: incomingFill)
        )
        let message = theme.chat.message.withUpdated(
            incoming: theme.chat.message.incoming.withUpdated(bubble: incomingBubble)
        )
        chat = chat.withUpdated(message: message)
    }
    let result = PresentationTheme(name: theme.name, index: theme.index, referenceTheme: theme.referenceTheme, overallDarkAppearance: theme.overallDarkAppearance, intro: theme.intro, passcode: theme.passcode, rootController: rootController, list: list, chatList: chatList, chat: chat, actionSheet: actionSheet, contextMenu: contextMenu, inAppNotification: theme.inAppNotification, chart: theme.chart, preview: theme.preview, m3Active: true)
    // Full-init rebuild drops post-hoc flags: carry them like DefaultAccentPresentationData does.
    result.forceSync = theme.forceSync
    result.starGift = theme.starGift
    return result
}

/// Where the chat's look rule (`resolveChatLook`, `ChatLook.swift`) loads themes' files from: the account manager's
/// media box, held here so the rule and its callers (the profile is Postbox-free) need not import Postbox.
public struct ChatLookThemeResources {
    let mediaBox: MediaBox

    public init(mediaBox: MediaBox) {
        self.mediaBox = mediaBox
    }
}

/// The theme with bubble mode off, built once from the mode's own theme choice and recoloured for the plain page. Both
/// presentation-data entry points call it, so the first frame and every later update show the same theme.
public func makeBubblelessPresentationTheme(mediaBox: MediaBox, themeSettings: PresentationThemeSettings, autoNightModeTriggered: Bool, m3: MashallahM3.M3Override? = nil) -> PresentationTheme {
    let reference: PresentationThemeReference
    var preferredBaseTheme: TelegramBaseTheme?
    if autoNightModeTriggered {
        reference = themeSettings.currentModeAutomaticThemeSwitchSetting.theme
        if let baseTheme = themeSettings.themePreferredBaseTheme[reference.index], [.night, .tinted].contains(baseTheme) {
            preferredBaseTheme = baseTheme
        } else {
            preferredBaseTheme = .night
        }
    } else {
        reference = themeSettings.currentModeTheme
        if let baseTheme = themeSettings.themePreferredBaseTheme[reference.index], [.classic, .day].contains(baseTheme) {
            preferredBaseTheme = baseTheme
        }
    }
    
    let storedColors = themeSettings.themeSpecificAccentColors[reference.index]
    var colors = storedColors
    // As with bubbles, Night at night without colours of its own takes Telegram's blue.
    if autoNightModeTriggered && reference == .builtin(.night) && colors == nil {
        colors = PresentationThemeAccentColor(baseColor: .blue)
    }
    if let current = colors, current.baseColor == .theme {
        colors = nil
    }
    
    // Outgoing bubbles: the theme's own bubble colours; a builtin theme without colours of its own is light green
    // rather than the colour its wallpaper was made for; Neutral keeps its gray.
    let bubbleColors: [UInt32]
    var wallpaper = colors?.wallpaper
    if let colors, !colors.customBubbleColors.isEmpty {
        bubbleColors = colors.customBubbleColors
    } else if case let .builtin(builtin) = reference, !builtin.isNeutral, storedColors == nil || storedColors?.baseColor == .theme {
        bubbleColors = bubblelessDefaultOutgoingBubbleColors(dark: builtin == .night || builtin == .nightAccent)
        wallpaper = nil
    } else {
        bubbleColors = []
    }
    
    // The recolouring replaces every service colour the plain page shows, so no service colour is derived from a
    // wallpaper here.
    let theme = makePresentationTheme(mediaBox: mediaBox, themeReference: reference, baseTheme: preferredBaseTheme, accentColor: colors?.colorFor(baseTheme: preferredBaseTheme ?? .day), bubbleColors: bubbleColors, wallpaper: wallpaper, baseColor: colors?.baseColor, serviceBackgroundColor: nil, m3: m3) ?? defaultPresentationTheme
    return bubblelessPresentationTheme(theme)
}
