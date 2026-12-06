# MashallahGram: Material 3 (SAM-13)

Ориентир — спека Google M3, не Materialgram. Acceptance: смена seed
перекрашивает весь клиент без правок компонентов. Точка перекраски одна —
`makePresentationTheme`, seed→tonal-деривация — движком `submodules/MashallahM3` (см. «Реализовано»).

## Слой темизации (факты из кода)

- `TelegramPresentationData/.../MakePresentationTheme.swift:128`
  `makePresentationTheme(mediaBox:themeReference:)` — единственная точка:
  builtin → `makeDefault*` + `customize*`, `.attheme` парсится затем `customize*`.
- `PresentationTheme.swift:1576` — класс ТОЛЬКО цветов
  (intro/passcode/root/list/chatList/chat/sheets/menus), полей шрифтов нет.
- Дневная палитра фиксированная: `DefaultDayPresentationTheme.swift:58`
  перекрашивается из `accentColor`/`bubbleColors`/wallpaper.
- Ночь — чистый чёрный `0x000000` (`DefaultDarkPresentationTheme.swift:396`),
  AMOLED-black реализуем; тонированная ночь — сине-серые базы.
- `TelegramUIPreferences/.../PresentationThemeSettings.swift:399`
  `PresentationThemeBaseColor` (14 кейсов, вкл. `.black`):
  `.black` + `colorWallpaper=nil` = plain-black путь M3.
- `PresentationData.swift:427` `initialPresentationData` — все записи идут
  через `makePresentationTheme`, затем обёртка theme+fonts+corners+reduceMotion.
- `ExperimentalSettings.swift:5` — пустая структура, для темизации НЕ гейт.

## Токены

- Type scale один: `ComponentsThemes.swift:21` `baseDisplaySize`
  14/15/16/17/19/23/26 (`PresentationFontSize`, 7 кейсов).
- Семейства централизованы: `Display/Source/Font.swift` `Font.Design`
  (regular/serif/monospace/round/camera), но размеры захардкожены по местам
  (SearchBar 17pt).
- Радиусы: `PresentationData.swift:68` `PresentationChatBubbleCorners`
  (main/auxiliary/merge) — остальной `cornerDiameter` захардкожен по нодам.
- Motion централизован: `ContainedViewLayoutTransition.swift`
  `TransitionCurve` (linear/ease/spring/customSpring/bezier + slide),
  `reduceMotion` гасит.

## Компоненты (карта рестайла)

- Поиск: `SearchBarNode.swift:838` `SearchBarStyle` — modern/glass уже
  pill (`cornerDiameter/2`, 17pt), legacy — rounded-rect 14pt.
- FAB в списке чатов отсутствует: `ChatListController.swift:442` compose —
  иконка навигации. FAB — новый элемент.
- Диалоги/sheets: `Display/Source/ActionSheetController.swift`
  (`ActionSheetControllerTheme(presentationData)`) — рестайл здесь.
- Свитчи: закрыты без кода — `SwitchNode` это нативный UISwitch (pill из коробки),
  цвета `frame/content/handle` идут из `list.itemSwitchColors` у всех владельцев,
  т.е. через seed-деривацию; точные метрики M3 — отступление 4 в чеклисте.
  Слайдеры (`sliderView` + `itemAccentColor`, кастомная геометрия) —
  только с симулятором; segmented приземлён (`SegmentedControlNode.swift`,
  пресс — `SegmentedControlTheme.pressOverlayColor`).
- Иконки: `BundleIconComponent.swift` — ассеты по имени+tint, Material
  Symbols не подключены. Открыто: путь каталога `.xcassets` для маппинга.
- Press: `Display/Source/HighlightableButton.swift:16` — alpha 0.4↔1.0,
  M3-ripple/state-layer отсутствует (новый компонент).
- Чат (последняя очередь, кастомный AsyncDisplayKit):
  `ChatMessageBubbleItemNode` (+ItemImpl/View/Common) — бабблы (тело ноды
  existence-verified, layout не читан),
  `ChatTextInputPanelNode` (+`ChatInputPanelNode`) — панель ввода,
  `GalleryController.swift` (+Node, ItemNode) — медиавьювер.
- Списки: `SettingsRows.swift` (12 секций) — поверхность M3-списков.

## План (порядок)

1. M3-токены: seed→tonal палитра (порт material-color-utilities, Swift) →
   маппинг на `PresentationTheme` через `makePresentationTheme`.
2. Dynamic color: seed вручную/из фото (обоев iOS нет).
3. Компоненты по карте выше, чат — последним.
4. Плотность (слайдер power-user) + true AMOLED после базы.

## Реализовано (движок, флаг OFF)

- `submodules/MashallahM3` (зависимости: только Foundation):
  `MashallahHct.swift` (CAM16 + HCT-солвер + TonalPalette, clean-room;
  верифицирован в `m3hct.py` по векторам upstream — ALL OK, палитра синего
  пиксель-в-пиксель кроме 3 тонов ±1 LSB),
  `MashallahScheme.swift` (TonalSpot 36/16/+60·24/6/8 + Expressive,
  роли 2021, fixed-цвета, `m3Scheme(seed:dark:expressive:)`),
  `MashallahExpressive.swift` (shape-шкала, state-слои, motion, FAB, type).
  Host-тест `MashallahM3Tests` (векторы + якоря сида 6750A4 + контраст ≥3:1);
  запустить на первой зелёной сборке.
- Хук: `ExperimentalUISettings.m3EnabledOverride?/m3SeedArgb?/m3Expressive?`
  (опциональные — старые настройки декодятся; decode+encode починены, ключи
  переживают рестарт), `m3OverrideFromExperimentalSettings`
  + `applyMashallahM3` в `MakePresentationTheme.swift` (реюз
  accent/bubble-механики `.attheme`), проводка в `PresentationData.swift:427`
  (initial), в живом `updatedPresentationData` (подписка на experimental-настройки
  + `m3:`) и в bubbleless-пути (`makeBubblelessPresentationTheme(m3:)`).
  По умолчанию OFF — попиксельно текущее поведение.
- Достижимость (SAM-54): ряды `m3Enabled`/`m3Seed` в experiments-секции
  `DebugController` (switch + disclosure с 4 пресетами сида, stableId 124/125,
  только штатные символы файла — BUILD не тронут). Без них M3 нечем включить;
  смена сида/тумблера перекрашивает живьём, рестарт не нужен.
- Выбор спеки: 2021 TonalSpot как baseline (гугловский дефолт);
  2025-вариант (другие хромы) — осознанно не взят, зафиксировать при ревью.
- SAM-54: Expressive — дефолт включённого M3 (`m3Expressive ?? true`,
  обязателен, не опция). Чеклист покрытия — `docs/fork/material3-expressive-checklist.md`.

## Компоненты: привязки токенов (sheets в коде, верификация — симулятор)

- FAB чат-листа (Expressive hero-moment): приземлён в
  `ChatListUI/.../ChatListController.swift` (`updateM3Fab`,
  `HighlightableButton`-узел, действие `composePressed()`; nav-кнопка compose
  скрыта гейтом `m3Active` и в `:442`, и в живом `updateChatList` —
  дубликата нет). Medium 48 (`M3Fab.mediumSize`), контейнер `primaryContainer`
  (fills[0] через `M3RecolorInputs`), форма 16 (`M3Fab.containerShape`), тень
  M3-elevation, пресс — `M3StateLayer.pressed`, accessibility; отступ —
  safe + intrinsic (таб-бар не перекрывает). Крайние состояния (редактирование,
  поиск, превью) прячут compose и в stock — паритет. Покадровая проверка —
  симулятор/CI (AGENTS.md).
- Sheets: сделано в коде — `ActionSheetControllerTheme.groupCornerRadius`
  (`M3Shape.extraLarge` = 28 при `PresentationTheme.m3Active`, иначе stock 16),
  маппинг в `ComponentsThemes.swift`, применение в `ActionSheetItemGroupNode`
  (clip + dim-радиус). Диалоги: сделано в коде —
  `AlertControllerTheme.containerCornerRadius` (28 при `m3Active`, иначе stock 14),
  маппинг в `ComponentsThemes.swift`, применение в `AlertControllerNode`
  (container + оба dim-радиуса + `updateTheme`). Меню: сделано в коде —
  `PresentationThemeContextMenu.containerCornerRadius` (4 при M3, иначе stock 14),
  запекается в `applyMashallahM3`, применение в `ContextActionsContainerNode`
  (init + `updateTheme`), без новых импортов/зависимостей;
- Ripple: сделано в коде — alpha-пресс заменён на `M3StateLayer.pressed`
  (0.10) в `HighlightableButton`/`HighlightableButtonNode`
  (оверлей синхронизируется в `layoutSubviews`/`layout`, радиус — от формы;
  `didSet` обновляет видимый оверлей) и в `NavigationButtonComponent.View`
  (радиус — от формы кнопки, иначе пилюля); тот же токен — в segmented
  (`SegmentedControlTheme.pressOverlayColor`) и кнопке пустого состояния
  чат-листа. Покадровая проверка — симулятор/CI.
- Motion: длительности/кривые из `M3MotionDuration`/`M3Easing`,
  спринги `M3Spring` для hero-переходов; `reduceMotion` уже гасит анимации.
- Всё это — код за гейтом `m3Active`; визуал — только записанными кадрами
  (AGENTS.md: анимации судят по записи симулятора, не по билду) из CI/сима
  после пуша. `[x]` в чеклисте = код приземлён, кадры — pending CI/сим.
