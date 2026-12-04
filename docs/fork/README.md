# MashallahGram — docs форка (программа из Linear P-SAM-1)

Инфра и фундамент:

- [patch-layer](patch-layer.md) — SAM-11: патч-слой, точки вхождения, флаги.
- [push-bark-worker](push-bark-worker.md) — SAM-10: пуши через Bark + Worker.
- [bundle-signing](bundle-signing.md) — SAM-17: bundle ID, подпись, установка.

Фичи:

- [ayugram-features](ayugram-features.md) — SAM-14: ghost, anti-delete/edit,
  локальный косметик.
- [exteragram-features](exteragram-features.md) — SAM-15: пересылка,
  переводчик, фильтры.

Дизайн:

- [material3-design](material3-design.md) — SAM-13: M3-токены, карта рестайла.

Фичи-2 и инфра:

- [devreq-qol](devreq-qol.md) — SAM-16: dev-панель, grep-поиск, вьюверы,
  авто-правила, закладки, умные уведомления.
- [autoupdate-watcher](autoupdate-watcher.md) — SAM-12: дизайн вотчера
  апстрима (файл вотчера НЕ создавать до команды).
- [push-modes](push-modes.md) — SAM-20/21: клиентский патч-лист режимов,
  план замера; Worker уже с /admin-протоколом.
- [distribution-gpl](distribution-gpl.md) — SAM-18: SideStore + AltStore,
  подпись по каналам, GPL-чеклист.

Прототипы и CI:

- `../workers/push-relay/worker.js` — SAM-10, Cloudflare Worker (прототип).
- `../.github/workflows/sam22-sim.yml` — SAM-22, редкий ручной simulator-билд.
