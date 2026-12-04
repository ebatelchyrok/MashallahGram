# MashallahGram: пуши через Bark + Cloudflare Workers (SAM-10)

Статус: spike, вердикт — REALIZUEMO. Нативного APNs у форка нет и не будет
(нужен платный Apple Developer + сертификат на стороне Telegram), поэтому
цепочка: Telegram → Worker (`*.workers.dev`, свой домен не нужен) →
Bark → APNs Bark-клиента → тап открывает форк диплинком.

## Что уже есть в коде (проверено)

- `account.registerDevice` принимает `token_type:int` (`TelegramApi/swift_scheme.tl:2508`).
  Сегодня в `RegisterNotificationToken.swift` маппятся только типы 1 (.aps)
  и 9 (.voip) — веток 4/10 нет, их добавляет форк.
- Регистрация идёт через `SharedAccountContext.swift` (`registerNotificationToken`,
  active = `.aps(encrypt:true)` + `.voip`).
- Формат APNs-блоба (`NotificationService.swift:871`, `Account.swift:1125`,
  парсинг `:1060-1310`): поля `msg_id`, `from_id`/`chat_id`/`channel_id`,
  `loc-key`, `aps.alert`, `attachb64`. Это ориентир того, что ждать и от
  Web Push payload.
- Тап: `AppDelegate.swift:3263` (`userInfo` → `openUrlWhenReady` /
  `openChatWhenReady`), URL-схемы `telegram`, `tg`, `$(APP_SPECIFIC_URL_SCHEME)`,
  `ton` (`Info.plist:202-216`), роутинг `AppDelegate:2719` + `SceneDelegate:69`.
- Bark API: `POST {server}/push`, JSON
  `{device_key, title, body, sound, url}`, дефолт `https://api.day.app`.

## Схема форка

1. Форк расширяет `NotificationTokenType` вариантом `.webPush(endpoint, p256dh, auth)`
   и маппит его в `token_type=10`; fallback `.simplePush(endpoint)` → `token_type=4`.
2. `endpoint=https://<worker>.workers.dev/push?acct=<id>`; `appSandbox` — под
   bundle id форка.
3. Worker: Web Push POST → расшифровка `aes128gcm` (RFC 8291: ECDH P-256 +
   auth → HKDF-SHA256 → AES-128-GCM, см. `workers/push-relay/worker.js`) →
   Bark POST. Simple Push (пустой POST / `GET ?v=<n>`) — без расшифровки,
   generic «New message».
4. Тап: Bark `url=tg://openmessage?user_id=<from_id>&message_id=<msg_id>`
   (для каналов — `tg://resolve?...` по `chat_id`).

## Ограничения (зафиксировать)

- Иконка и звук — от Bark-клиента, не форка. Reply из уведомления нет.
- Звонки через эту схему не доставляются (PushKit недоступен без APNs).
- Зашифрованная `.aps`-ветка требует `masterNotificationsKey` в секретах.

## Чеклист живой проверки (нужно устройство владельца)

- [ ] token_type=10 регистрируется с форка, Worker получает POST.
- [ ] Расшифрованный payload содержит текст/отправителя (а не только `loc-key`).
- [ ] token_type=4 fallback приходит как `version=...`.
- [ ] Тап по Bark-уведомлению открывает нужный чат в форке.
