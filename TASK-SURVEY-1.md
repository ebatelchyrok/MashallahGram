# Ты — независимый ревьюер. Раунд 1. Стадия разведки: код НЕ править, вердикт по существу — позже.

Задача SAM-54: [design] Весь клиент под Material Design 3 + M3 Expressive (Expressive — обязателен)
Целевая ветка PR: `dev`. Дифф большой — читать его целиком не нужно и вредно: прочитай ровно столько, сколько нужно ТЕБЕ для уверенного вердикта.

## Задача (владелец, 2026-12-05)

Довести ВЕСЬ вид клиента MashallahGram до Material Design 3, причём именно в редакции **Material 3 Expressive** — Expressive обязателен, не опция и не «по возможности». Это исполнительная задача поверх дизайн-спеки [SAM-13](https://linear.app/samariums/issue/SAM-13/design-polnocennyj-material-3-a-ne-kak-v-materialgram) (токены, dynamic color, один слой темизации — критерии [SAM-13](https://linear.app/samariums/issue/SAM-13/design-polnocennyj-material-3-a-ne-kak-v-materialgram) остаются в силе и входят в эту задачу).

## Источники истины — сверяться, а не выдумывать

1. Официальная «библия»: [https://m3.material.io/](<https://m3.material.io/>) — foundations (color roles, elevation, shape, motion, typography), styles и спецификации компонентов. Каждое дизайн-решение должно иметь опору в спеке; расхождения с upstream-видом Telegram — осознанные и по спеке, а не вкусовщина.
2. M3 Expressive — официальный гайдлайн и исследования: [https://m3.material.io/](<https://m3.material.io/>) (разделы и компоненты Expressive), анонс/разбор Google «M3 Expressive» ([material.io](<http://material.io>) blog, май 2025): expressive color, shape, motion, typography, новые компоненты.
3. Скилл **material-design-3** (gdlbo/material-skill, M3 + M3 Expressive): перед работой проверить наличие в \~/skills на дедике; если отсутствует — найти и установить по циклу работы со скиллами (источник [github.com/gdlbo/material-skill](<http://github.com/gdlbo/material-skill>), проверить SKILL.md и референсы целиком до использования) и следовать ему. Из скилла для iOS брать принципы, токены и критерии ревью, НЕ Android/Compose API-рецепты. Дополнительно применимы скиллы apple-design и impeccable — для качества iOS-реализации поверх M3-токенов.

## Что значит Expressive на практике (обязательный минимум)

* **Expressive color:** dynamic color на HCT (Material Color Utilities), vibrant-варианты тональных палитр, полные color roles M3 (surfaceContainer\*-лесенка, onSurfaceVariant и т.д.); seed перекрашивает весь клиент (критерий [SAM-13](https://linear.app/samariums/issue/SAM-13/design-polnocennyj-material-3-a-ne-kak-v-materialgram)).
* **Expressive shape:** система радиусов и shape-наборы Expressive, shape morphing там, где спека его задаёт (кнопки, FAB, индикаторы), никаких «почти круглых» самопальных значений.
* **Expressive motion:** физика пружин Material Motion (spatial/default spring-спеки, emphasized easing) вместо стандартных iOS-анимаций в переработанных компонентах; длительности и кривые — из спеки.
* **Expressive typography:** emphasized-шкала типов M3, иерархия по ролям (display/headline/title/body/label), а не системные веса наугад.
* **Expressive-компоненты, где применимы в клиенте:** button groups и split button, FAB + FAB menu, loading indicator и wavy progress indicator, expressive app bar, M3 navigation bar, segmented buttons, свитчи/слайдеры/диалоги/bottom sheets по актуальной спеке.

## Покрытие — весь клиент, инвентаризацией

1. Сначала аудит: полный список экранов и компонентов клиента (список чатов, экран чата и бабблы, панель ввода, медиавьюер, настройки и все подразделы, профиль/контакты, поиск, диалоги, sheets, контекстные меню, пустые состояния) — чеклист в docs/ репозитория, по нему ведётся работа и отчётность в комментариях задачи.
2. Порядок: дизайн-токены и слой темизации → базовые компоненты → экраны по чеклисту. Экран чата (кастомный рендер AsyncDisplayKit) — осознанно, не ломая производительность скролла.
3. НЕ копировать Materialgram — его Material владельцем отвергнут как кустарный. Ориентир только спека + скилл.
4. Патч-слой остаётся тонким и устойчивым к upstream-обновлениям: темизация — одним слоем, компоненты — переиспользуемыми, без размазывания правок по всем экранам.

## Критерии готовности

* Чеклист экранов/компонентов закрыт полностью; по каждому пункту видно, какой раздел спеки M3 Expressive применён.
* Смена seed-цвета перекрашивает весь клиент без правок компонентов; тёмная тема — включая true AMOLED вариант из [SAM-13](https://linear.app/samariums/issue/SAM-13/design-polnocennyj-material-3-a-ne-kak-v-materialgram).
* Зелёная сборка (SAM22-лейны), скриншоты ключевых экранов в светлой и тёмной теме приложены к задаче или PR.
* В отчёте владельцу: что покрыто, где Expressive применён конкретно (shape/motion/color/компоненты), и любые осознанные отступления от спеки — списком, а не молча.

## Комментарии к задаче
### samariums · 2026-12-06
Ревью владельца (Muse, 2026-12-06, PR #4 в dev / дубль #2 в master): REQUEST_CHANGES, задача возвращена в Todo. Доставлен добротный инкремент (слой applyMashallahM3, Expressive по умолчанию, фикс encode/decode m3-ключей, живой репейнт), но задача — ВЕСЬ клиент: по собственному чеклисту PR открыты ~11 пунктов (FAB чат-листа, press/ripple, motion, список чатов/поиск как компоненты, медиавьюер, секции настроек, профиль/контакты, split button/button groups, индикаторы загрузки, пустые состояния, слайдеры/segmented). Риски: PresentationTheme.m3Active и contextMenu.containerCornerRadius — var вне Equatable (переключение гейта может не инвалидировать distinctUntilChanged); applyMashallahM3Surfaces пересобирает тему полным инициализатором и теряет starGift/forceSync; подтвердить BUILD-зависимость import MashallahM3 в ComponentsThemes.swift. PR #2 (та же ветка в master, dirty) закрыть как дубль PR #4.

---

### samariums · 2026-12-06
Проверка 2026-12-06 вечер. PR MashallahGram #4 (→dev): clean, быстрый CI зелёный (sim skipped), НО ревью бота — CHANGES_REQUESTED, по чеклисту открыты ~11 пунктов (FAB, ripple/motion, медиавьюер, профиль и др.). Дубликат PR #2 (→master) закрыт 2026-12-06. В Todo.

## План автора (PLAN.md)
# PLAN.md — SAM-54 (служебный, в коммит не включать)

- [x] 1. Скиллы: прочитан ponytail (full), прочитан material-design-3 (SKILL.md + references/expressive.md + anti-patterns.md); для iOS берутся принципы/токены/критерии ревью, не Compose-рецепты.
- [x] 2. Сверка рисков ревью владельца (PR #4) с кодом: m3Active — let через init, withUpdated-копии и withModalBlocksBackground наследуют (PresentationTheme.swift:1664–1705); containerCornerRadius — let, withUpdated сохраняет (там же:299–321), Equatable у меню нет, == темы — identity (1649–1651), гейт-переключение даёт новый объект; applyMashallahM3Surfaces захватывает/восстанавливает forceSync+starGift (MakePresentationTheme.swift:269–270, 395–396); customize*Day/Dark/DarkTinted наследуют m3Active+флаги; profilePaneTheme/profileCardTheme — аналогично; BUILD TelegramPresentationData зависит от MashallahM3 (BUILD:15), import в ComponentsThemes.swift подтверждён.
- [x] 3. Точечная сверка покрытия: FAB (ChatListController: updateM3Fab + гейты :450, :852, :7785), DebugController stableId 124/125, ExperimentalUISettings decode+encode m3-ключей, ChatLook m3-прокидывание и кэш по сиду — всё на месте, правки не требуются (не переделывать сделанное).
- [ ] 4. Открыто, блокирует приёмку (не код, делает CI/симулятор после пуша): зелёная сборка SAM22, скриншоты светлой/тёмной темы, покадровая проверка анимаций (press/morph, motion компонентов, wavy-индикатор, hero FAB). Локально запрещено правилами (слабая машина + сломанный shell-sandbox).


## Состав PR (git diff --stat против `dev`)
```
 docs/fork/material3-design.md                      |  62 ++++--
 docs/fork/material3-expressive-checklist.md        | 163 ++++++++++++++++
 submodules/ChatListUI/BUILD                        |   1 +
 .../ChatListUI/Sources/ChatListController.swift    | 125 +++++++++++-
 .../ChatListUI/Sources/ChatListEmptyNode.swift     |  43 ++++-
 .../DebugSettingsUI/Sources/DebugController.swift  |  72 ++++++-
 .../Display/Source/ActionSheetControllerNode.swift |   6 +-
 .../Display/Source/ActionSheetItemGroupNode.swift  |   4 +-
 submodules/Display/Source/ActionSheetTheme.swift   |  17 +-
 submodules/Display/Source/AlertController.swift    |  17 +-
 .../Display/Source/AlertControllerNode.swift       |  26 ++-
 .../Source/ContainedViewLayoutTransition.swift     |  22 +++
 .../Display/Source/HighlightableButton.swift       | 170 ++++++++++++++++-
 submodules/Display/Source/M3WavyProgressNode.swift | 193 +++++++++++++++++++
 submodules/Display/Source/NavigationBar.swift      |   5 +-
 .../GalleryUI/Sources/GalleryControllerNode.swift  |  11 +-
 .../ItemListLoadingIndicatorEmptyStateItem.swift   |  36 +++-
 .../Sources/Items/ItemListTextEmptyStateItem.swift |  24 ++-
 .../MashallahM3/Sources/MashallahExpressive.swift  |  15 +-
 .../MashallahM3/Sources/MashallahScheme.swift      |   4 +-
 .../MashallahM3/Tests/MashallahM3Tests.swift       |  59 +++++-
 submodules/SegmentedControlNode/BUILD              |   1 +
 .../Sources/SegmentedControlNode.swift             |  52 ++++-
 .../BlockedPeersController.swift                   |   2 +-
 submodules/TabBarUI/Sources/TabBarNode.swift       |  34 +++-
 .../Sources/ChatLook.swift                         |  32 ++--
 .../Sources/ComponentsThemes.swift                 |  90 ++++++++-
 .../Sources/DefaultDarkPresentationTheme.swift     |  10 +-
 .../DefaultDarkTintedPresentationTheme.swift       |  10 +-
 .../Sources/DefaultDayPresentationTheme.swift      |  10 +-
 .../Sources/MakePresentationTheme.swift            | 211 +++++++++++++++++++--
 .../Sources/PresentationData.swift                 |  14 +-
 .../Sources/PresentationTheme.swift                |  57 ++++--
 .../Sources/ChatTextInputActionButtonsNode.swift   |  54 ++++++
 .../Sources/ContextActionsContainerNode.swift      |   3 +-
 .../Sources/EmptyStateIndicatorComponent.swift     |  18 +-
 .../Sources/NavigationButtonComponent.swift        |  77 ++++++++
 .../Sources/ProfileActionButtonsView.swift         |  78 ++++++--
 .../ProfileScreen/Sources/ProfileCardTheme.swift   |   7 +-
 .../Sources/ProfileChatWallpaper.swift             |  18 +-
 .../ProfileScreen/Sources/ProfilePaneTheme.swift   |   7 +-
 .../Sources/ProfileScreenComponent.swift           |   5 +-
 .../Sources/SliderContextItem.swift                |  21 +-
 submodules/TelegramUI/Sources/ChatController.swift |  18 +-
 .../Sources/ExperimentalUISettings.swift           |  12 +-
 45 files changed, 1752 insertions(+), 164 deletions(-)

```

## Что сделать
Составь список файлов, которые тебе реально нужны для вердикта по этой задаче. Формат — только строки вида:
`NEED: <путь>` — файл целиком, или `NEED: <папка/>` — все файлы папки.
- Проси всё, где есть исполняемая логика, конфиги, workflows, миграции, и всё, что задача прямо называет.
- Смело пропускай: сгенерированный код, пачки данных и ассетов, чистые переименования, вендорщину (third_party), если задача её не трогает, тесты-фикстуры без логики.
- Сомневаешься — проси: цена лишнего файла ниже цены пропущенного бага.
- Если по составу и задаче вердикт очевиден без чтения кода — можно сразу вердикт в обычном формате ревью: первая строка `VERDICT: APPROVE` или `VERDICT: REQUEST_CHANGES`, дальше находки.
Без прозы: только строки NEED и/или вердикт-блок.