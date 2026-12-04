# MashallahGram: Material 3 (SAM-13)

Ориентир — спека Google M3, не Materialgram. Acceptance: смена seed
перекрашивает весь клиент без правок компонентов. Точка перекраски одна —
`makePresentationTheme`, seed→tonal-деривации в репо сейчас нет.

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
- Свитчи/слайдеры/segmented: `ItemListSwitchItem.swift` через
  `list.itemSwitchColors`.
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
