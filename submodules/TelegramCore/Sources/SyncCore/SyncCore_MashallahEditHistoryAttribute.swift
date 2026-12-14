import Foundation
import Postbox

/// The earlier texts of a message that was edited while "Keep edit history" was on, oldest first. Stored in the
/// message itself, so the history survives a restart (the in-memory record `RecentlyEditedMessages` does not).
public class MashallahEditHistoryAttribute: MessageAttribute {
    public struct Version: Equatable {
        public let text: String
        /// When this text was written: the edit date of the version, else the message's own date (unix time).
        public let date: Int32

        public init(text: String, date: Int32) {
            self.text = text
            self.date = date
        }
    }

    public static let maxVersions: Int = 20

    public let versions: [Version]

    public init(versions: [Version]) {
        self.versions = versions
    }

    required public init(decoder: PostboxDecoder) {
        let texts = decoder.decodeStringArrayForKey("t")
        let dates = decoder.decodeInt32ArrayForKey("d")
        var versions: [Version] = []
        for i in 0 ..< texts.count {
            versions.append(Version(text: texts[i], date: i < dates.count ? dates[i] : 0))
        }
        self.versions = versions
    }

    public func encode(_ encoder: PostboxEncoder) {
        encoder.encodeStringArray(self.versions.map { $0.text }, forKey: "t")
        encoder.encodeInt32Array(self.versions.map { $0.date }, forKey: "d")
    }
}

public extension Message {
    var mashallahEditHistory: [MashallahEditHistoryAttribute.Version] {
        for attribute in self.attributes {
            if let attribute = attribute as? MashallahEditHistoryAttribute {
                return attribute.versions
            }
        }
        return []
    }
}

public extension EngineMessage {
    var mashallahEditHistory: [MashallahEditHistoryAttribute.Version] {
        return self._asMessage().mashallahEditHistory
    }
}
