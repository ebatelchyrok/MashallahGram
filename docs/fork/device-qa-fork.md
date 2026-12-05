# Device-QA: форк-сборка (fork bundle + CloudKit-фикс)

Чеклист ручной проверки device-IPA из `SAM22-release` начиная с `fb14d89a81`.
Прогон CI этого не покрывает: подпись самоподписанная, установка только
сайдлоадом. Отмечать по факту на устройстве, не по памяти.

## 0. Какой билд проверяется

- Релиз `device-YYYYMMDD-<sha>`; sha обязан совпадать с master
  (`git log origin/master --oneline -1`).
- Ожидаемо: `CFBundleIdentifier = com.ebatelchyrok.mashallahgram`,
  `CFBundleShortVersionString = 13.5`.
- DSYMs-ассет релиза — заглушка (~162 байта), символов нет:
  краш-логи разбирать несимволицированными, искать по адресам
  `TelegramCoreFramework` + `CloudDataPrefixContext` / `fetchRawData`.

## 1. Side-by-side установка

- [ ] Стоковый Telegram установлен и залогинен; установка форка его
      не трогает (другой bundle id → другой `group.<id>`, другой keychain).
- [ ] Форк стартует с чистой базой (ресинк) и требует повторный логин —
      это норма, не баг (см. `docs/fork/bundle-signing.md`).
- [ ] Иконка — чёрный minimal-вариант, имя — MashallahGram.

## 2. Краш на сплэше (CloudKit-фикс `281ce72c8e`)

Исходный дефект: `EXC_BREAKPOINT`/`SIGTRAP` внутри Apple CloudKit в
`fetchRawData` (emergency-DC fetch), доходит только на переподписанных
билдах, где iCloud недоступен. Фикс (`canUseCloudKit` в
`submodules/CloudData/Sources/CloudData.swift`) пропускает fetch, когда
`FileManager.url(forUbiquityContainerIdentifier:) == nil` (нет entitlement
или нет аккаунта); симулятор не тронут. Проверка только по
`ubiquityIdentityToken` НЕДОСТАТОЧНА — билд 37986 падал с ней (токен
отвечает «есть ли аккаунт», а не «есть ли entitlement у процесса»).

- [ ] SideStore (переподпись пользовательским профилем): доход до экрана
      ввода номера, без мгновенного падения на сплэше.
- [ ] LiveContainer (если используется): приложение открывается,
      падения в `CKContainer.default()` нет.
- [ ] TrollStore (оригинальная подпись, entitlement из профиля сборки
      на месте): сплэш проходится; отсутствие emergency-DC данных —
      допустимо (трактуется как обычный неуспешный fetch).
- [ ] При любом падении — снять краш-лог и сверить точку: фикс закрывает
      только трэп в CloudKit на старте, остальное — отдельные дефекты.

## 3. Различимость в краш-аналитике

- [ ] В логе `bundleID = com.ebatelchyrok.mashallahgram`
      (у переподписанного SideStore — с суффиксом команды, префикс форка
      сохраняется) — форк находится поиском по своему bundle id.
- [ ] Файлы крашей называются `MashallahGram-*.ips`, `procName =
      MashallahGram` (executable форк-лейна переименован; стоковые
      `Telegram-*.ips` больше не смешиваются). Расширения (Share, Widget…)
      сохранили свои имена — их краши различать по bundle id.

## 4. Решения форка (регрессия)

- [ ] Лимит аккаунтов: доступно 100/100, без ограничений.
- [ ] Push: Bark-воркер (SAM-10/20/21), не APNs — пуши от Apple не ждать.

## 5. Что НЕ проверяется здесь

- SAM-24/25/26 и бэклог — scope будущих работ.
- Точность emergency-DC данных при рабочем CloudKit — отдельный вопрос
  (попутное наблюдение: `resultData.count = 256` в `CloudData.swift`
  усекает/добивает данные до 256 байт; код апстрима, не трогать без
  device-доказательств).
