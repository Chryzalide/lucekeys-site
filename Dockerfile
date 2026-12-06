# Stage 1 : Build statique de la vitrine + bundle ESP Web Tools
FROM node:22-alpine AS builder

WORKDIR /workspace
RUN corepack enable

ARG REQUIRE_FIRMWARE=true

COPY package.json pnpm-workspace.yaml pnpm-lock.yaml tsconfig.json vite.config.ts ./
COPY index.html ./
COPY guide ./guide
COPY flash ./flash
COPY public ./public
COPY src ./src

RUN if [ "${REQUIRE_FIRMWARE}" = "true" ]; then \
      test -s public/firmware/manifest.json && test -s public/firmware/lucekeys_merged.bin || \
      { echo "ERREUR : public/firmware/manifest.json ou lucekeys_merged.bin manquant avant build Docker." >&2; exit 1; }; \
    fi

RUN pnpm install --frozen-lockfile && \
    pnpm build

RUN if [ "${REQUIRE_FIRMWARE}" = "true" ]; then \
      test -s dist/firmware/manifest.json && test -s dist/firmware/lucekeys_merged.bin; \
    fi

# Stage 2 : Image Nginx ultra-légère (zéro Node en production)
FROM nginx:1.27-alpine AS runner

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=builder /workspace/dist /usr/share/nginx/html

EXPOSE 80

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1/healthz >/dev/null 2>&1 || exit 1
