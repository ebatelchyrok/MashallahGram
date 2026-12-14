import Foundation
import Postbox
import MashallahGates

/// "Keep edit history" (AyuGram's message history). When a server edit changes a stored message's text, the
/// previous text joins the message's `MashallahEditHistoryAttribute` (at most `maxVersions`, newest kept).
/// Flag off: `updated` is returned unchanged.
func mashallahMergedEditHistory(previous: Message, updated: StoreMessage) -> StoreMessage {
    guard MashallahFeatureGates.antiEdit, previous.text != updated.text else {
        return updated
    }
    var versions: [MashallahEditHistoryAttribute.Version] = []
    for attribute in previous.attributes {
        if let attribute = attribute as? MashallahEditHistoryAttribute {
            versions = attribute.versions
        }
    }
    let previousDate = previous.attributes.compactMap({ ($0 as? EditedMessageAttribute)?.date }).first ?? previous.timestamp
    versions.append(MashallahEditHistoryAttribute.Version(text: previous.text, date: previousDate))
    if versions.count > MashallahEditHistoryAttribute.maxVersions {
        versions.removeFirst(versions.count - MashallahEditHistoryAttribute.maxVersions)
    }
    var attributes = updated.attributes.filter({ !($0 is MashallahEditHistoryAttribute) })
    attributes.append(MashallahEditHistoryAttribute(versions: versions))
    return updated.withUpdatedAttributes(attributes)
}
