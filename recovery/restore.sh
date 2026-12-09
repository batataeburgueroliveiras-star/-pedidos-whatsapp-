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
# Recreate the exact 36 static binary chunks used by the deployed service worker.
for group in 00-07 08-15 16-23 24-31 32-35; do
  first="${group%-*}"; last="${group#*-}"
  for ((i=10#${first}; i<=10#${last}; i++)); do
    offset=$(( (i - 10#${first}) * 1600 ))
    name="$(printf '%02d' "$i")"
    start=$((10#${first}))
    sed -n '1p' /dev/null >/dev/null
    python3 -c 'import pathlib,sys; data=pathlib.Path(sys.argv[1]).read_text().strip(); i=int(sys.argv[2]); first=int(sys.argv[3]); print(data[(i-first)*1600:(i-first+1)*1600],end="")' "${WORK}/parts/batch-${group}.txt" "$i" "$start" | base64 -d > "${WORK}/public/app-part-${name}.bin"
  done
done
for asset in icon.svg manifest.json sw.js; do
  curl -fsSL "${REPO_RAW}/deploy/${asset}.b64" | tr -d '\n\r ' | base64 -d > "${WORK}/public/${asset}"
done
printf 'Recovered app bytes: '; wc -c < "${WORK}/public/index.html"
printf 'Recovered chunks: '; find "${WORK}/public" -maxdepth 1 -name 'app-part-*.bin' | wc -l
sha256sum "${WORK}/app.gz" "${WORK}/public/index.html"
