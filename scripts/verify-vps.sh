#!/usr/bin/env bash
set -euo pipefail

DOMAIN="lucekeys.com"
APP_DOMAIN="app.lucekeys.com"
VPS_IP="51.91.159.180"
EXPECTED_VERSION=""
SKIP_TLS_REJECT=false

usage() {
  cat <<'EOF'
Usage: verify-vps.sh [options]

Vérifie en production (IPv4) la vitrine lucekeys.com, /guide, /flash, les artefacts
firmware même origine, le certificat Let's Encrypt, le rejet catch-all SSL et la
non-régression de la PWA app.lucekeys.com.

Options:
  --domain <domain>            Domaine vitrine (défaut: lucekeys.com)
  --app-domain <domain>        Domaine PWA (défaut: app.lucekeys.com)
  --vps-ip <ip>                Adresse IPv4 du VPS pour les tests TLS (défaut: 51.91.159.180)
  --expected-version <semver>  Version attendue dans /firmware/manifest.json (ex: 0.3.0)
  --skip-tls-reject            Ignore le test de rejet SNI inconnu (00-default-reject.conf)
  -h, --help                   Affiche cette aide
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --domain)
      DOMAIN="$2"
      shift 2
      ;;
    --app-domain)
      APP_DOMAIN="$2"
      shift 2
      ;;
    --vps-ip)
      VPS_IP="$2"
      shift 2
      ;;
    --expected-version)
      EXPECTED_VERSION="${2#v}"
      shift 2
      ;;
    --skip-tls-reject)
      SKIP_TLS_REJECT=true
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Option inconnue: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

PASS_COUNT=0
FAIL_COUNT=0

pass() {
  PASS_COUNT=$((PASS_COUNT + 1))
  printf '[PASS] %s\n' "$1"
}

fail() {
  FAIL_COUNT=$((FAIL_COUNT + 1))
  printf '[FAIL] %s\n' "$1" >&2
}

fetch_headers() {
  local method="$1"
  local url="$2"
  if [[ "${method}" == "HEAD" ]]; then
    curl -4 -sSI --max-time 15 "${url}" 2>/dev/null | tr -d '\r' || true
  else
    curl -4 -sSD - -o /dev/null --max-time 15 "${url}" 2>/dev/null | tr -d '\r' || true
  fi
}

extract_status() {
  awk '/^HTTP\//{code=$2} END{print code}'
}

extract_header() {
  local header_name="$1"
  awk -v key="${header_name,,}" '
    BEGIN{FS=": "}
    {
      k=tolower($1)
      if (k == key) {
        sub(/^[^:]+:[[:space:]]*/, "", $0)
        val=$0
      }
    }
    END{print val}
  '
}

check_redirect_301() {
  local label="$1"
  local url="$2"
  local expected_location="$3"
  local require_hsts="${4:-false}"

  local headers status location hsts
  headers="$(fetch_headers HEAD "${url}")"
  status="$(printf '%s\n' "${headers}" | extract_status)"
  location="$(printf '%s\n' "${headers}" | extract_header "location")"

  if [[ "${status}" == "301" && "${location}" == "${expected_location}" ]]; then
    if [[ "${require_hsts}" == "true" ]]; then
      hsts="$(printf '%s\n' "${headers}" | extract_header "strict-transport-security")"
      if [[ -n "${hsts}" ]]; then
        pass "${label} (301 -> ${location}, HSTS présent)"
      else
        fail "${label} (301 -> ${location}, mais Strict-Transport-Security absent)"
      fi
    else
      pass "${label} (301 -> ${location})"
    fi
  else
    fail "${label} (attendu 301 -> ${expected_location}, reçu status='${status}' location='${location}')"
  fi
}

check_http2_200() {
  local label="$1"
  local url="$2"
  local headers status is_h2
  headers="$(fetch_headers HEAD "${url}")"
  status="$(printf '%s\n' "${headers}" | extract_status)"
  is_h2="$(printf '%s\n' "${headers}" | grep -c '^HTTP/2 200' || true)"

  if [[ "${status}" == "200" && "${is_h2}" -ge 1 ]]; then
    pass "${label} (HTTP/2 200)"
  elif [[ "${status}" == "200" ]]; then
    fail "${label} (status 200 mais HTTP/2 absent)"
  else
    fail "${label} (attendu HTTP/2 200, reçu '${status}')"
  fi
}

echo "=== Vérification VPS LuceKeys (${DOMAIN}, ${APP_DOMAIN}, IPv4 ${VPS_IP}) ==="

# 1. Redirections HTTP -> HTTPS apex et HTTPS www -> apex
check_redirect_301 "HTTP apex -> HTTPS apex" "http://${DOMAIN}" "https://${DOMAIN}/"
check_redirect_301 "HTTP www -> HTTPS apex" "http://www.${DOMAIN}" "https://${DOMAIN}/"
check_redirect_301 "HTTPS www -> HTTPS apex" "https://www.${DOMAIN}" "https://${DOMAIN}/" "true"

# 2. Pages principales & fichiers statiques en HTTP/2 200
check_http2_200 "Vitrine /" "https://${DOMAIN}/"
check_http2_200 "Guide DIY /guide" "https://${DOMAIN}/guide"
check_http2_200 "Flasher /flash" "https://${DOMAIN}/flash"
check_http2_200 "Robots /robots.txt" "https://${DOMAIN}/robots.txt"
check_http2_200 "Sitemap /sitemap.xml" "https://${DOMAIN}/sitemap.xml"

health_body="$(curl -4 -fsS --max-time 15 "https://${DOMAIN}/healthz" 2>/dev/null || true)"
if [[ "${health_body}" == "ok" ]]; then
  pass "Healthcheck /healthz (ok)"
else
  fail "Healthcheck /healthz (attendu 'ok', reçu '${health_body}')"
fi

# 3. En-têtes de sécurité sur /flash
flash_headers="$(fetch_headers HEAD "https://${DOMAIN}/flash")"
h_hsts="$(printf '%s\n' "${flash_headers}" | extract_header "strict-transport-security")"
h_nosniff="$(printf '%s\n' "${flash_headers}" | extract_header "x-content-type-options")"
h_xfo="$(printf '%s\n' "${flash_headers}" | extract_header "x-frame-options")"
h_csp="$(printf '%s\n' "${flash_headers}" | extract_header "content-security-policy")"
h_perm="$(printf '%s\n' "${flash_headers}" | extract_header "permissions-policy")"

if [[ -n "${h_hsts}" && "${h_nosniff,,}" == "nosniff" && "${h_xfo^^}" == "SAMEORIGIN" && -n "${h_csp}" && "${h_perm}" == *"serial=(self)"* ]]; then
  pass "En-têtes sécurité /flash (HSTS, nosniff, SAMEORIGIN, CSP, serial=(self))"
else
  fail "En-têtes sécurité /flash incomplets (hsts='${h_hsts}', nosniff='${h_nosniff}', xfo='${h_xfo}', perm='${h_perm}', csp='${h_csp}')"
fi

# 4. Artefacts firmware même origine
manifest_tmp="$(mktemp)"
trap 'rm -f "${manifest_tmp}"' EXIT

manifest_code="$(curl -4 -sS --max-time 15 -o "${manifest_tmp}" -w '%{http_code}' "https://${DOMAIN}/firmware/manifest.json" || echo "000")"
if [[ "${manifest_code}" == "200" ]]; then
  if node -e '
    const fs = require("fs");
    const m = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
    const expected = process.argv[2] || "";
    const ok = Array.isArray(m.builds) && m.builds.some(b =>
      b.chipFamily === "ESP32-S3" &&
      Array.isArray(b.parts) &&
      b.parts.some(p => p.path === "lucekeys_merged.bin" && p.offset === 0)
    );
    if (!ok) {
      console.error("Structure manifest.json invalide");
      process.exit(1);
    }
    const ver = String(m.version || "").replace(/^v/, "");
    if (expected && ver !== expected) {
      console.error(`Version attendue ${expected}, reçue ${ver}`);
      process.exit(1);
    }
    process.stdout.write(ver || "unknown");
  ' "${manifest_tmp}" "${EXPECTED_VERSION}" >"${manifest_tmp}.ver"; then
    pass "Manifest /firmware/manifest.json (ESP32-S3, offset 0, v$(cat "${manifest_tmp}.ver"))"
  else
    fail "Manifest /firmware/manifest.json invalide ou version inattendue"
  fi
  rm -f "${manifest_tmp}.ver"
else
  fail "Manifest /firmware/manifest.json inaccessible (HTTP ${manifest_code})"
fi

merged_headers="$(fetch_headers HEAD "https://${DOMAIN}/firmware/lucekeys_merged.bin")"
merged_status="$(printf '%s\n' "${merged_headers}" | extract_status)"
merged_cc="$(printf '%s\n' "${merged_headers}" | extract_header "cache-control")"
merged_len="$(printf '%s\n' "${merged_headers}" | extract_header "content-length")"
if [[ "${merged_status}" == "200" && "${merged_cc}" == *"no-cache"* && "${merged_len:-0}" -gt 0 ]]; then
  pass "Binaire /firmware/lucekeys_merged.bin (200, ${merged_len} octets, no-cache)"
else
  fail "Binaire /firmware/lucekeys_merged.bin invalide (status='${merged_status}', len='${merged_len}', cc='${merged_cc}')"
fi

ota_headers="$(fetch_headers HEAD "https://${DOMAIN}/firmware/lucekeys.bin")"
ota_status="$(printf '%s\n' "${ota_headers}" | extract_status)"
if [[ "${ota_status}" == "200" ]]; then
  pass "Binaire OTA /firmware/lucekeys.bin (200)"
else
  fail "Binaire OTA /firmware/lucekeys.bin (attendu 200, reçu '${ota_status}')"
fi

sha_body="$(curl -4 -fsS --max-time 15 "https://${DOMAIN}/firmware/SHA256SUMS.txt" 2>/dev/null || true)"
if [[ "${sha_body}" == *"lucekeys_merged.bin"* ]]; then
  pass "Empreintes /firmware/SHA256SUMS.txt (lucekeys_merged.bin présent)"
else
  fail "Empreintes /firmware/SHA256SUMS.txt absentes ou incomplètes"
fi

# 5. Certificat TLS dédié Let's Encrypt
tls_out="$(openssl s_client -connect "${VPS_IP}:443" -servername "${DOMAIN}" </dev/null 2>&1 || true)"
if printf '%s\n' "${tls_out}" | grep -q "CN = ${DOMAIN}" \
  && printf '%s\n' "${tls_out}" | grep -q "Let's Encrypt" \
  && printf '%s\n' "${tls_out}" | grep -q "Verify return code: 0 (ok)"; then
  pass "Certificat TLS ${DOMAIN} (Let's Encrypt, Verify return code: 0)"
else
  fail "Certificat TLS ${DOMAIN} invalide ou chaîne non vérifiée"
fi

# 6. Anti-fuite SSL catch-all (00-default-reject.conf)
if [[ "${SKIP_TLS_REJECT}" == "false" ]]; then
  reject_out="$(openssl s_client -connect "${VPS_IP}:443" -servername "inconnu-test.${DOMAIN}" </dev/null 2>&1 || true)"
  if printf '%s\n' "${reject_out}" | grep -qi "datadosomething\.com"; then
    fail "Fuite SSL détectée vers datadosomething.com sur SNI inconnu"
  elif printf '%s\n' "${reject_out}" | grep -qE "no peer certificate available|unrecognized name|handshake failure"; then
    pass "Durcissement SSL 00-default-reject.conf (rejet SNI inconnu, zéro fallback)"
  else
    fail "Réponse TLS inattendue sur SNI inconnu inconnu-test.${DOMAIN}"
  fi
fi

# 7. Non-régression PWA app.lucekeys.com
app_headers="$(fetch_headers HEAD "https://${APP_DOMAIN}/")"
app_status="$(printf '%s\n' "${app_headers}" | extract_status)"
app_perm="$(printf '%s\n' "${app_headers}" | extract_header "permissions-policy")"
if [[ "${app_status}" == "200" && "${app_perm}" == *"microphone=(self)"* ]]; then
  pass "Non-régression PWA https://${APP_DOMAIN} (200, microphone=(self))"
else
  fail "Non-régression PWA https://${APP_DOMAIN} (status='${app_status}', permissions-policy='${app_perm}')"
fi

printf '\nRésumé : %d PASS, %d FAIL\n' "${PASS_COUNT}" "${FAIL_COUNT}"
if [[ "${FAIL_COUNT}" -gt 0 ]]; then
  exit 1
fi
