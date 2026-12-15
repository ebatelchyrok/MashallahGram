import Foundation
import UIKit
import Display
import SwiftSignalKit
import TelegramCore
import TelegramPresentationData
import TelegramUIPreferences
import MashallahGates
import ItemListUI
import PresentationDataUtils
import AccountContext
import AlertComponent

/// Settings ▸ "MashallahGram": the fork's user-facing switches (ghost, anti-delete / anti-edit, Extera,
/// Material 3 Expressive) as a normal settings screen instead of Debug Settings rows. It reads and writes the
/// same `ExperimentalUISettings` fields the Debug rows do (`mashallah`, `m3EnabledOverride`, `m3SeedArgb`), so
/// both entry points always agree. Defaults stay OFF.
private enum MashallahToggle: Int, CaseIterable {
    case ghostMode
    case antiDelete
    case antiEdit
    case exteraForward
    case exteraTranslator
    case exteraFilters
    case channelReader
    case unifiedAccount

    var title: String {
        switch self {
        case .ghostMode: return "Ghost mode"
        case .antiDelete: return "Keep deleted messages"
        case .antiEdit: return "Keep edit history"
        case .exteraForward: return "Forward without sender"
        case .exteraTranslator: return "Alternative translator"
        case .exteraFilters: return "Hide ads and stories"
        case .channelReader: return "Channel reader mode"
        case .unifiedAccount: return "Unified account"
        }
    }

    func value(in flags: MashallahFeatureFlags) -> Bool {
        switch self {
        case .ghostMode: return flags.ghostMode
        case .antiDelete: return flags.antiDelete
        case .antiEdit: return flags.antiEdit
        case .exteraForward: return flags.exteraForward
        case .exteraTranslator: return flags.exteraTranslator
        case .exteraFilters: return flags.exteraFilters
        case .channelReader: return flags.channelReader
        case .unifiedAccount: return flags.unifiedAccount
        }
    }

    func set(_ value: Bool, in flags: inout MashallahFeatureFlags) {
        switch self {
        case .ghostMode: flags.ghostMode = value
        case .antiDelete: flags.antiDelete = value
        case .antiEdit: flags.antiEdit = value
        case .exteraForward: flags.exteraForward = value
        case .exteraTranslator: flags.exteraTranslator = value
        case .exteraFilters: flags.exteraFilters = value
        case .channelReader: flags.channelReader = value
        case .unifiedAccount: flags.unifiedAccount = value
        }
    }
}

private func mashallahOptionTitle(_ option: MashallahOption) -> String {
    switch option {
    case .ghostRead: return "Hide read receipts"
    case .ghostOnline: return "Hide online status"
    case .ghostTyping: return "Hide typing"
    case .ghostStories: return "Hide story views"
    case .ghostSilentSend: return "Send without sound"
    case .showSeconds: return "Seconds in message time"
    case .skipLinkWarning: return "Skip link warning"
    }
}

private let mashallahSeedPresets: [(name: String, argb: UInt32)] = [
    (name: "Baseline Purple", argb: 0xFF6750A4),
    (name: "Blue", argb: 0xFF0B57D0),
    (name: "Green", argb: 0xFF146C2E),
    (name: "Orange", argb: 0xFFB35400)
]

private func mashallahSeedLabel(_ seed: UInt32?) -> String {
    guard let seed = seed else {
        return "Default"
    }
    if let preset = mashallahSeedPresets.first(where: { $0.argb == seed }) {
        return preset.name
    }
    return String(format: "#%06X", seed & 0x00FFFFFF)
}

private final class MashallahSettingsArguments {
    let sharedContext: SharedAccountContext
    let present: (ViewController) -> Void

    init(sharedContext: SharedAccountContext, present: @escaping (ViewController) -> Void) {
        self.sharedContext = sharedContext
        self.present = present
    }
}

private enum MashallahSettingsEntry: ItemListNodeEntry {
    case header(Int, String)
    case toggle(Int, MashallahToggle, Bool)
    case option(Int, MashallahOption, Bool)
    case m3Enabled(Int, Bool)
    case m3Seed(Int, UInt32?)
    case footer(Int, String)

    var stableId: Int {
        switch self {
        case let .header(id, _), let .toggle(id, _, _), let .option(id, _, _), let .m3Enabled(id, _), let .m3Seed(id, _), let .footer(id, _):
            return id
        }
    }

    var section: ItemListSectionId {
        return 0
    }

    static func <(lhs: MashallahSettingsEntry, rhs: MashallahSettingsEntry) -> Bool {
        return lhs.stableId < rhs.stableId
    }

    func item(presentationData: ItemListPresentationData, arguments: Any) -> ListViewItem {
        let arguments = arguments as! MashallahSettingsArguments
        switch self {
        case let .header(_, text):
            return ItemListSectionHeaderItem(presentationData: presentationData, text: text, sectionId: self.section)
        case let .footer(_, text):
            return ItemListTextItem(presentationData: presentationData, text: .plain(text), sectionId: self.section)
        case let .toggle(_, toggle, value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: toggle.title, value: value, sectionId: self.section, style: .blocks, updated: { value in
                let _ = updateExperimentalUISettingsInteractively(accountManager: arguments.sharedContext.accountManager, { settings in
                    var settings = settings
                    var flags = settings.mashallah ?? MashallahFeatureFlags()
                    toggle.set(value, in: &flags)
                    settings.mashallah = flags
                    return settings
                }).start()
            })
        case let .option(_, option, value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: mashallahOptionTitle(option), value: value, sectionId: self.section, style: .blocks, updated: { value in
                let _ = updateExperimentalUISettingsInteractively(accountManager: arguments.sharedContext.accountManager, { settings in
                    var settings = settings
                    var flags = settings.mashallah ?? MashallahFeatureFlags()
                    flags.set(option, value)
                    settings.mashallah = flags
                    return settings
                }).start()
            })
        case let .m3Enabled(_, value):
            return ItemListSwitchItem(presentationData: presentationData, systemStyle: .glass, title: "Material 3 Expressive", value: value, sectionId: self.section, style: .blocks, updated: { value in
                let _ = updateExperimentalUISettingsInteractively(accountManager: arguments.sharedContext.accountManager, { settings in
                    var settings = settings
                    settings.m3EnabledOverride = value
                    return settings
                }).start()
            })
        case let .m3Seed(_, value):
            return ItemListDisclosureItem(presentationData: presentationData, systemStyle: .glass, title: "Theme color", label: mashallahSeedLabel(value), sectionId: self.section, style: .blocks, action: {
                let presentationData = arguments.sharedContext.currentPresentationData.with { $0 }
                var actions: [AlertScreen.Action] = []
                for seed in mashallahSeedPresets {
                    actions.append(.init(title: seed.name, action: {
                        let _ = updateExperimentalUISettingsInteractively(accountManager: arguments.sharedContext.accountManager, { settings in
                            var settings = settings
                            settings.m3SeedArgb = seed.argb
                            return settings
                        }).start()
                    }))
                }
                actions.append(.init(title: presentationData.strings.Common_Cancel))
                let controller = AlertScreen(
                    configuration: AlertScreen.Configuration(actionAlignment: .vertical),
                    text: "The color repaints the whole client without a restart.",
                    actions: actions,
                    updatedPresentationData: (presentationData, arguments.sharedContext.presentationData)
                )
                arguments.present(controller)
            })
        }
    }
}

private func mashallahSettingsEntries(settings: ExperimentalUISettings) -> [MashallahSettingsEntry] {
    let flags = settings.mashallah ?? MashallahFeatureFlags()
    var entries: [MashallahSettingsEntry] = []
    var id = 0
    func next() -> Int {
        id += 1
        return id
    }

    entries.append(.header(next(), "DESIGN"))
    entries.append(.m3Enabled(next(), settings.m3EnabledOverride ?? true))
    entries.append(.m3Seed(next(), settings.m3SeedArgb))
    entries.append(.footer(next(), "Material 3 Expressive recolors the client from one seed color."))

    entries.append(.header(next(), "PRIVACY"))
    entries.append(.toggle(next(), .ghostMode, MashallahToggle.ghostMode.value(in: flags)))
    entries.append(.option(next(), .ghostRead, flags.value(.ghostRead)))
    entries.append(.option(next(), .ghostOnline, flags.value(.ghostOnline)))
    entries.append(.option(next(), .ghostTyping, flags.value(.ghostTyping)))
    entries.append(.option(next(), .ghostStories, flags.value(.ghostStories)))
    entries.append(.option(next(), .ghostSilentSend, flags.value(.ghostSilentSend)))
    entries.append(.footer(next(), "Ghost mode sends no read receipts, online status, typing or story views. Switch off a part below to let it through. Sending a message still tells the sender you read the chat."))

    entries.append(.header(next(), "ACCOUNTS"))
    entries.append(.toggle(next(), .unifiedAccount, MashallahToggle.unifiedAccount.value(in: flags)))
    entries.append(.footer(next(), "Adds an \"All accounts\" entry that merges the chats of your accounts into one list. There is no limit on the number of accounts."))

    entries.append(.header(next(), "READING"))
    entries.append(.toggle(next(), .channelReader, MashallahToggle.channelReader.value(in: flags)))
    entries.append(.footer(next(), "Reader mode shows channel posts as a flat, full-width feed without bubbles."))

    entries.append(.header(next(), "MESSAGES"))
    entries.append(.toggle(next(), .antiDelete, MashallahToggle.antiDelete.value(in: flags)))
    entries.append(.toggle(next(), .antiEdit, MashallahToggle.antiEdit.value(in: flags)))
    entries.append(.footer(next(), "Deleted messages and edits are kept only for chats seen since the app was installed."))

    entries.append(.header(next(), "CHAT"))
    entries.append(.option(next(), .showSeconds, flags.value(.showSeconds)))
    entries.append(.option(next(), .skipLinkWarning, flags.value(.skipLinkWarning)))
    entries.append(.footer(next(), "The link warning is still shown for proxy links and links that hide their real host."))

    entries.append(.header(next(), "EXTRA"))
    entries.append(.toggle(next(), .exteraForward, MashallahToggle.exteraForward.value(in: flags)))
    entries.append(.toggle(next(), .exteraTranslator, MashallahToggle.exteraTranslator.value(in: flags)))
    entries.append(.toggle(next(), .exteraFilters, MashallahToggle.exteraFilters.value(in: flags)))
    return entries
}

public func mashallahSettingsController(sharedContext: SharedAccountContext) -> ViewController {
    var presentImpl: ((ViewController) -> Void)?
    let arguments = MashallahSettingsArguments(sharedContext: sharedContext, present: { controller in
        presentImpl?(controller)
    })

    let signal = combineLatest(sharedContext.presentationData, sharedContext.accountManager.sharedData(keys: Set([ApplicationSpecificSharedDataKeys.experimentalUISettings])))
    |> map { presentationData, sharedData -> (ItemListControllerState, (ItemListNodeState, Any)) in
        let settings: ExperimentalUISettings = sharedData.entries[ApplicationSpecificSharedDataKeys.experimentalUISettings]?.get(ExperimentalUISettings.self) ?? ExperimentalUISettings.defaultSettings
        let controllerState = ItemListControllerState(presentationData: ItemListPresentationData(presentationData), title: .text("MashallahGram"), leftNavigationButton: nil, rightNavigationButton: nil, backNavigationButton: ItemListBackButton(title: presentationData.strings.Common_Back))
        let listState = ItemListNodeState(presentationData: ItemListPresentationData(presentationData), entries: mashallahSettingsEntries(settings: settings), style: .blocks)
        return (controllerState, (listState, arguments))
    }

    let controller = ItemListController(sharedContext: sharedContext, state: signal)
    presentImpl = { [weak controller] c in
        controller?.present(c, in: .window(.root), with: nil)
    }
    return controller
}
