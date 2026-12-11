#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY_DIR="${DEPLOY_DIR:-/home/aopilot_admin/projets/lucekeys-site}"
PROXY_CONTAINER="${PROXY_CONTAINER:-aopilot-proxy-nginx-1}"
PROXY_CONF_DIR="${PROXY_CONF_DIR:-/opt/aopilot-proxy/conf.d}"
CERT_DIR="${CERT_DIR:-/etc/letsencrypt/live/lucekeys.com}"

ACTION="update"
DRY_RUN=false

usage() {
  cat <<'EOF'
Usage: deploy.sh [options]

Helper idempotent à exécuter sur le VPS pour déployer ou mettre à jour lucekeys-site
et configurer le reverse-proxy aopilot-proxy-nginx-1 sans perturber les autres vhosts.

Modes (un seul à la fois, défaut: --update) :
  --update          Tire l'image GHCR, redémarre lucekeys-site et attend l'état healthy
  --bootstrap-http  Installe le vhost HTTP temporaire pour le challenge Certbot
  --install-proxy   Installe lucekeys-site.conf (HTTPS) et 00-default-reject.conf si sûr

Options :
  --dry-run         Affiche les commandes sans les exécuter
  -h, --help        Affiche cette aide

Variables d'environnement surchargeables :
  DEPLOY_DIR       (défaut: /home/aopilot_admin/projets/lucekeys-site)
  PROXY_CONTAINER  (défaut: aopilot-proxy-nginx-1)
  PROXY_CONF_DIR   (défaut: /opt/aopilot-proxy/conf.d)
  CERT_DIR         (défaut: /etc/letsencrypt/live/lucekeys.com)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --update)
      ACTION="update"
      shift
      ;;
    --bootstrap-http)
      ACTION="bootstrap-http"
      shift
      ;;
    --install-proxy)
      ACTION="install-proxy"
      shift
      ;;
    --dry-run)
      DRY_RUN=true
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

run_cmd() {
  if [[ "${DRY_RUN}" == "true" ]]; then
    printf '[dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

case "${ACTION}" in
  update)
    if [[ "${DRY_RUN}" == "false" && ! -d "${DEPLOY_DIR}" ]]; then
      echo "ERREUR : répertoire introuvable : ${DEPLOY_DIR}" >&2
      exit 1
    fi
    if [[ "${DRY_RUN}" == "true" ]]; then
      printf '[dry-run] cd %s\n' "${DEPLOY_DIR}"
    else
      cd "${DEPLOY_DIR}"
    fi

    run_cmd docker compose pull
    run_cmd docker compose up -d

    if [[ "${DRY_RUN}" == "true" ]]; then
      printf '[dry-run] attente healthcheck lucekeys-site (max 30s)\n'
      exit 0
    fi

    for _ in $(seq 1 15); do
      status="$(docker inspect lucekeys-site --format '{{.State.Health.Status}}' 2>/dev/null || echo "missing")"
      if [[ "${status}" == "healthy" ]]; then
        echo ">>> Conteneur lucekeys-site prêt (healthy)."
        exit 0
      fi
      sleep 2
    done

    echo "ERREUR : lucekeys-site n'est pas passé à l'état healthy sous 30s (dernier état: ${status:-unknown})." >&2
    exit 1
    ;;

  bootstrap-http)
    SRC_CONF="${SCRIPT_DIR}/nginx-proxy/lucekeys-site.http-bootstrap.conf"
    if [[ ! -f "${SRC_CONF}" ]]; then
      echo "ERREUR : fichier introuvable : ${SRC_CONF}" >&2
      exit 1
    fi
    run_cmd sudo cp "${SRC_CONF}" "${PROXY_CONF_DIR}/lucekeys-site.conf"
    run_cmd docker exec "${PROXY_CONTAINER}" nginx -t
    run_cmd docker exec "${PROXY_CONTAINER}" nginx -s reload
    echo ">>> Bootstrap HTTP actif. Lancez ensuite certbot avant --install-proxy."
    ;;

  install-proxy)
    SRC_HTTPS="${SCRIPT_DIR}/nginx-proxy/lucekeys-site.conf"
    SRC_REJECT="${SCRIPT_DIR}/nginx-proxy/00-default-reject.conf"

    if [[ ! -f "${SRC_HTTPS}" || ! -f "${SRC_REJECT}" ]]; then
      echo "ERREUR : fichiers nginx-proxy manquants dans ${SCRIPT_DIR}/nginx-proxy/." >&2
      exit 1
    fi

    if [[ "${DRY_RUN}" == "false" ]] && { [[ ! -f "${CERT_DIR}/fullchain.pem" ]] || [[ ! -f "${CERT_DIR}/privkey.pem" ]]; }; then
      echo "ERREUR : certificats Let's Encrypt absents dans ${CERT_DIR}." >&2
      exit 1
    fi

    run_cmd sudo cp "${SRC_HTTPS}" "${PROXY_CONF_DIR}/lucekeys-site.conf"

    if [[ "${DRY_RUN}" == "true" ]]; then
      printf '[dry-run] docker exec %s nginx -T | grep -n default_server\n' "${PROXY_CONTAINER}"
      printf '[dry-run] sudo cp %s %s/00-default-reject.conf (si aucun autre default_server sur 443)\n' "${SRC_REJECT}" "${PROXY_CONF_DIR}"
    else
      default_hits="$(docker exec "${PROXY_CONTAINER}" nginx -T 2>/dev/null | grep -n 'default_server' || true)"
      other_443_default="$(printf '%s\n' "${default_hits}" | grep '443' | grep -v '00-default-reject\.conf' || true)"
      if [[ -n "${other_443_default}" && ! -f "${PROXY_CONF_DIR}/00-default-reject.conf" ]]; then
        echo "AVERTISSEMENT : un autre vhost déclare déjà default_server sur 443 ; 00-default-reject.conf non copié :" >&2
        printf '%s\n' "${other_443_default}" >&2
      else
        sudo cp "${SRC_REJECT}" "${PROXY_CONF_DIR}/00-default-reject.conf"
      fi
    fi

    run_cmd docker exec "${PROXY_CONTAINER}" nginx -t
    run_cmd docker exec "${PROXY_CONTAINER}" nginx -s reload
    echo ">>> Reverse-proxy HTTPS lucekeys.com configuré et rechargé."
    ;;
esac
