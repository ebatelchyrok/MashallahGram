import Foundation
import UIKit
import Display
import Postbox
import TelegramCore
import AccountContext
import PresentationDataUtils
import TelegramPresentationData
import MashallahGates

/// "Keep edit history": the context-menu row's visibility and the sheet that lists a message's earlier texts.
func mashallahMessageHasEditHistory(_ message: Message) -> Bool {
    return MashallahFeatureGates.antiEdit && !message.mashallahEditHistory.isEmpty
}

func mashallahPresentEditHistory(context: AccountContext, message: Message, present: @escaping (ViewController) -> Void) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    let formatter = DateFormatter()
    formatter.dateStyle = .short
    formatter.timeStyle = .medium
    var lines: [String] = []
    for version in message.mashallahEditHistory.reversed() {
        let date = Date(timeIntervalSince1970: TimeInterval(version.date))
        lines.append("\(formatter.string(from: date))\n\(version.text.isEmpty ? "(no text)" : version.text)")
    }
    let controller = textAlertController(
        context: context,
        title: "Edit history",
        text: lines.joined(separator: "\n\n"),
        actions: [
            TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_Done, action: {})
        ],
        actionLayout: .vertical
    )
    present(controller)
}
