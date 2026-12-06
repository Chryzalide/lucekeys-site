# AGENTS.md — Règles du dépôt `lucekeys-site`

Ce dépôt héberge exclusivement la vitrine statique [`https://lucekeys.com`](https://lucekeys.com), le guide DIY (`/guide`), le flasher WebSerial (`/flash`) et son pack de déploiement VPS (`deploy/vps/`).

## Règles impératives

1. **Cloisonnement strict Open Core :**
   - Ne jamais dupliquer ici le code applicatif de `Chryzalide/lucekeys` (PWA `apps/web`, `packages/music-core`, firmware C++ `firmware/esp32s3`).
   - Les binaires firmware (`public/firmware/*.bin`, `manifest.json`) ne doivent **jamais** être commités dans Git ; ils sont récupérés au moment du build Docker/CI via `scripts/fetch-firmware.sh`.
2. **Licences permissives uniquement (`MIT` / `Apache-2.0` / `BSD` / `ISC`) :**
   - Aucune dépendance `GPL`, `LGPL` ou `AGPL` ne doit être ajoutée à `package.json`.
3. **Production 100 % statique, zéro Node en prod :**
   - L'image finale repose sur `nginx:1.27-alpine`, `read_only: true`, `mem_limit: 64m` et ne dépend d'aucun CDN externe au runtime (`esp-web-tools` et `@oddbird/popover-polyfill` sont bundlés par Vite).
4. **Accessibilité et ergonomie :**
   - Conserver une structure sémantique MPA (`<header>`, `<nav>`, `<main>`, `<footer>`, un seul `<h1>` par page, `:focus-visible` à fort contraste, cibles tactiles `>= 48 px`, `prefers-reduced-motion`).
5. **Cohérence avec la documentation matérielle source :**
   - Toute consigne DIY/BOM/brochage sur `/guide` et `/flash` doit rester strictement alignée avec `lucekeys/docs/HARDWARE.md` et `lucekeys/AGENTS.md` (broche `GPIO 4` RMT+DMA, interdiction des broches `35/36/37`, `19/20`, `26–32`, `43/44`, `0/3/45/46`, alimentation USB-A 5V, `LedPowerLimiter` ≤ 850 mA / 35 %, fixation amovible non abrasive sur piano verni/acoustique).
