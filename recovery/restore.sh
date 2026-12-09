#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_RAW="https://raw.githubusercontent.com/batataeburgueroliveiras-star/-pedidos-whatsapp-/recovery/sushi-app-snapshot-2026-12-09/recovery"
WORK="${ROOT}/build"
mkdir -p "${WORK}/parts" "${WORK}/public"
for part in 00-07 08-15 16-23 24-31 32-35; do
  curl -fsSL "${REPO_RAW}/parts/batch-${part}.txt" -o "${WORK}/parts/batch-${part}.txt"
done
cat "${WORK}"/parts/batch-*.txt | tr -d '\n\r ' | base64 -d > "${WORK}/app.gz"
gzip -t "${WORK}/app.gz"
gzip -dc "${WORK}/app.gz" > "${WORK}/public/index.html"
for asset in icon.svg manifest.json sw.js; do
  curl -fsSL "${REPO_RAW}/deploy/${asset}.b64" | tr -d '\n\r ' | base64 -d > "${WORK}/public/${asset}"
done
printf 'Recovered app bytes: '; wc -c < "${WORK}/public/index.html"
sha256sum "${WORK}/app.gz" "${WORK}/public/index.html"
