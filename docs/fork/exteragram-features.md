# MashallahGram: фичи ExteraGram (SAM-15)

Дизайн-уровень, код не тронут. Все пункты — отдельные sub-issues со своим
флагом (`extera*`, дом — `ExperimentalSettings.swift`-стиль).

## Пересылка

- Состояние: `AccountContext/.../ChatController.swift`
  `ChatInterfaceForwardOptionsState` (Codable `hideNames`/`hideCaptions`,
  ключи `hn`/`hc`) — расширить под Extera-режимы.
- Воронка: `TelegramUI/Sources/ChatControllerForwardMessages.swift`
  `forwardMessages(messages:options:)` — peer picker,
  `ForwardOptionsMessageAttribute`, `enqueueMessages`; Extera-тогглы сюда.
- Шит опций: `Chat/ChatMessageActionOptions.swift chatForwardOptions`
  (показать/скрыть отправителя и подпись, смена получателя) — добавить ряды.
- Путь отправки: `TelegramCore/.../PendingMessages/StandaloneSendMessage.swift`
  `StandaloneMessage.ForwardOptions`; персистентный атрибут —
  `SyncCore/SyncCore_ForwardHideSendersNamesMessageAttribute.swift`.
- Подпись: `PeerSelectionControllerNode.swift textInputPanelNode.sendMessage`
  (`forwardOptionsState` в multi-peer `requestSend`) — правка подписи здесь.
- Флаги: `exteraForwardQuote`, `exteraForwardSheet`, `exteraForwardHideSender`,
  `exteraForwardSendMode`, `exteraForwardAttrV2`, `exteraForwardCaption`.

## Переводчик

- Меню: `ChatInterfaceStateContextMenus.swift` (Translate-экшен, гейт
  `canTranslateText` → `translateRichMessage` / `.translate`).
- Экран: `Chat/ChatControllerOpenTranslateScreen.swift openTranslateScreen`
  (роутинг в `TextProcessingScreen` или системный шит iOS 18).
- Движок: `TranslateUI/.../TranslateScreen.swift presentTranslateScreen`
  (`TranslationConfiguration.manual` — хук кастомного провайдера).
- API: `TelegramEngine/Messages/Translate.swift _internal_translateMessages`
  (`messages.translateText`/`translateRichMessage`); кэш —
  `SyncCore_TranslationMessageAttribute.swift` (текст+entities+instantPage
  по `toLang`).
- Авто: `TranslateUI/.../ChatTranslation.swift`
  `updateChatTranslationStateInteractively` (per-peer/thread выбор + флаг
  `AutoTranslateEnabled`); дефолты — `TranslationSettings.swift`
  (`showTranslate`/`translateChats`/`ignoredLanguages`/`translateToLanguage`).
- Флаги: `exteraTranslatorMenu`, `exteraTranslatorSheet`,
  `exteraTranslatorEngine`, `exteraAutoTranslate`,
  `exteraTranslationCache`, `exteraAutoTranslatePerChat`,
  `exteraTranslateDefaults`.

## Фильтры

- Сторис-строка: `StoryPeerListComponent.swift` (collapse/upload progress —
  хук скрытия), `ChatListUI/.../ChatListNodeEntries.swift` (маппинг
  `storyState` из `storyStats` — хук фильтра).
- Спонсорка: `TelegramEngine/Messages/AdMessages.swift`
  (`AdMessagesHistoryContextImpl`: cache/fetch/markAsSeen/markAction —
  хук подавления), `SponsoredMessageEntry.swift` (фильтр в `toMessage`),
  `Peers/ChannelAds.swift` (`adsRestricted` per-channel +
  `toggleSponsoredMessages`), `AdUI/.../AdInfoScreen.swift` (скрыть вход).
- Premium-апселлы: `PremiumUI/.../PremiumIntroScreen.swift` (`PremiumSource`,
  кейсы `.reactions`/`.ads`/`.settings` — гейт),
  `ChatMessageActionOptions.swift maybePresentForwardRichTextPremiumToast`
  (подавляемый тост).
- Реакции/контент: `SettingsUI/.../ReactionNotificationSettingsController.swift`,
  `PeerInfoUI/.../PeerAllowedReactionListController.swift`
  (per-chat `.all`/`.limited`/`.empty`),
  `Peers/ChangePeerNotificationSettings.swift resolvedAreStoriesMuted`,
  `Peers/NotificationExceptionsList.swift` (per-chat исключения + stories).
- Флаги: единый латч `exteraForward` / `exteraTranslator` / `exteraFilters`
  (`MashallahGates`; тумблеры `Mashallah: Extera ...` в Debug-настройках).

## Реализовано (флаги OFF, сборка не проверена — нужен симулятор)

- SAM-15.1: опциональные поля `hideSender`/`sendWithoutQuote`/`editedCaption`
  в `ChatInterfaceForwardOptionsState`, `ForwardOptions` и атрибуте
  (Codable-ключи `ex*`, stock-пейлоады байт-в-байт); 2 gated-ряда в шите;
  caption-override через `gatedEditedCaption`.
- SAM-15.2: Extera-ряд в контекстном меню, обход Apple-sheet в
  `TranslateScreen` (manual-ветка = точка провайдера), per-chat авто
  (`exteraTranslationAutoChoiceKey` + `ItemCache`, collection 16).
- SAM-15.3: сторис-строка (`ChatListNodeEntries.storyState`), спонсорка
  (`AdMessages` display-точка). AdInfoScreen, тосты, per-chat фильтры —
  фаза 2.
