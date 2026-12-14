import Foundation
import SwiftSignalKit
import TelegramCore
import TelegramUIPreferences
import TelegramPresentationData
import MashallahGates
import AccountContext

/// Channel reader mode: a broadcast channel is shown in the bubble-free mode (flat, full-width posts) when
/// MashallahGram ▸ "Channel reader mode" is on. It rides the same path as `chatForcesBubbleFreeMode`
/// (`ChatLookInputs.forcesBubbleFreeMode`), so the theme, wallpaper and corners come from one rule.
///
/// Adds the reader decision to the chat's theme-settings signal: `(themeSettings, m3)` becomes
/// `(themeSettings, m3, readerActive)`. Off by default; any non-channel chat is always `false`.
func mashallahWithChannelReader<T, U>(context: AccountContext, chatLocation: ChatLocation) -> (Signal<(T, U), NoError>) -> Signal<(T, U, Bool), NoError> {
    let isBroadcast: Signal<Bool, NoError>
    if let peerId = chatLocation.peerId, peerId.namespace == Namespaces.Peer.CloudChannel {
        isBroadcast = context.engine.data.subscribe(TelegramEngine.EngineData.Item.Peer.Peer(id: peerId))
        |> map { peer -> Bool in
            if case let .channel(channel)? = peer, case .broadcast = channel.info {
                return true
            }
            return false
        }
        |> distinctUntilChanged
    } else {
        isBroadcast = .single(false)
    }
    let enabled: Signal<Bool, NoError> = context.sharedContext.accountManager.sharedData(keys: [ApplicationSpecificSharedDataKeys.experimentalUISettings])
    |> map { sharedData -> Bool in
        let settings: ExperimentalUISettings = sharedData.entries[ApplicationSpecificSharedDataKeys.experimentalUISettings]?.get(ExperimentalUISettings.self) ?? ExperimentalUISettings.defaultSettings
        return settings.mashallah?.channelReader ?? false
    }
    |> distinctUntilChanged
    let active = combineLatest(queue: Queue.mainQueue(), enabled, isBroadcast)
    |> map { enabled, isBroadcast in
        return enabled && isBroadcast
    }
    |> distinctUntilChanged
    return { base in
        return combineLatest(queue: Queue.mainQueue(), base, active)
        |> map { base, active in
            return (base.0, base.1, active)
        }
    }
}
