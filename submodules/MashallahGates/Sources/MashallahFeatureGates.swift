import Foundation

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
    /// Reader mode for broadcast channels: the chat is shown bubble-free (flat, full width).
    public var channelReader: Bool

    public init(ghostMode: Bool = false,
                antiDelete: Bool = false,
                antiEdit: Bool = false,
                localCosmetic: Bool = false,
                exteraForward: Bool = false,
                exteraTranslator: Bool = false,
                exteraFilters: Bool = false,
                channelReader: Bool = false) {
        self.ghostMode = ghostMode
        self.antiDelete = antiDelete
        self.antiEdit = antiEdit
        self.localCosmetic = localCosmetic
        self.exteraForward = exteraForward
        self.exteraTranslator = exteraTranslator
        self.exteraFilters = exteraFilters
        self.channelReader = channelReader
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
        self.channelReader = try container.decodeIfPresent(Bool.self, forKey: .channelReader) ?? false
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
    public static var channelReader: Bool { read(\.channelReader) }
}
