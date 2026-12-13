# MashallahGram: быстрые пуши и режимы уведомлений (SAM-20/21)

Клиентских правок пока нет (нужна зелёная сборка + живое устройство).
Клиентский патч-лист ниже — план; Worker в `../workers/push-relay/worker.js`
уже реализует /admin-протокол и level-маппинг (прототип, сверен со спекой
SAM-21: тесты 6/6 были в отдельном архиве, не в этом репо).

## Клиентский патч-лист (план, код не тронут)

1. `RegisterNotificationToken.swift:7-19` (`NotificationTokenType`):
   добавить `.webPush(endpoint, p256dh, auth)` → 10,
   `.simplePush(endpoint)` → 4. Сегодня маппятся только 1 (.aps) и 9 (.voip).
2. `_internal_registerNotificationToken` (L25-44): `masterNotificationsKey`
   только для aps-encrypt/voip — webPush шлёт пустой secret,
   `appSandbox` под bundle id форка.
3. `SharedAccountContext.swift:1941-47,2020,2030`: третья ветка регистрации
   `https://<worker>.workers.dev/push?acct=<id>` под флагом, рядом с `.aps`.
4. Настройки: `SettingsRows.swift` — кейс `pushMode` + `SettingsFacts`;
   ряд в `PeerInfoSettingsItems.swift` (advanced, паттерн disclosure id 0):
   текущий режим + окно расписания; редактор — переиспользовать экраны
   выбора времени/таймзоны.
5. Исключения по чатам (`alwaysFast`/`alwaysNormal`): паттерн
   `ChatTranslation.swift:169-205` (`chatTranslationPeerChoiceKey` +
   `ItemCache`), новая collection id
   (`TelegramUIPreferences/.../PostboxKeys.swift`, прецедент
   `translationState=10`).
6. Глобалка режим+расписание: `TranslationSettings.swift:62-74`
   (`updateInteractively`, shared-data read/write).
7. `ADMIN_TOKEN`: новый Keychain-item по образцу
   `Account.swift:1066-1115` (`masterNotificationsKey`, 256B postbox-entry)
   + группа `BuildConfig.m:222-300`; 401 → ряд «ввести токен заново».
   Токен — никогда в логи и снепшоты Bazel.
8. Логирование: метки `Logger.shared` на register-ack и tap-to-open.
9. Тап: цель — `AppDelegate.swift:3126,3209` (`openChatWhenReady`),
   Bark `url` — `tg://`-ссылка. Открыто: тела `AppDelegate:2719` /
   `SceneDelegate:69`; кейса `openmessage` в `UrlHandling` нет.

## Worker (готово в прототипе)

- `/admin/*` за `Bearer ADMIN_TOKEN` (401 без него); конфиг в KV `CONFIG`
  (fallback `CONFIG_JSON`): `{mode, ttlMinutes/timezone, schedule[],
  exceptions{alwaysFast, alwaysNormal}}`.
- Резолюция на каждый пуш: исключение чата → override → расписание
  (таймзона конфига, интервалы через полночь, дни 0=Вс..6=Сб) → базовый.
- fast → Bark `level=timeSensitive`, normal → `level=active`; смена режима
  со следующего пуша, перерегистрация не нужна.
- Дедуп двойной регистрации (10+4): KV `seen:<acct>:<id>` TTL 300 с.
- Харднинг прототипа: `POST /admin/*` валидирует конфиг (400 на мусоре,
  JSON под try/catch), ttl-override переживает `POST /admin/config`,
  auth — constant-time compare; Bark non-2xx → 502 (sender retry);
  без `BARK_SERVER`/`BARK_KEY` — явный 500 с логом; decrypt-fallback
  логирует причину.
- Не решено: источник таймзоны (worker-поле vs устройство), UX выдачи/
  ротации ADMIN_TOKEN.

## Замер (план, устройство владельца)

Worker логирует `receipt_ts` + Bark-ack на пуш; клиент — тап и landed.
Серия 50 сообщений в фоне: чередование режимов, флип расписания, 2 чата-
исключения; p50/p95 `receipt→ack` и `tap→landed`; цель — p95 receipt→ack
< 1 c. Отдельно сравнить `api.day.app` vs self-hosted bark-server.
