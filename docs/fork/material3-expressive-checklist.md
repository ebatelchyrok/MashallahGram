# SAM-54: чеклист M3 Expressive — весь клиент (ведётся по нему отчётность)

Легенда: `[x]` закрыт · `[ ]` следующий шаг после зелёной сборки + симулятора.
Спека: разделы m3.material.io + скилл material-design-3.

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
  только `applyMashallahM3`). `withUpdated`-копии флаг сбрасывают — осознанно:
  деградация только shape (цвета уже запечены в копии), не краш.
- [x] Bubbleless-путь (`makeBubblelessPresentationTheme` → оба вызова
  `bubblelessPresentationData`) прокидывает `m3:`; `ChatLook`-превью кастомных
  тем оставлены без M3 осознанно.
- [ ] Follow-up: явная доводка тёмных поверхностей под surfaceContainer-лесенку
  (сейчас тёмная база stock + M3-акценты, без послойных surface-тонов).
- [ ] Осознанное отступление: `.neutral/.neutralNight` вне M3 (выбранный
  пользователем серый режим бабблов; seed его не ломает).
- [ ] Осознанное отступление: полный per-role маппинг surfaceContainer-лесенки
  на сотни полей `PresentationTheme` не разведён — против правила «тонкий
  патч-слой»; поверхности идут через существующую деривацию от accent.

## Токены (`MashallahExpressive.swift`: `md.sys.*`)

- [x] Shape-шкала 0/4/8/12/16/20/28/32/48 + full; FAB 16, диалоги 28, sheets 28.
- [x] State-слои hover 0.08 / focus 0.10 / pressed 0.10 / dragged 0.16.
- [x] Motion: длительности short–extraLong, спринги default/spatial/fast/slow,
  emphasized easing. `reduceMotion` уже гасит анимации.
- [x] Type: display/headline/title/body/label 11–57pt по ролям.

## Базовые компоненты → экраны (код — инкрементально за гейтом `m3Active`,
## OFF = stock; верификация каждого пункта — CI + покадровая проверка на симуляторе)

| Экран / компонент | Раздел спеки M3 Expressive | Статус |
|---|---|---|
| FAB списка чатов (`ChatListUI/.../ChatListController.swift:442` nav-кнопка → `composePressed()` :4793) | FAB medium 48, контейнер primaryContainer, форма 16; новый overlay-узел — только с симулятором | [ ] |
| Sheets (`ActionSheetController` → GroupNode) | sheet container extraLarge 28 через `ActionSheetControllerTheme.groupCornerRadius`, гейт `m3Active` | [x] |
| Диалоги (`AlertController` → containerNode) | dialog container extraLarge 28 через `AlertControllerTheme.containerCornerRadius`, гейт `m3Active` | [x] |
| Press/ripple (`HighlightableButton:16`, ячейки списков) | state-layer pressed 0.10 вместо alpha 0.4 | [ ] |
| Motion в компонентах | `M3MotionDuration`/`M3Easing`/`M3Spring`, hero-переходы | [ ] |
| Список чатов, поиск (`SearchBarNode`, pill) | search bar, M3 navigation bar | [ ] |
| Экран чата: бабблы (`ChatMessageBubbleItemNode`) | shape-наборы, container-роли; скролл не ломать | [ ] |
| Панель ввода (`ChatTextInputPanelNode`) | text field, icon buttons, shape morphing | [ ] |
| Медиавьюер (`GalleryController`) | expressive app bar, scrim только как media-overlay | [ ] |
| Настройки и подразделы (`SettingsRows`, 12 секций) | list, switch, slider, segmented по спеке | [ ] |
| Профиль/контакты, поиск | list, FAB-меню где применимо | [ ] |
| Контекстные меню (`ContextActionsContainerNode`) | menu container extraSmall 4, запечено в `contextMenu.containerCornerRadius` | [x] |
| Split button, button groups | новые компоненты, владельцы не определены — follow-up | [ ] |
| Индикаторы загрузки | loading indicator, wavy progress | [ ] |
| Пустые состояния | empty states, следующий шаг вместо иллюстрации | [ ] |
| Свитчи (`SwitchNode` = нативный UISwitch) | pill-геометрия платформы + цвета `itemSwitchColors` через деривацию; точные метрики M3 — отступление 4 | [x] |
| Слайдеры/segmented | кастомная геометрия, вслепую не менять — нужен симулятор | [ ] |

## Отступления от спеки (осознанные, списком)

1. Нейтральные темы вне M3 (см. выше).
2. Per-role surface-лесенка через деривацию, не прямым маппингом (см. выше).
3. Компонентный рестайл отложен до симулятора — слепая правка AsyncDisplayKit-
   нод чата и навигации рискует сборкой и 60fps скролла.
4. Свитчи — платформенный UISwitch (pill-геометрия iOS, цвета из темы), а не
   точные метрики M3 (трек 52×32, тамб 16/24): нативный контрол оставлен осознанно.
