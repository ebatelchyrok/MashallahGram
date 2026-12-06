# SAM-54: чеклист M3 Expressive — весь клиент (ведётся по нему отчётность)

Легенда: `[x]` закрыт · `[ ]` следующий шаг, нужен симулятор.
Спека: разделы m3.material.io + скилл material-design-3.
Верификация: CI после пуша + покадровая проверка на симуляторе; локальные
сборка/тесты в этом раунде не запускались (правила раунда), скриншоты —
из CI/симулятора.

## Слой темизации (один слой, `PresentationData.swift:427` → `makePresentationTheme(m3:)`)

- [x] Dynamic color: seed → HCT → тональные палитры → роли (`MashallahM3`,
  expressive-вариант hue-shifted по гайдлайну M3 Expressive). Seed перекрашивает
  весь клиент через штатную accent/bubble-деривацию, без правок компонентов.
- [x] Expressive по умолчанию: `m3Expressive ?? true` (обязателен, не опция).
- [x] Persistence: m3-ключи в `ExperimentalUISettings` Codable (decode+encode).
- [x] Тёмная тема: штатная тёмная база (включая чисто-чёрный AMOLED-путь) +
  M3-перекраска accent/bubble; тонированная ночь — через nightAccent-ветку.
  Контраст пар ≥ 3:1 светлая+тёмная × calm/expressive
  (`MashallahM3Tests.testSchemeContrastPairs`).
- [x] Живой путь: `updatedPresentationData` подписан на `experimentalUISettings`
  и прокидывает `m3:` — смена сида/тумблера перекрашивает без рестарта.
- [x] Гейт компонентов: `PresentationTheme.m3Active` (default false, ставит
  только `applyMashallahM3`). `withUpdated`-копии и `withModalBlocksBackground`
  флаг наследуют (цвета M3-запечены — иначе shape-гейты отваливались бы
  в производных темах). Флаг и радиус меню — `let` через init
  (пост-присваиваний нет, `withUpdated` радиус сохраняет).
  Пост-хок флаги (`forceSync`/`starGift`) захватываются в `applyMashallahM3`
  из входной темы до customize-пересборок и восстанавливаются на результате;
  `customizeDefaultDay/Dark/DarkTinted` тоже наследуют `m3Active` и оба флага,
  `profilePaneTheme`/`profileCardTheme` — аналогично (цветная шапка профиля
  больше не сбрасывает гейт).
- [x] Bubbleless-путь (`makeBubblelessPresentationTheme` → оба вызова
  `bubblelessPresentationData`) прокидывает `m3:`; `ChatLook`-превью кастомных
  тем оставлены без M3 осознанно.
- [x] Поверхности под surfaceContainer-лесенкой (`applyMashallahM3Surfaces`
  в `MakePresentationTheme.swift`, светлая+тёмная, у каждой схемы свои тона):
  grouped-ячейки/модальные фоны/закреп чат-листа → `surfaceContainerLow` (тон
  10 светлая / 96 тёмная), модальные ячейки → `surfaceContainer` (тон 12/94).
  Чёрные страницы нетронуты (AMOLED-путь + паттерн M3-on-OLED: surface чёрный,
  элевация — тональными контейнерами). Порядок элевации stock (страница <
  ячейки < модалки) сохранён.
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
- [x] Type: display/headline/title/body/label 11–57pt по ролям.

## Базовые компоненты → экраны (код — инкрементально за гейтом `m3Active`,
## OFF = stock; верификация каждого пункта — CI + покадровая проверка на симуляторе)

| Экран / компонент | Раздел спеки M3 Expressive | Статус |
|---|---|---|
| FAB списка чатов (`ChatListUI/.../ChatListController.swift:442` nav-кнопка → `composePressed()` :4793) | FAB medium 48, контейнер primaryContainer, форма 16; новый overlay-узел — только с симулятором | [ ] |
| Sheets (`ActionSheetController` → GroupNode) | shape extraLarge 28 + контейнер `surfaceContainer` (alpha 0.8 stock сохранена; `opaqueItemBackgroundColor` тоже, он фон sheet-экранов) | [x] |
| Диалоги (`AlertController` → containerNode) | shape extraLarge 28; цвет делит поле sheets (`surfaceContainer`) — на рунг ниже spec-роли `surfaceContainerHigh`, см. отступление 7 | [x] |
| Press/ripple: меню/шиты/диалоги (overlay-паттерн) | state-layer pressed 0.10 over container (`M3StateLayer.pressed`); alert-дивидеры → `outlineVariant` | [x] |
| Press/ripple: ячейки списков, `HighlightableButton:16` | state-layer pressed 0.10 вместо alpha 0.4; нужен per-owner проброс темы + симулятор | [ ] |
| Motion в компонентах | `M3MotionDuration`/`M3Easing`/`M3Spring`, hero-переходы — привязка в компонентах, нужен симулятор | [ ] |
| Список чатов, поиск (`SearchBarNode`, pill) | pill читает `inputFill`, фон позади — `navigationBar.blurredBackgroundColor` (`SearchBarNode.swift:790`): backdrop → `surface`, pill → `surfaceContainerHigh`, текст → `onSurface`, плейсхолдер/иконки → `onSurfaceVariant` (spec-роли search bar); сепараторы хрома → `outlineVariant`; M3 navigation bar (индикатор, поведение) — нужен симулятор | [ ] |
| Экран чата: бабблы (`ChatMessageBubbleItemNode`) | container-роли: исходящие через `M3RecolorInputs`, входящие → `surfaceContainerHigh` (светлая+тёмная, alpha 0.9 stock сохранена); форма stock осознанно (M3 бабблы чата не задаёт); скролл не тронут (только значения темы) | [x] |
| Панель ввода (`ChatTextInputPanelNode`) | поле → `surfaceContainerHighest` (spec filled text field, alpha stock 0.95/0.8), сепараторы → `outlineVariant`; icon buttons/shape morphing — нужен симулятор | [ ] |
| Медиавьюер (`GalleryController`) | хром берёт `PresentationData` (перекрашивается сидом без правок); expressive app bar (новый элемент), scrim только как media-overlay — нужен симулятор | [ ] |
| Настройки и подразделы (`SettingsRows`, 12 секций) | list (сепараторы → `outlineVariant`), switch готов (цвета `itemSwitchColors` через деривацию) | [x] |
| Профиль/контакты, поиск | plain-путь — база темы (`profilePanePresentationData` возвращает base; `profilePaneTheme`/`profileCardTheme` наследуют `m3Active`/`forceSync`/`starGift`; сепараторы → `outlineVariant`); colored-путь — peer-цвета поверх `base.list`; FAB-меню где применимо — follow-up | [ ] |
| Контекстные меню (`ContextActionsContainerNode`) | shape extraSmall 4 + контейнер `surfaceContainer` (alpha 0.78 stock сохранена) | [x] |
| Split button, button groups | новые компоненты, владельцы не определены — follow-up | [ ] |
| Индикаторы загрузки | stock-индикаторы берут accent из темы и перекрашиваются сидом (`ChatListController.swift:7141` `foregroundColor: itemAccentColor`); wavy progress — новый компонент, follow-up | [ ] |
| Пустые состояния | тексты — цвета темы (перекрашиваются сидом); M3-композиция (иллюстрация + headline/body/action) — поскриновые решения, нужен симулятор | [ ] |
| Свитчи (`SwitchNode` = нативный UISwitch) | pill-геометрия платформы + цвета `itemSwitchColors` через деривацию; точные метрики M3 — отступление 4 | [x] |
| Слайдеры/segmented | кастомная геометрия, вслепую не менять — нужен симулятор | [ ] |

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
   (0.8/0.78) сохранены.
8. Поиск-бар — backdrop `surface`, пилюля `surfaceContainerHigh`, поле ввода —
   `surfaceContainerHighest`: точные контейнерные роли спеки (search bar /
   filled text field); мёртвая запись в `navigationSearchBar.backgroundColor`
   убрана — фон позади пилюли читается из `navigationBar.blurredBackgroundColor`.
9. Press/ripple покрыт только для overlay-паттерна (меню/шиты/диалоги):
   on-surface 10% поверх `surfaceContainer`; alert-дивидеры — `outlineVariant`
   (highlight-поле им больше не делится). Плоские fills списков/чат-листа и
   `HighlightableButton` оставлены stock — вслепую не менять. Текст/иконки
   поиска — `onSurface`/`onSurfaceVariant` по спеке search bar.
