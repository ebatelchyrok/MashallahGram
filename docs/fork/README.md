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

Прототипы и CI:

- `../workers/push-relay/worker.js` — SAM-10, Cloudflare Worker (прототип).
- `../.github/workflows/sam22-sim.yml` — SAM-22, редкий ручной simulator-билд.
