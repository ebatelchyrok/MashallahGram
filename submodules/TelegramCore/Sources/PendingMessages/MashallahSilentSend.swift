import Foundation
import Postbox
import MashallahGates

/// Ghost mode's "send without sound": every message sent while ghost mode and its silent-send option are on
/// carries the muted notification flag, as if the sender had held the send button. A message that already has
/// a `NotificationInfoMessageAttribute` is left as it is. Flag off: `messages` is returned unchanged.
func mashallahSilentIfGhost(_ messages: [EnqueueMessage]) -> [EnqueueMessage] {
    guard MashallahFeatureGates.ghostSilentSend else {
        return messages
    }
    return messages.map { message in
        switch message {
        case let .message(text, attributes, inlineStickers, mediaReference, threadId, replyToMessageId, replyToStoryId, localGroupingKey, correlationId, bubbleUpEmojiOrStickersets):
            if attributes.contains(where: { $0 is NotificationInfoMessageAttribute }) {
                return message
            }
            return .message(text: text, attributes: attributes + [NotificationInfoMessageAttribute(flags: .muted)], inlineStickers: inlineStickers, mediaReference: mediaReference, threadId: threadId, replyToMessageId: replyToMessageId, replyToStoryId: replyToStoryId, localGroupingKey: localGroupingKey, correlationId: correlationId, bubbleUpEmojiOrStickersets: bubbleUpEmojiOrStickersets)
        case let .forward(source, threadId, grouping, attributes, correlationId):
            if attributes.contains(where: { $0 is NotificationInfoMessageAttribute }) {
                return message
            }
            return .forward(source: source, threadId: threadId, grouping: grouping, attributes: attributes + [NotificationInfoMessageAttribute(flags: .muted)], correlationId: correlationId)
        }
    }
}
