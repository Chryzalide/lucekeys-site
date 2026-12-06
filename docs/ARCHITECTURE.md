# Architecture — `lucekeys-site` (`https://lucekeys.com`)

## 1. Site statique Multi-Pages (MPA Vite + TypeScript)

Le site est compilé en trois pages HTML statiques pures + assets CSS/JS hashés :
- `/` (`index.html`) — Vitrine produit, simulateur interactif 61/88/Acoustique, comparatif Mode Zen vs Studio, sécurité 5V, feuille de route et liens (`app.lucekeys.com`, GitHub, Ko-fi).
- `/guide` (`guide/index.html`) — Guide DIY sans soudure, BOM, schéma SVG accessible, tableau GPIO sûr/interdit, sécurité électrique et FAQ accordéon.
- `/flash` (`flash/index.html`) — Page d'installation 1-clic via `<esp-web-install-button manifest="/firmware/manifest.json">` (`esp-web-tools` bundlé localement).

## 2. Flux des artefacts firmware (zéro CORS, zéro binaire en Git)

```text
Chryzalide/lucekeys (Release v0.2.0 : lucekeys_merged.bin, manifest.json, lucekeys.bin, SHA256SUMS.txt)
        │
        ▼ (GitHub Actions publish.yml -> scripts/fetch-firmware.sh)
lucekeys-site/public/firmware/
        │
        ▼ (Vite build + Dockerfile -> nginx:1.27-alpine)
https://lucekeys.com/firmware/{manifest.json,lucekeys_merged.bin,lucekeys.bin}
        │
        ▼ (Same-origin fetch depuis https://lucekeys.com/flash)
ESP Web Tools (WebSerial) -> ESP32-S3-DevKitC-1 (port UART / CP2102, offset 0x0)
```

## 3. En-têtes de sécurité et compatibilité

Dans `deploy/vps/nginx-proxy/lucekeys-site.conf` :
- `Permissions-Policy: serial=(self), camera=(), microphone=(), geolocation=()` autorise WebSerial sur `/flash` tout en désactivant les capteurs non utilisés par la vitrine.
- `Content-Security-Policy` stricte avec `script-src 'self'` et `connect-src 'self'` (aucun CDN externe requis au runtime).
- `Cache-Control: no-cache, must-revalidate` sur `/firmware/` pour garantir qu'une nouvelle release firmware est immédiatement prise en compte sans décalage entre `manifest.json` et `lucekeys_merged.bin`.
