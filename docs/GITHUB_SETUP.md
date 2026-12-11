# Guide GitHub & CI/CD — Gérer les 3 dépôts (`lucekeys`, `lucekeys-site`, `lucekeys-cloud`)

> **Statut actuel (`2026-12-11`) :** `Chryzalide/lucekeys` et `Chryzalide/lucekeys-site` sont désormais **Publics** sur GitHub, avec les workflows GHCR actifs (`ghcr.io/chryzalide/lucekeys-web` et `ghcr.io/chryzalide/lucekeys-site`) et les releases firmware **`v0.2.0`** et **`v0.3.0`** publiées. Les instructions ci-dessous sont conservées comme référence opérationnelle (notamment pour les tokens PAT optionnels et le futur dépôt privé `Chryzalide/lucekeys-cloud`).

---

## Cas 1 — `Chryzalide/lucekeys` (cœur + PWA + firmware `v0.2.0`)

### 1.1 Commiter et pousser les évolutions docs/VPS en cours
Depuis le répertoire `lucekeys/` (qui contient déjà l'historique Git et le remote `origin`) :

```bash
cd /home/souryan/Documents/piano-led-diy/lucekeys
git status
# Vérifier puis commiter vos mises à jour documentaires (ADR 0003, ROADMAP, etc.)
git add AGENTS.md README.md deploy/vps/ docs/
git commit -m "docs: prepare Acoustic Mic Mode ADR 0003 and site/VPS hardening roadmap"
git push origin main
```

### 1.2 Publier la release firmware `v0.2.0` sur GitHub
Le workflow [`lucekeys/.github/workflows/release.yml`](../../lucekeys/.github/workflows/release.yml) génère automatiquement :
- l'image PWA `ghcr.io/chryzalide/lucekeys-web:latest` + `:0.2.0`
- la GitHub Release `v0.2.0` contenant `lucekeys.bin`, `lucekeys_merged.bin`, `manifest.json` et `SHA256SUMS.txt`

Déclenchez-le via un tag annoté :
```bash
cd /home/souryan/Documents/piano-led-diy/lucekeys
git tag -a v0.2.0 -m "Release v0.2.0: ESP32-S3 firmware + PWA HTTPS"
git push origin v0.2.0
```
*(Ou manuellement depuis GitHub → **Actions** → **Release & Publish Images** → **Run workflow**.)*

### 1.3 Différence entre `Chryzalide/lucekeys` **Privé** vs **Public**

| Scénario | Ce qu'il faut configurer pour que `lucekeys-site` récupère le firmware |
| :--- | :--- |
| **Option A : `Chryzalide/lucekeys` reste PRIVÉ pour l'instant** *(recommandé tant que vous finalisez l'audit avant ouverture)* | 1. Créez un **Fine-grained Personal Access Token (PAT)** sur GitHub (`Settings → Developer settings → Personal access tokens → Fine-grained tokens`).<br>2. Donnez-lui accès uniquement au dépôt `Chryzalide/lucekeys` avec la permission **Repository permissions → Contents: Read-only**.<br>3. Dans les réglages du dépôt `Chryzalide/lucekeys-site` (**Settings → Secrets and variables → Actions**), ajoutez le secret **`LUCEKEYS_RELEASE_TOKEN`** contenant ce PAT.<br>4. Le workflow `publish.yml` de `lucekeys-site` l'utilisera automatiquement pour télécharger `v0.2.0` via l'API GitHub. |
| **Option B : Vous passez `Chryzalide/lucekeys` en PUBLIC** | Aucun secret requis : `scripts/fetch-firmware.sh` télécharge directement depuis `https://github.com/Chryzalide/lucekeys/releases/download/v0.2.0/...`. *(Si le secret `LUCEKEYS_RELEASE_TOKEN` existe, vous pouvez simplement le supprimer ou le laisser.)* |

---

## Cas 2 — `Chryzalide/lucekeys-site` (Vitrine + Guide + Flasher)

### 2.1 Créer le dépôt sur GitHub
Sur GitHub (`github.com/new` sous l'organisation/compte `Chryzalide`) :
- **Repository name :** `lucekeys-site`
- **Visibilité :** Public (recommandé pour la transparence open-source et un package GHCR public gratuit) ou Privé.
- **Ne cochez pas** *Add a README*, *.gitignore* ou *License* (déjà créés localement).

### 2.2 Premier commit & push depuis `/home/souryan/Documents/piano-led-diy/lucekeys-site`
```bash
cd /home/souryan/Documents/piano-led-diy/lucekeys-site
git status
git add .
git commit -m "feat: initial LuceKeys showcase, solderless DIY guide, WebSerial flasher and VPS pack"
git push -u origin main
```

### 2.3 Visibilité de l'image Docker GHCR (`ghcr.io/chryzalide/lucekeys-site`)
Après la première exécution réussie du workflow **Build & Publish Site Image (GHCR)** :
- **Recommandé :** ouvrez le package sur GitHub (`github.com/orgs/Chryzalide/packages` ou votre profil → **Packages** → `lucekeys-site` → **Package settings** → **Change visibility → Public**). Le VPS pourra alors faire `docker compose pull` sans mot de passe.
- **Si vous laissez le package privé :** sur le VPS, connectez-vous une fois avec un PAT (`read:packages`) via `docker login ghcr.io -u Chryzalide --password-stdin`.

---

## Cas 3 — `Chryzalide/lucekeys-cloud` (Futur SaaS — à créer plus tard)

Ce dépôt reste volontairement vide (uniquement `lucekeys-cloud/README.md` en local, sans `.git`). Lorsque vous lancerez la phase Cloud (`https://api.lucekeys.com`) :
1. Créez `Chryzalide/lucekeys-cloud` en **Privé** sur GitHub.
2. Initialisez le dossier local `lucekeys-cloud/` selon les instructions de `lucekeys-cloud/README.md`.
