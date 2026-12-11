# Déploiement HTTPS de la vitrine `lucekeys.com` & Durcissement SSL (`aopilot-proxy-nginx-1`)

Cette procédure déploie **`lucekeys-site`** (`https://lucekeys.com`, `https://www.lucekeys.com`, `/guide`, `/flash`) sur votre VPS Ubuntu 24.04 derrière le reverse-proxy frontal **`aopilot-proxy-nginx-1`** et le réseau Docker **`aopilot-public`**, **sans modifier aucun vhost, conteneur ou règle d'authentification existante**.

> **Économie disque (`~81 %` utilisés sur `/dev/sda1`) :** ne faites aucun `pnpm build` ni compilation sur le VPS. L'image `ghcr.io/chryzalide/lucekeys-site:latest` (Nginx statique, ~45 Mo) est construite dans GitHub Actions (ou sur votre PC local).

---

## 1. Prérequis DNS vérifiés (`A` uniquement, pas d'`AAAA`)

Les vérifications DNS ont confirmé :
- `lucekeys.com` (`A`) → `51.91.159.180`
- `www.lucekeys.com` (`A`) → `51.91.159.180`
- `app.lucekeys.com` (`A`) → `51.91.159.180`
- Aucun enregistrement `AAAA` actif.

Les configurations Nginx fournies écoutent donc en IPv4 (`listen 80;` / `listen 443 ssl;`). Si vous ajoutez des enregistrements `AAAA` plus tard, décommentez les directives `listen [::]:80;` et `listen [::]:443 ssl;` dans `lucekeys-site.conf`, `00-default-reject.conf` et `lucekeys-app.conf`.

---

## 2. Vérification préalable obligatoire avant durcissement SSL

Avant de copier `00-default-reject.conf`, vérifiez sur le VPS qu'aucun autre vhost Nginx n'utilise déjà `default_server` sur le port `443` :

```bash
docker exec aopilot-proxy-nginx-1 nginx -T | grep -n default_server
```

- Si la commande ne renvoie aucun `default_server` sur `443`, vous pourrez installer `00-default-reject.conf` à l'étape 4.
- Si un fichier existant déclare déjà `default_server` sur `443`, **ne copiez pas `00-default-reject.conf`** afin d'éviter une erreur `duplicate default server` au rechargement.

---

## 3. Démarrer le conteneur `lucekeys-site` sur le VPS

Sur le VPS :

```bash
mkdir -p /home/aopilot_admin/projets/lucekeys-site
cd /home/aopilot_admin/projets/lucekeys-site
# Copiez deploy/vps/compose.yaml ici sous le nom compose.yaml
```

### Option A — Via GHCR (recommandé après push de `Chryzalide/lucekeys-site` et workflow `publish.yml`)
Si le package GHCR `ghcr.io/chryzalide/lucekeys-site` est encore privé, connectez-vous d'abord sur le VPS (`echo "<PAT_READ_PACKAGES>" | docker login ghcr.io -u Chryzalide --password-stdin`). Si le package est public, aucun login n'est requis :

```bash
docker compose pull
docker compose up -d
docker inspect lucekeys-site --format '{{.State.Health.Status}}'
```

Un script helper idempotent `deploy/vps/deploy.sh` est également fourni pour les mises à jour de routine :
```bash
bash deploy/vps/deploy.sh --update
```

### Option B — Transfert immédiat depuis votre PC (avant même de créer le repo GitHub)
Sur votre PC Linux, dans `lucekeys-site/` (après avoir récupéré les artefacts firmware avec `bash scripts/fetch-firmware.sh --from-local ...` ou depuis la release) :

```bash
docker build -t ghcr.io/chryzalide/lucekeys-site:latest .
docker save ghcr.io/chryzalide/lucekeys-site:latest | gzip | ssh <TON_ALIAS_VPS> 'gunzip | docker load'
```
Puis sur le VPS dans `/home/aopilot_admin/projets/lucekeys-site` :
```bash
docker compose up -d
docker inspect lucekeys-site --format '{{.State.Health.Status}}'
```

---

## 4. Activer le vhost Nginx, Certbot & `00-default-reject.conf` (zéro coupure)

Copiez le dossier `deploy/vps/nginx-proxy/` sur le VPS (ex. dans `/tmp/lucekeys-site-nginx/`) puis exécutez :

1. **Étape 1 — Bootstrap HTTP uniquement** (pour que `nginx -t` passe avant la création de `/etc/letsencrypt/live/lucekeys.com/`) :
   ```bash
   sudo cp /tmp/lucekeys-site-nginx/lucekeys-site.http-bootstrap.conf /opt/aopilot-proxy/conf.d/lucekeys-site.conf
   docker exec aopilot-proxy-nginx-1 nginx -t && docker exec aopilot-proxy-nginx-1 nginx -s reload
   # Ou via le helper depuis deploy/vps/ :
   bash deploy.sh --bootstrap-http
   ```

2. **Étape 2 — Obtenir le certificat Let's Encrypt couvrant `lucekeys.com` et `www.lucekeys.com` :**
   ```bash
   sudo certbot certonly --webroot -w /var/www/certbot -d lucekeys.com -d www.lucekeys.com
   ```

3. **Étape 3 — Basculer sur la configuration HTTPS finale + durcissement catch-all SSL :**
   ```bash
   sudo cp /tmp/lucekeys-site-nginx/lucekeys-site.conf /opt/aopilot-proxy/conf.d/lucekeys-site.conf
   sudo cp /tmp/lucekeys-site-nginx/00-default-reject.conf /opt/aopilot-proxy/conf.d/00-default-reject.conf
   docker exec aopilot-proxy-nginx-1 nginx -t && docker exec aopilot-proxy-nginx-1 nginx -s reload
   # Ou via le helper depuis deploy/vps/ (vérifie aussi les default_server existants) :
   bash deploy.sh --install-proxy
   ```

---

## 5. Vérifications post-déploiement exactes

### Vérification automatisée (recommandée)
Depuis le dépôt `lucekeys-site` (vérifie redirections, `HTTP/2 200`, en-têtes `/flash`, artefacts `/firmware/`, certificat TLS, rejet SNI `00-default-reject.conf` et non-régression `app.lucekeys.com`) :
```bash
pnpm verify:vps
# Ou en exigeant une version précise du manifeste firmware :
bash scripts/verify-vps.sh --expected-version 0.3.0
```

### HTTP, redirections canoniques & certificats
```bash
# Redirection HTTP -> HTTPS apex
curl -4 -I http://lucekeys.com
curl -4 -I http://www.lucekeys.com

# Redirection canonique https://www.lucekeys.com -> https://lucekeys.com (301)
curl -4 -I https://www.lucekeys.com

# Vitrine + Guide + Flasher (HTTP/2 200)
curl -4 -I https://lucekeys.com
curl -4 -I https://lucekeys.com/guide
curl -4 -I https://lucekeys.com/flash

# Vérifier l'en-tête Permissions-Policy: serial=(self) pour ESP Web Tools
curl -4 -sI https://lucekeys.com/flash | grep -i permissions-policy

# Vérifier que les artefacts firmware sont servis en même origine (0 erreur CORS)
curl -4 -s https://lucekeys.com/firmware/manifest.json
curl -4 -I https://lucekeys.com/firmware/lucekeys_merged.bin

# Non-régression PWA existante
curl -4 -I https://app.lucekeys.com
```

### Vérification anti-fuite SSL (`datadosomething.com`)
```bash
# Doit rejeter immédiatement la poignée de main TLS (aucun certificat datadosomething.com renvoyé)
openssl s_client -connect 51.91.159.180:443 -servername inconnu-test.lucekeys.com </dev/null
```

### Note IPv6 (`curl -6`)
Comme aucun enregistrement `AAAA` n'est configuré sur `lucekeys.com`, `www.lucekeys.com` et `app.lucekeys.com`, `curl -6` ne doit pas être utilisé en test tant qu'IPv6 n'est pas activé dans les DNS. Si vous ajoutez un `AAAA` plus tard, décommentez `listen [::]` dans les vhosts puis vérifiez avec :
```bash
curl -6 -I https://lucekeys.com
curl -6 -I https://www.lucekeys.com
curl -6 -I https://app.lucekeys.com
```

### Test fonctionnel `/flash` (ESP Web Tools)
1. Brancher un `ESP32-S3-DevKitC-1 N16R8` sur le port USB-C gauche marqué **`UART`** (`CP2102`).
2. Ouvrir `https://lucekeys.com/flash` dans **Google Chrome** ou **Microsoft Edge** sur ordinateur.
3. Vérifier l'affichage de la version (`v0.3.0`) et l'absence d'erreur dans la console DevTools (onglets Console & Network).
4. Cliquer **Installer le firmware LuceKeys sur ESP32-S3** et vérifier le démarrage du flashage WebSerial à l'offset `0x0`.
