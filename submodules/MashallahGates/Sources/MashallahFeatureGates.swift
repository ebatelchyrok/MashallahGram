import Foundation

/// Fine-grained fork options, stored by raw value in `MashallahFeatureFlags.options` so a new option needs no
/// change to the stored shape: an absent key reads as `defaultValue`. The master switches stay the typed fields
/// of `MashallahFeatureFlags`; an option refines one of them.
public enum MashallahOption: String, CaseIterable {
    // Ghost mode parts (all follow the master switch; each can be let through on its own).
    case ghostRead
    case ghostOnline
    case ghostTyping
    case ghostStories
    /// Send every message without a notification sound while ghost mode is on.
    case ghostSilentSend
    /// Seconds in the time under a message.
    case showSeconds
    /// Do not ask before opening a link whose text shows another address (never skips the proxy or login-part asks).
    case skipLinkWarning

    public var defaultValue: Bool {
        switch self {
        case .ghostRead, .ghostOnline, .ghostTyping, .ghostStories:
            return true
        case .ghostSilentSend, .showSeconds, .skipLinkWarning:
            return false
        }
    }
}

/// Fork feature flags, stored (all default false) and latched per process.
///
/// `ExperimentalUISettings.mashallah` (TelegramUIPreferences, optional so old
/// stored settings decode) feeds `MashallahFeatureGates.update(from:)`, called
/// from the presentation-data entry point on every rebuild. State-machine code
/// (TelegramCore), which cannot see settings, reads the latch. Default OFF =
/// pixel-identical current behavior; a toggle applies on the next rebuild.
public struct MashallahFeatureFlags: Codable, Equatable {
    public var ghostMode: Bool
    public var antiDelete: Bool
    public var antiEdit: Bool
    public var localCosmetic: Bool
    public var exteraForward: Bool
    public var exteraTranslator: Bool
    public var exteraFilters: Bool
    /// Raw values of `MashallahOption` to their stored state; see `value(_:)`.
    public var options: [String: Bool]
    /// Reader mode for broadcast channels: the chat is shown bubble-free (flat, full width).
    public var channelReader: Bool
    /// Unified "All accounts" entry: one chat list that merges the chats of several accounts.
    public var unifiedAccount: Bool

    public init(ghostMode: Bool = false,
                antiDelete: Bool = false,
                antiEdit: Bool = false,
                localCosmetic: Bool = false,
                exteraForward: Bool = false,
                exteraTranslator: Bool = false,
                exteraFilters: Bool = false,
                options: [String: Bool] = [:],
                channelReader: Bool = false,
                unifiedAccount: Bool = false) {
        self.ghostMode = ghostMode
        self.antiDelete = antiDelete
        self.antiEdit = antiEdit
        self.localCosmetic = localCosmetic
        self.exteraForward = exteraForward
        self.exteraTranslator = exteraTranslator
        self.exteraFilters = exteraFilters
        self.options = options
        self.channelReader = channelReader
        self.unifiedAccount = unifiedAccount
    }

    public func value(_ option: MashallahOption) -> Bool {
        return self.options[option.rawValue] ?? option.defaultValue
    }

    public mutating func set(_ option: MashallahOption, _ value: Bool) {
        self.options[option.rawValue] = value
    }

    // Resilient decode: a partial/old blob must never throw (that would reset
    // every experimental flag); missing keys read as false.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.ghostMode = try container.decodeIfPresent(Bool.self, forKey: .ghostMode) ?? false
        self.antiDelete = try container.decodeIfPresent(Bool.self, forKey: .antiDelete) ?? false
        self.antiEdit = try container.decodeIfPresent(Bool.self, forKey: .antiEdit) ?? false
        self.localCosmetic = try container.decodeIfPresent(Bool.self, forKey: .localCosmetic) ?? false
        self.exteraForward = try container.decodeIfPresent(Bool.self, forKey: .exteraForward) ?? false
        self.exteraTranslator = try container.decodeIfPresent(Bool.self, forKey: .exteraTranslator) ?? false
        self.exteraFilters = try container.decodeIfPresent(Bool.self, forKey: .exteraFilters) ?? false
        self.options = try container.decodeIfPresent([String: Bool].self, forKey: .options) ?? [:]
        self.channelReader = try container.decodeIfPresent(Bool.self, forKey: .channelReader) ?? false
        self.unifiedAccount = try container.decodeIfPresent(Bool.self, forKey: .unifiedAccount) ?? false
    }
}

/// Process-wide latch. Mirrors the codebase's latch-once switches
/// (`SharedAccountContextImpl.latchChatListV2`): read per use, never cached
/// by callers, so a settings change applies without relaunch where the
/// pipeline rebuilds.
public final class MashallahFeatureGates {
    private static let lock = NSLock()
    private static var _flags = MashallahFeatureFlags()

    public static func update(from flags: MashallahFeatureFlags?) {
        lock.lock()
        _flags = flags ?? MashallahFeatureFlags()
        lock.unlock()
    }

    private static func read(_ keyPath: KeyPath<MashallahFeatureFlags, Bool>) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return _flags[keyPath: keyPath]
    }

    public static var ghostMode: Bool { read(\.ghostMode) }
    public static var antiDelete: Bool { read(\.antiDelete) }
    public static var antiEdit: Bool { read(\.antiEdit) }
    public static var localCosmetic: Bool { read(\.localCosmetic) }
    public static var exteraForward: Bool { read(\.exteraForward) }
    public static var exteraTranslator: Bool { read(\.exteraTranslator) }
    public static var exteraFilters: Bool { read(\.exteraFilters) }
    public static var unifiedAccount: Bool { read(\.unifiedAccount) }

    /// The state of one option, whatever its master switch says.
    public static func option(_ option: MashallahOption) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return _flags.value(option)
    }

    // Ghost mode, part by part: the master switch AND the part's own option.
    public static var ghostBlocksRead: Bool { ghostMode && option(.ghostRead) }
    public static var ghostBlocksOnline: Bool { ghostMode && option(.ghostOnline) }
    public static var ghostBlocksTyping: Bool { ghostMode && option(.ghostTyping) }
    public static var ghostBlocksStories: Bool { ghostMode && option(.ghostStories) }
    public static var ghostSilentSend: Bool { ghostMode && option(.ghostSilentSend) }
    public static var channelReader: Bool { read(\.channelReader) }
}
