import Foundation
import Postbox

public extension EngineMessage {
    /// The facts of a message as plain text, for the "Message details" row (AyuGram's message details).
    var mashallahDetailsText: String {
        let message = self._asMessage()
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .medium
        func date(_ value: Int32) -> String {
            return formatter.string(from: Date(timeIntervalSince1970: TimeInterval(value)))
        }
        var lines: [String] = []
        lines.append("Message ID: \(message.id.id)")
        lines.append("Chat ID: \(message.id.peerId.id._internalGetInt64Value())")
        if let author = message.author {
            lines.append("Sender ID: \(author.id.id._internalGetInt64Value())")
        }
        lines.append("Sent: \(date(message.timestamp))")
        if let edited = message.editedTime {
            lines.append("Edited: \(date(edited))")
        }
        if let threadId = message.threadId {
            lines.append("Thread ID: \(threadId)")
        }
        if let forwardInfo = message.forwardInfo {
            lines.append("Forwarded: \(date(forwardInfo.date))")
        }
        for attribute in message.attributes {
            if let attribute = attribute as? ViewCountMessageAttribute {
                lines.append("Views: \(attribute.count)")
            } else if let attribute = attribute as? ForwardCountMessageAttribute {
                lines.append("Forwards: \(attribute.count)")
            }
        }
        if !message.media.isEmpty {
            lines.append("Media: " + message.media.map({ String(describing: type(of: $0)) }).joined(separator: ", "))
        }
        if message.attributes.contains(where: { $0 is MashallahDeletedMessageAttribute }) {
            lines.append("Deleted on the server")
        }
        return lines.joined(separator: "\n")
    }
}
