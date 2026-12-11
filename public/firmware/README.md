# Artefacts Firmware (`public/firmware/`)

Ce répertoire est volontairement **exclu de Git** (`.gitignore`) pour les fichiers binaires.
Il est peuplé automatiquement lors du build CI/Docker (ou localement via `pnpm fetch-firmware`) avec les artefacts officiels de la GitHub Release `Chryzalide/lucekeys` (ex. `v0.3.0`) :

- `lucekeys_merged.bin` — Image complète flashable à l'offset `0x0` via ESP Web Tools (`/flash`).
- `manifest.json` — Manifeste ESP Web Tools généré par `Chryzalide/lucekeys/.github/workflows/release.yml` (`chipFamily: "ESP32-S3"`, `parts: [{ path: "lucekeys_merged.bin", offset: 0 }]`).
- `lucekeys.bin` *(optionnel)* — Image applicative seule pour mise à jour OTA Wi-Fi depuis `https://app.lucekeys.com`.
- `SHA256SUMS.txt` *(optionnel)* — Empreintes SHA-256 pour vérification d'intégrité.

Pour alimenter ce dossier localement :
```bash
# Depuis GitHub Releases (dépôt public, ou dépôt privé avec LUCEKEYS_RELEASE_TOKEN)
pnpm fetch-firmware

# Ou hors-ligne depuis un build local du dépôt frère ../lucekeys
bash scripts/fetch-firmware.sh --from-local ../lucekeys/firmware/esp32s3/build
```
