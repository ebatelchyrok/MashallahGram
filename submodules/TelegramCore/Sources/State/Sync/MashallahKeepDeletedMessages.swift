import Foundation
import Postbox
import MashallahGates

/// "Keep deleted messages" (AyuGram's anti-recall). Server deletions that reach the state replay do not remove
/// a stored cloud message while the flag is on: the message is marked with `MashallahDeletedMessageAttribute`
/// and stays. Secret-chat, scheduled, quick-reply and other non-cloud namespaces always delete (a secret chat's
/// deletion is a privacy promise). Local deletions by the user never come through here.
///
/// Returns the ids that must still be deleted; with the flag off that is `ids` unchanged.
func mashallahKeepDeletedMessages(transaction: Transaction, ids: [MessageId]) -> [MessageId] {
    guard MashallahFeatureGates.antiDelete else {
        return ids
    }
    let now = Int32(Date().timeIntervalSince1970)
    var remaining: [MessageId] = []
    for id in ids {
        guard id.namespace == Namespaces.Message.Cloud, transaction.getMessage(id) != nil else {
            remaining.append(id)
            continue
        }
        transaction.updateMessage(id, update: { currentMessage in
            if currentMessage.attributes.contains(where: { $0 is MashallahDeletedMessageAttribute }) {
                return .skip
            }
            let storeForwardInfo = currentMessage.forwardInfo.flatMap(StoreMessageForwardInfo.init)
            var attributes = currentMessage.attributes
            attributes.append(MashallahDeletedMessageAttribute(date: now))
            return .update(StoreMessage(id: currentMessage.id, customStableId: nil, globallyUniqueId: currentMessage.globallyUniqueId, groupingKey: currentMessage.groupingKey, threadId: currentMessage.threadId, timestamp: currentMessage.timestamp, flags: StoreMessageFlags(currentMessage.flags), tags: currentMessage.tags, globalTags: currentMessage.globalTags, localTags: currentMessage.localTags, forwardInfo: storeForwardInfo, authorId: currentMessage.author?.id, text: currentMessage.text, attributes: attributes, media: currentMessage.media))
        })
    }
    return remaining
}

/// The same for the ids `updateDeleteMessages` carries, which name no peer. Every id that resolves to a stored
/// cloud message is kept; the rest stay in the list for the usual deletion and its counter bookkeeping.
func mashallahKeepDeletedMessages(transaction: Transaction, globalIds: [Int32]) -> [Int32] {
    guard MashallahFeatureGates.antiDelete else {
        return globalIds
    }
    var remaining: [Int32] = []
    for globalId in globalIds {
        let resolved = transaction.messageIdsForGlobalIds([globalId])
        if resolved.isEmpty {
            remaining.append(globalId)
            continue
        }
        let stillDeleted = mashallahKeepDeletedMessages(transaction: transaction, ids: resolved)
        if !stillDeleted.isEmpty {
            remaining.append(globalId)
        }
    }
    return remaining
}
