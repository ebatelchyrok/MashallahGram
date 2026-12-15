import Foundation
import UIKit
import Display
import TelegramCore
import AccountContext
import PresentationDataUtils
import TelegramPresentationData
import MashallahGates

/// "Message details" row (AyuGram): ids, dates, counters and media kinds of one message in an alert.
func mashallahMessageDetailsEnabled() -> Bool {
    return MashallahFeatureGates.option(.messageDetails)
}

func mashallahPresentMessageDetails(context: AccountContext, message: EngineMessage, present: @escaping (ViewController) -> Void) {
    let presentationData = context.sharedContext.currentPresentationData.with { $0 }
    let controller = textAlertController(
        context: context,
        title: "Message details",
        text: message.mashallahDetailsText,
        actions: [
            TextAlertAction(type: .defaultAction, title: presentationData.strings.Common_Done, action: {})
        ],
        actionLayout: .vertical
    )
    present(controller)
}
