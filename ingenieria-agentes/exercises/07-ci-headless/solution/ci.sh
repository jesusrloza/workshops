#!/usr/bin/env bash
# Lo mismo que ejecuta el CI, para correrlo también en local: bash scripts/ci.sh
# BASE: desde qué commit revisar la regla de los commits (por defecto, main).
set -euo pipefail
cd "$(dirname "$0")/.."

echo "▶ pruebas"
bun test 2>&1 | tail -n 3

echo "▶ compila"
bun build src/servidor.ts --target=bun --outdir="$(mktemp -d)" >/dev/null

echo "▶ ningún commit cambia tests/ y el código a la vez"
BASE=${BASE:-main}
if ! git rev-parse -q --verify "$BASE^{commit}" >/dev/null; then
  echo "  (sin base con la que comparar: se salta)"
  exit 0
fi
for c in $(git rev-list --no-merges "$BASE..HEAD"); do
  archivos=$(git show --name-only --format= "$c")
  if grep -q '^tests/' <<<"$archivos" && grep -qE '^(src|public)/' <<<"$archivos"; then
    echo "✘ $(git log -1 --format='%h %s' "$c"): cambia tests/ y el código en el mismo commit" >&2
    exit 1
  fi
done
echo "✔ todo en orden"
