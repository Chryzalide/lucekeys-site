#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

FIRMWARE_REPO="${FIRMWARE_REPO:-Chryzalide/lucekeys}"
FIRMWARE_TAG="${FIRMWARE_TAG:-v0.3.0}"
TOKEN="${LUCEKEYS_RELEASE_TOKEN:-${GH_TOKEN:-}}"
OUT_DIR="${OUT_DIR:-${ROOT_DIR}/public/firmware}"
LOCAL_DIR=""

usage() {
  cat <<'EOF'
Usage: fetch-firmware.sh [options]

Options:
  --repo <owner/name>   Dépôt source GitHub (défaut: Chryzalide/lucekeys)
  --tag <tag>           Tag de release GitHub (défaut: v0.3.0)
  --out-dir <path>      Répertoire cible (défaut: public/firmware)
  --from-local <dir>    Copie hors-ligne depuis un dossier de build firmware local
  -h, --help            Affiche cette aide

Variables d'environnement :
  LUCEKEYS_RELEASE_TOKEN (ou GH_TOKEN) : PAT GitHub requis uniquement si Chryzalide/lucekeys est privé.
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --repo)
      FIRMWARE_REPO="$2"
      shift 2
      ;;
    --tag)
      FIRMWARE_TAG="$2"
      shift 2
      ;;
    --out-dir)
      OUT_DIR="$2"
      shift 2
      ;;
    --from-local)
      LOCAL_DIR="$2"
      shift 2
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

mkdir -p "${OUT_DIR}"

if [[ -n "${LOCAL_DIR}" ]]; then
  echo ">>> Copie locale des artefacts firmware depuis : ${LOCAL_DIR}"
  if [[ ! -f "${LOCAL_DIR}/lucekeys_merged.bin" ]]; then
    if [[ -f "${LOCAL_DIR}/piano_led_merged.bin" ]]; then
      echo "ERREUR : seul l'ancien binaire piano_led_merged.bin est présent dans ${LOCAL_DIR}." >&2
      echo "Recompilez d'abord le firmware LuceKeys : bash ../lucekeys/firmware/esp32s3/scripts/build-docker.sh" >&2
    else
      echo "ERREUR : ${LOCAL_DIR}/lucekeys_merged.bin introuvable." >&2
    fi
    exit 1
  fi

  cp "${LOCAL_DIR}/lucekeys_merged.bin" "${OUT_DIR}/lucekeys_merged.bin"
  if [[ -f "${LOCAL_DIR}/lucekeys.bin" ]]; then
    cp "${LOCAL_DIR}/lucekeys.bin" "${OUT_DIR}/lucekeys.bin"
  fi

  if [[ -f "${LOCAL_DIR}/manifest.json" ]]; then
    cp "${LOCAL_DIR}/manifest.json" "${OUT_DIR}/manifest.json"
  else
    VERSION="${FIRMWARE_TAG#v}"
    cat > "${OUT_DIR}/manifest.json" <<EOF
{
  "name": "LuceKeys",
  "version": "${VERSION}",
  "new_install_prompt_erase": true,
  "builds": [
    {
      "chipFamily": "ESP32-S3",
      "parts": [
        {
          "path": "lucekeys_merged.bin",
          "offset": 0
        }
      ]
    }
  ]
}
EOF
  fi

  (
    cd "${OUT_DIR}"
    FILES=("lucekeys_merged.bin" "manifest.json")
    [[ -f "lucekeys.bin" ]] && FILES=("lucekeys.bin" "${FILES[@]}")
    sha256sum "${FILES[@]}" > SHA256SUMS.txt
  )
else
  echo ">>> Récupération de la release ${FIRMWARE_REPO}@${FIRMWARE_TAG}..."

  if [[ -n "${TOKEN}" ]]; then
    echo ">>> Mode authentifié via API GitHub (compatible dépôt privé ou public)"
    RELEASE_JSON="$(curl -fsSL \
      -H "Accept: application/vnd.github+json" \
      -H "Authorization: Bearer ${TOKEN}" \
      -H "X-GitHub-Api-Version: 2022-11-28" \
      "https://api.github.com/repos/${FIRMWARE_REPO}/releases/tags/${FIRMWARE_TAG}")"

    download_asset() {
      local asset_name="$1"
      local required="$2"
      local asset_url
      asset_url="$(node -e '
        const fs = require("fs");
        const data = JSON.parse(fs.readFileSync(0, "utf8"));
        const match = (data.assets || []).find(a => a.name === process.argv[1]);
        if (match) process.stdout.write(match.url);
      ' "${asset_name}" <<< "${RELEASE_JSON}")"

      if [[ -z "${asset_url}" ]]; then
        if [[ "${required}" == "true" ]]; then
          echo "ERREUR : asset obligatoire '${asset_name}' absent de la release ${FIRMWARE_TAG}." >&2
          exit 1
        fi
        return 0
      fi

      curl -fsSL \
        -H "Accept: application/octet-stream" \
        -H "Authorization: Bearer ${TOKEN}" \
        -H "X-GitHub-Api-Version: 2022-11-28" \
        -o "${OUT_DIR}/${asset_name}" \
        "${asset_url}"
    }

    download_asset "lucekeys_merged.bin" "true"
    download_asset "manifest.json" "true"
    download_asset "lucekeys.bin" "false"
    download_asset "SHA256SUMS.txt" "false"
  else
    echo ">>> Mode public direct (sans token GitHub)"
    BASE_URL="https://github.com/${FIRMWARE_REPO}/releases/download/${FIRMWARE_TAG}"

    if ! curl -fsSL -o "${OUT_DIR}/lucekeys_merged.bin" "${BASE_URL}/lucekeys_merged.bin"; then
      echo "ERREUR : impossible de télécharger ${BASE_URL}/lucekeys_merged.bin." >&2
      echo "Si ${FIRMWARE_REPO} est encore privé, définissez LUCEKEYS_RELEASE_TOKEN (PAT avec permission Contents: Read)." >&2
      exit 1
    fi
    curl -fsSL -o "${OUT_DIR}/manifest.json" "${BASE_URL}/manifest.json"
    curl -fsSL -o "${OUT_DIR}/lucekeys.bin" "${BASE_URL}/lucekeys.bin" || true
    curl -fsSL -o "${OUT_DIR}/SHA256SUMS.txt" "${BASE_URL}/SHA256SUMS.txt" || true
  fi
fi

# Validation stricte des artefacts obtenus
if [[ ! -s "${OUT_DIR}/lucekeys_merged.bin" ]]; then
  echo "ERREUR : ${OUT_DIR}/lucekeys_merged.bin est vide ou manquant." >&2
  exit 1
fi

node -e '
const fs = require("fs");
const m = JSON.parse(fs.readFileSync(process.argv[1], "utf8"));
const ok = Array.isArray(m.builds) && m.builds.some(b =>
  b.chipFamily === "ESP32-S3" &&
  Array.isArray(b.parts) &&
  b.parts.some(p => p.path === "lucekeys_merged.bin" && p.offset === 0)
);
if (!ok) {
  console.error("ERREUR : manifest.json invalide pour ESP32-S3 / lucekeys_merged.bin.");
  process.exit(1);
}
console.log(">>> manifest.json validé : LuceKeys v" + (m.version || "?"));
' "${OUT_DIR}/manifest.json"

if [[ -f "${OUT_DIR}/SHA256SUMS.txt" ]]; then
  (cd "${OUT_DIR}" && sha256sum --ignore-missing -c SHA256SUMS.txt)
fi

echo ">>> Artefacts firmware prêts dans ${OUT_DIR}"
