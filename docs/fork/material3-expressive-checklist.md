# SAM-54: чеклист M3 Expressive — весь клиент (ведётся по нему отчётность)

Легенда: `[x]` — код за гейтом `m3Active` (токены/контраст — хост-тестами
где применимо) · `[ ]` — следующий шаг, нужен симулятор.
`[x]` означает «код приземлён», а не «вид верифицирован»: визуал каждой
строки независимо подтверждается записанными кадрами (AGENTS.md) — пока
кадров нет, строка помечена суффиксом `кадры — CI/сим`.
Спека: разделы m3.material.io + скилл material-design-3.
Верификация: CI после пуша + покадровая проверка на симуляторе.
Правила этого раунда запрещают локальные сборку/тесты/симулятор, поэтому
скриншоты светлой/тёмной темы и кадры по строкам ниже — открытый пункт:
снимаются из CI/симулятора после пуша, локально не снимались.

## Верификация готовности SAM-54 (открыто — блокирует приёмку, не код)

- [ ] Зелёная сборка SAM22 (CI после пуша).
- [ ] Скриншоты светлой темы (чат-лист + FAB, профиль + hero, пустые
  состояния, диалоги/шиты).
- [ ] Скриншоты тёмной темы (тот же набор).
- [ ] Покадровая проверка анимаций на симуляторе: press/morph (ячейки,
  `HighlightableButton`, morph-пресс кнопок панели ввода), motion
  компонентов (таб-бар, слайдер, хром медиавьюера, overlay-переходы
  шитов/диалогов), wavy-индикатор (чат-лист, `ItemListLoading`).
- [ ] Повторная покадровая проверка hero-кнопки профиля (иконка поверх
  hero-формы, morph-меню из видимого якоря) и FAB (цвета/иконка при живой
  смене сида, отсутствие дубля compose в nav-баре).

## Режим по умолчанию (решение владельца 2026-12-14)

M3 Expressive включён по умолчанию, в том числе на новых установках:
`m3OverrideFromExperimentalSettings` отключает его только при явном
`m3EnabledOverride == false` (nil = включено). Debug- и MashallahGram-экран
показывают тумблер как «вкл» при nil. Старые блобы с сохранённым `false`
остаются выключенными (пользователь сам выключил). Все гейты `m3Active`
следуют за темой, отдельных флагов нет.

## Слой темизации (один слой, `PresentationData.swift:427` → `makePresentationTheme(m3:)`)

- [x] Dynamic color: seed → HCT → тональные палитры → роли (`MashallahM3`,
  expressive-вариант hue-shifted по гайдлайну M3 Expressive). Seed перекрашивает
  весь клиент через штатную accent/bubble-деривацию, без правок компонентов.
- [x] Expressive обязателен: `m3OverrideFromExperimentalSettings` всегда кладёт
  `expressive: true` — stored-`false` из старых блобов его не отключает
  (поле `m3Expressive` сохраняется для совместимости, но не читается).
- [x] Persistence: m3-ключи в `ExperimentalUISettings` Codable (decode+encode).
- [x] Тёмная тема: штатная тёмная база (включая чисто-чёрный AMOLED-путь) +
  M3-перекраска accent/bubble; тонированная ночь — через nightAccent-ветку.
  Контраст пар ≥ 3:1 светлая+тёмная × calm/expressive
  (`MashallahM3Tests.testSchemeContrastPairs`).
- [x] Живой путь: `updatedPresentationData` подписан на `experimentalUISettings`
  и прокидывает `m3:` — смена сида/тумблера перекрашивает без рестарта.
- [x] Гейт компонентов: `PresentationTheme.m3Active` (default false, ставит
  только `applyMashallahM3`). `withUpdated`-копии и `withModalBlocksBackground`
  наследуют `m3Active` (цвета M3-запечены — иначе shape-гейты
  отваливались бы в производных темах) и переносят `forceSync`/`starGift`
  (все 5 копий + `withModalBlocksBackground`). Флаг и радиус меню — `let`
  через init (пост-присваиваний нет, `withUpdated` радиус сохраняет).
  Пост-хок флаги захватываются из входной темы и восстанавливаются на
  результате и в `applyMashallahM3`, и в `applyMashallahM3Surfaces` (порядок
  вызовов больше не важен); `customizeDefaultDay/Dark/DarkTinted` наследуют
  `m3Active` и оба флага, `profilePaneTheme`/`profileCardTheme` — аналогично
  (цветная шапка профиля больше не сбрасывает гейт).
- [x] Bubbleless-путь (`makeBubblelessPresentationTheme` → оба вызова
  `bubblelessPresentationData`) прокидывает `m3:`; `ChatLook` (`resolveChatLook`,
  `ChatLookInputs.m3`, кэш с ключом сида) перекрашивает сидом forced
  bubble-free чаты, облачные/гифт-темы и превью сменяемой внешности —
  `makePresentationTheme(cloudTheme:dark:m3:)` / `(chatTheme:dark:m3:)`.
- [x] Поверхности под surfaceContainer-лесенкой (`applyMashallahM3Surfaces`
  в `MakePresentationTheme.swift`, светлая+тёмная, у каждой схемы свои тона):
  grouped-ячейки/модальные фоны/закреп чат-листа → `surfaceContainerLow` (тон
  10 светлая / 96 тёмная), модальные ячейки → `surfaceContainer` (тон 12/94).
  Чёрные страницы нетронуты (AMOLED-путь + паттерн M3-on-OLED: surface чёрный,
  элевация — тональными контейнерами). Порядок элевации stock (страница <
  ячейки < модалки) сохранён.
- [x] Поиск медиа-панели (`inputMediaPanel` в `applyMashallahM3Surfaces`):
  оверлеи → `onSurface`/`onSurfaceVariant` (база/выбранное/хайлайт, stock-альфы
  по темам сохранены), поле → `surfaceContainerHighest`, плейсхолдер/контрол →
  `onSurfaceVariant`, секции → `onSurfaceVariant`; чинит `EmptySearchResultsView`.
- [x] Достижимость: `m3Enabled`/`m3Seed` в experiments `DebugController`
  (stableId 124/125, хвост секции — порядок соблюдён); M3 включается тумблером,
  сид меняется живьём без рестарта.
- [x] Нейтральные темы (`.neutral`/`.neutralNight`) — в M3: серые бабблы
  пользователя сохранены (`neutralOutgoingBubbleColor` + `neutralizedOutgoingColors`,
  как собирает `makeDefaultNeutralPresentationTheme`), accent/поверхности/сепараторы
  идут от сида через day/night-деривацию с возвратом исходного `referenceTheme`.
- [ ] Осознанное отступление: полный per-role маппинг surfaceContainer-лесенки
  на сотни полей `PresentationTheme` не разведён — против правила «тонкий
  патч-слой»; поверхности идут через существующую деривацию от accent.

## Токены (`MashallahExpressive.swift`: `md.sys.*`)

- [x] Shape-шкала 0/4/8/12/16/20/28/32/48 + full; FAB 16, диалоги 28, sheets 28.
- [x] State-слои hover 0.08 / focus 0.10 / pressed 0.10 / dragged 0.16.
- [x] Motion: длительности short–extraLong, спринги default/spatial/fast/slow,
  emphasized easing (`MashallahM3Tests.testMotionTokenMath`: инверсия демпфирования,
  тиры жёсткости, порядок сеттлинга, форма кривых через независимый расчёт
  кубик-безье, структура 4×4 сетки длительностей). `reduceMotion` уже гасит анимации.
- [x] Type: display/headline/title/body/label 11–57pt по ролям; привязки —
  `m3TypePointSize(M3TypeRole)` в `EmptyStateIndicatorComponent`,
  `ChatListEmptyNode`, `ItemListTextEmptyStateItem` (размеры user-scaled
  поверхностей — прежние скейлы, см. material3-design.md).

## Базовые компоненты → экраны (код — инкрементально за гейтом `m3Active`,
## OFF = stock; верификация каждого пункта — CI + покадровая проверка на симуляторе)

| Экран / компонент | Раздел спеки M3 Expressive | Статус |
|---|---|---|
| FAB списка чатов (`ChatListController.updateM3Fab`, nav compose скрыт гейтом `m3Active` в `:444` и `updateChatList`) | FAB medium 48 (`M3Fab.mediumSize`), контейнер `primaryContainer` (fills[0] через `M3RecolorInputs`), форма 16 (`M3Fab.containerShape`), тень M3-elevation, accessibility; отступ — safe + intrinsic (таб-бар); покадровая проверка — симулятор/CI | [x] |
| Sheets (`ActionSheetController` → GroupNode) | shape extraLarge 28 + контейнер `surfaceContainer` (alpha 0.8 stock сохранена; `opaqueItemBackgroundColor` тоже, он фон sheet-экранов) | [x] |
| Диалоги (`AlertController` → containerNode) | shape extraLarge 28; цвет делит поле sheets (`surfaceContainer`) — на рунг ниже spec-роли `surfaceContainerHigh`, см. отступление 7 | [x] |
| Press/ripple: меню/шиты/диалоги (overlay-паттерн) | state-layer pressed 0.10 over container (`M3StateLayer.pressed`); alert-дивидеры → `outlineVariant` | [x] |
| Press/ripple: ячейки списков, `HighlightableButton`/`HighlightableButtonNode`/`NavigationButtonComponent.View` | state-layer pressed 0.10 (`M3StateLayer.pressed`) вместо alpha 0.4; оверлей синхронизируется в `layoutSubviews`/`layout` и в morph-блоке пресса/релиза (fade симметричен 0.2 с), радиус — от формы кнопки; покадровая проверка — симулятор/CI | [x] |
| Motion: overlay-переходы шитов/диалогов | `m3OverlayMotion` (emphasized enter-spring 0.5 / accelerate-exit 0.3) за гейтом `m3Active` в `ActionSheet`/`Alert`; токены верифицированы хост-тестом (`MashallahM3Tests.testMotionTokenMath`) | [x] |
| Motion в компонентах | `m3ComponentTransition()` (`ComponentsThemes.swift`: medium3 + emphasized): пульс выбора таб-бара (`TabBarNode`), knob слайдера (`SliderContextItem`), chrome медиавьюера (`GalleryControllerNode`), morph-пресс кнопок (0.2 = short4); stock-переходы нетронуты; кадры — CI/сим | [x] |
| Поиск чат-листа (`SearchBarNode`, pill) | pill читает `inputFill`, фон позади — `navigationBar.blurredBackgroundColor` (`SearchBarNode.swift:790`): backdrop → `surface`, pill → `surfaceContainerHigh`, текст → `onSurface`, плейсхолдер/иконки → `onSurfaceVariant` (spec-роли search bar); сепараторы хрома → `outlineVariant` | [x] |
| M3 navigation bar: цвета (чат-лист) | невыбранные иконка/текст → `onSurfaceVariant` (spec, stock-альфа лейбла 0.8 light сохранена), бейджи → `error`/`onError` (spec); фон — surface (blur 0.9 stock), сепаратор → `outlineVariant`, выбранные — primary через accent-деривацию | [x] |
| M3 navigation bar: индикатор | активный pill-индикатор `secondaryContainer` (высота 32, радиус 16) за полем `PresentationThemeRootTabBar.selectionIndicatorColor` (nil = stock, ставит `applyMashallahM3Surfaces`), рендер `TabBarNode.selectionIndicatorNode` за иконкой выбранного таба; поведение выбора прежнее; кадры — CI/сим | [x] |
| Поиск эмодзи/стикеров (`inputMediaPanel`) | оверлеи → `onSurfaceVariant`/`onSurface` (база/выбранное, stock-альфы 0.55/0.6 vibrant, 0.4 opaque-selected, хайлайт 0.02/0.25 vibrant, 0.1/0.25 opaque — opaque-хайлайт ровно state layer pressed), поле → `surfaceContainerHighest` (spec filled text field), плейсхолдер/контрол → `onSurfaceVariant`, primary → `onSurface`, секции → `onSurfaceVariant`; чинит и `EmptySearchResultsView` (читает те же роли) | [x] |
| Экран чата: бабблы (`ChatMessageBubbleItemNode`) | container-роли: исходящие через `M3RecolorInputs`, входящие → `surfaceContainerHigh` (светлая+тёмная, alpha 0.9 stock сохранена); форма stock осознанно (M3 бабблы чата не задаёт); скролл не тронут (только значения темы) | [x] |
| Панель ввода: поле (`ChatTextInputPanelNode`) | поле → `surfaceContainerHighest` (spec filled text field, alpha stock 0.95/0.8), сепараторы → `outlineVariant` | [x] |
| Панель ввода: icon buttons | цвета — роли `inputPanel` (`panelControlColor`/`actionControlForegroundColor`, перекрашиваются сидом через деривацию); shape morphing в M3-режиме: `HighlightableButton`/`HighlightableButtonNode`/`NavigationButtonComponent.View` анимируют контейнер к пилюле на пресс и обратно на релиз (пилюли остаются пилюлями); stock — без morph; кадры — CI/сим | [x] |
| Медиавьюер: оверлеи (`GalleryController`) | галерейные поверхности (контекстные меню, оверлеи распознавания, link-действия — `GalleryUI/Sources/Items/*`) читают `presentationData.theme` и перекрашиваются сидом; топ-бар осознанно фиксированно тёмный (`darkNavigationTheme`, см. отступление 9) | [x] |
| Медиавьюер: expressive app bar | контейнер + скролл-поведение штатные (`setControlsHidden`, слайд хрома); M3-привязка: show/hide хрома на `m3ComponentTransition()` при `m3Active` (`GalleryControllerNode`), топ-бар остаётся фиксированно тёмным (отступление 9); кадры — CI/сим | [x] |
| Настройки и подразделы (`SettingsRows`, 12 секций) | list (сепараторы → `outlineVariant`), switch готов (цвета `itemSwitchColors` через деривацию) | [x] |
| Профиль/контакты, поиск (база) | plain-путь — база темы (`profilePanePresentationData` возвращает base; `profilePaneTheme`/`profileCardTheme` наследуют `m3Active`/`forceSync`/`starGift`; сепараторы → `outlineVariant`); colored-путь — peer-цвета поверх `base.list` (идентичность пира, скилл: фиксированные цвета вместо wallpaper-tint); контакты (фон, индекс `itemAccentColor`, `SearchBarNode`) — всё из темы | [x] |
| Профиль: FAB-меню | первичное действие — M3 hero FAB (solid `m3FabContainerColor`, 48, shape 16, иконка/подпись `onContainer`) через `ProfileActionButtonsView(m3Hero:)` от `ProfileScreenComponent` при `m3Active`; остальные — стекло; меню действий на long-press прежние (тап/long-press не менялись); кадры — CI/сим | [x] |
| Контекстные меню (`ContextActionsContainerNode`) | shape extraSmall 4 + контейнер `surfaceContainer` (alpha 0.78 stock сохранена) | [x] |
| Button groups | M3-семантику (связанные взаимо-полезные действия) покрывает `SegmentedControl` (маппинг — ряд выше); звонки (`ButtonGroupView`) — намеренно раздельные круглые кнопки, не connected-группа | [x] |
| Split button | визуальный split-контейнер: дивайдер (`panelSeparatorColor`) + шеврон (`actionControlForegroundColor`) в трейлинге капсулы отправки при `m3Active && sendButtonLongPressEnabled` (`ChatTextInputActionButtonsNode`); тап — отправка сейчас, long-press — меню вариантов; геометрия капсулы и хит-тесты не менялись; stock — целая капсула; кадры — CI/сим | [x] |
| Индикаторы загрузки | stock-индикаторы берут accent из темы и перекрашиваются сидом; wavy progress — `M3WavyProgressNode` (волна + трек, слабый таргет `CADisplayLink`, старт только когда видим) в `ChatListEmptyNode` и `ItemListLoadingIndicatorEmptyStateItem`; покадровая проверка — симулятор/CI | [x] |
| Пустые состояния: тексты | цвета темы: `ChatListEmptyNode` (`itemPrimary/SecondaryTextColor`), `EmptyStateIndicatorComponent` (primary/secondary/accent + сепараторы `itemPlainSeparatorColor` → `outlineVariant`), `ItemListTextEmptyStateItem` (параметр `theme`, M3 → `itemSecondaryTextColor`, иначе stock `.gray`) | [x] |
| Пустые состояния: M3-композиция | иллюстрация + headline/body/action + сепаратор: роли `m3TypePointSize` (`EmptyStateIndicatorComponent`: title→titleLarge, body→bodyMedium, actions→labelLarge, сепаратор→labelMedium; `ChatListEmptyNode`: title→titleLarge, desc→bodyMedium; `ItemListTextEmptyStateItem`: bodyMedium); геометрия и веса stock; кадры — CI/сим | [x] |
| Свитчи (`SwitchNode` = нативный UISwitch) | pill-геометрия платформы + цвета `itemSwitchColors` через деривацию; точные метрики M3 — отступление 4 | [x] |
| Segmented: M3-маппинг | выбранный сегмент — контейнерный тон (никогда цвет трека), текст — on-surface, пресс — `M3StateLayer.pressed`; геометрия stock (кастомную вслепую не менять) | [x] |
| Слайдеры (`SliderContextItem`) | fill — `itemCheckColors.fillColor`, on-fill текст — `itemCheckColors.foregroundColor` (тон-пара, convention как `NavigationBarTheme.accentForegroundColor`), живой репейнт в `updateValue` (init оставлял fill stale при тумблере); кастомная геометрия stock (вслепую не менять) — покадровая проверка на симуляторе/CI | [x] |

## Отступления от спеки (осознанные, списком)

1. Серые бабблы нейтральных тем сохранены (выбор пользователя); seed красит
   всё остальное — accent, поверхности, сепараторы, входящие.
2. Per-role surface-лесенка через деривацию, не прямым маппингом (см. выше).
3. Компонентный рестайл отложен до симулятора — слепая правка AsyncDisplayKit-
   нод чата и навигации рискует сборкой и 60fps скролла.
4. Свитчи — платформенный UISwitch (pill-геометрия iOS, цвета из темы), а не
   точные метрики M3 (трек 52×32, тамб 16/24): нативный контрол оставлен осознанно.
5. Входящие бабблы — нейтральный контейнер (`surfaceContainerHigh`,
   светлая+тёмная) по паттерну first-party M3-expressive чата; форма бабблов
   stock (M3 бабблы чата не задаёт, острый угол — идентичность продукта).
6. Сепараторы списков — `outlineVariant` (светлая/тёмная); точное попадание
   оттенка проверяется скриншотами CI.
7. Диалог делит контейнер sheets (`surfaceContainer` вместо spec
   `surfaceContainerHigh`): отдельное поле + маппинг в `AlertControllerTheme`
   не вводили, чтобы не раздувать слой (один рунг разницы на маленькой
   карточке). Sheets и меню — точные spec-роли; stock-прозрачности
   (0.8/0.78) сохранены. Читаемость карточки — кадрами CI/сима (pending).
8. Поиск-бар — backdrop `surface`, пилюля `surfaceContainerHigh`, поле ввода —
   `surfaceContainerHighest`: точные контейнерные роли спеки (search bar /
   filled text field); мёртвая запись в `navigationSearchBar.backgroundColor`
   убрана — фон позади пилюли читается из `navigationBar.blurredBackgroundColor`.
9. Топ-бар медиавьюера — фиксированно тёмный `darkNavigationTheme`
   (белое на чёрном), не красится сидом: иммерсивная media-поверхность,
   контраст поверх фото важнее dynamic color; M3-спеки галереи нет, скилл
   (design-foundations: media overlay) требует локализовать прозрачность
   у медиа и держать читаемый фолбэк. Галерейные меню/оверлеи при этом
   идут через тему и перекрашиваются.
10. Press/ripple: state layer pressed 0.10 — overlay-паттерн (меню/шиты/
   диалоги, оверлей поверх `surfaceContainer`), ячейки списков
   (`itemHighlightedBackgroundColor`/`pinnedItemHighlightedBackgroundColor`
   через Surfaces) и `HighlightableButton`-семейство (`m3PressOverlayColor`,
   синхронизация оверлея в `layoutSubviews`/`layout` и в morph-блоке
   пресса/релиза, fade симметричен 0.2 с, радиус от формы
   кнопки); alert-дивидеры — `outlineVariant`. Текст/иконки поиска —
   `onSurface`/`onSurfaceVariant` по спеке search bar.
