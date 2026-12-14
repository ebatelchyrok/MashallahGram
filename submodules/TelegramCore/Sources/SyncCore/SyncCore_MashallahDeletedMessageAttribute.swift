import Foundation
import Postbox

/// Set on a message that the server deleted while "Keep deleted messages" was on. The message stays in the
/// chat; the date line shows it as deleted. Absent on every other message, so the attribute is the only
/// state: turning the setting off keeps the marks already made.
public class MashallahDeletedMessageAttribute: MessageAttribute {
    /// When the client learned of the deletion (unix time).
    public let date: Int32

    public init(date: Int32) {
        self.date = date
    }

    required public init(decoder: PostboxDecoder) {
        self.date = decoder.decodeInt32ForKey("d", orElse: 0)
    }

    public func encode(_ encoder: PostboxEncoder) {
        encoder.encodeInt32(self.date, forKey: "d")
    }
}
