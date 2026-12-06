# LuceKeys — Vitrine, Guide DIY & Flasher 1-clic (`lucekeys.com`)

Dépôt officiel du site vitrine **LuceKeys** ([`https://lucekeys.com`](https://lucekeys.com)), issu de la séparation Open Core définie dans [`../lucekeys/docs/adr/0002-brand-deployment-and-open-core.md`](../lucekeys/docs/adr/0002-brand-deployment-and-open-core.md).

## Contenu du dépôt
- **Vitrine (`/`) :** présentation de LuceKeys (61 & 88 touches avec *Smart Fit*, Mode Zen vs Mode Studio, compatibilité piano acoustique par micro en Phase 3/5 et Safari iPadOS, sécurité 5V, liens vers `https://app.lucekeys.com`, `https://github.com/Chryzalide/lucekeys` et `https://ko-fi.com/souryan`).
- **Guide DIY & BOM (`/guide`) :** inventaire exact sans soudure, schéma SVG de câblage `ESP32-S3-DevKitC-1 N16R8` + `WS2812B` sur `GPIO 4`, broches interdites, sécurité courant 5V, pose non abrasive sur piano verni/acoustique et dépannage.
- **Flasher 1-clic (`/flash`) :** intégration **ESP Web Tools (WebSerial)** bundlée localement (zéro CDN runtime, licences `MIT` / `Apache-2.0` / `BSD-3-Clause`, zéro `GPL`/`LGPL`), servant `lucekeys_merged.bin` et `manifest.json` depuis `/firmware/` en même origine.
- **Pack VPS (`deploy/vps/`) :** `compose.yaml` (`nginx:1.27-alpine`, `read_only`, `mem_limit: 64m`), vhosts `lucekeys-site.conf` / `lucekeys-site.http-bootstrap.conf`, durcissement SSL `00-default-reject.conf` et procédure complète.

## Démarrage rapide (développement local)

```bash
pnpm install

# Optionnel en dev local : peupler public/firmware/ pour tester /flash
# 1) Depuis GitHub Releases (dépôt public ou avec LUCEKEYS_RELEASE_TOKEN) :
pnpm fetch-firmware
# 2) Ou hors-ligne depuis un build local du dépôt frère :
bash scripts/fetch-firmware.sh --from-local ../lucekeys/firmware/esp32s3/build

# Lancer le serveur de développement Vite (127.0.0.1:5174)
pnpm dev

# Vérification TypeScript + build statique
pnpm typecheck && pnpm build
```

## Documentation associée
- [`AGENTS.md`](AGENTS.md) — Conventions, politique de licences et garde-fous de ce dépôt.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — Architecture statique MPA, flux artefacts firmware et CSP.
- [`docs/GITHUB_SETUP.md`](docs/GITHUB_SETUP.md) — **Guide complet pas-à-pas** pour créer les dépôts GitHub manquants, gérer la visibilité privée/publique de `Chryzalide/lucekeys`, configurer GHCR et publier la release `v0.2.0`.
- [`deploy/vps/README.md`](deploy/vps/README.md) — Procédure de mise en ligne HTTPS et durcissement SSL sur le VPS.
