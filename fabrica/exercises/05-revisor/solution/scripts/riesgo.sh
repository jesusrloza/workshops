#!/usr/bin/env bash
# Riesgo de un cambio según las rutas que toca: mismas rutas, mismo nivel, sin opinar.
# alto: 2 personas · medio: 1 persona · bajo: basta la evidencia del PR. Uso: bash scripts/riesgo.sh [base] [rama]
cd "$(dirname "$0")/.."
base=${1:-main}; rama=${2:-HEAD}
nivel=0; motivo=""
while read -r f; do
  case "$f" in
    src/multas.ts|src/db.ts|specs/*|tests/aceptacion/*|scripts/*|.claude/*|CLAUDE.md|REVIEW.md) n=2 ;;
    src/*|public/*|tests/*|package.json) n=1 ;;
    *) n=0 ;;
  esac
  if [ $n -gt $nivel ]; then nivel=$n; motivo=$f; fi
done < <(git diff --name-only "$base...$rama")
nombre=(bajo medio alto)
echo "riesgo: ${nombre[$nivel]}${motivo:+ (por $motivo)} · personas que revisan: $nivel"
