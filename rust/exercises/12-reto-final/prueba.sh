#!/usr/bin/env bash
# Las pruebas del reto final: tu Python (lab/logstats.py) es el oráculo de tu Rust,
# y sin --clases debe seguir haciendo lo mismo que el script original.
# Uso (desde rust/):  bash exercises/12-reto-final/prueba.sh [-q]
cd "$(dirname "$0")/../.." || exit 2
[[ $1 == -q ]] && Q=1
ORIGINAL=(python3 referencia/logstats.py)
PY=(python3 lab/logstats.py)
RS=lab/logstats/target/release/logstats
(cd lab/logstats && cargo build -q --release) || { echo "lab/logstats no compila"; exit 2; }

fallos=0
compara() {  # compara NOMBRE "PROGRAMA A" "PROGRAMA B" LOG [OPCIONES…]
  local nombre=$1 a=$2 b=$3; shift 3
  if diff <($a "$@" 2>/dev/null) <($b "$@" 2>/dev/null) > /dev/null; then
    [[ $Q ]] || echo "  ✔ $nombre"
  else
    fallos=$((fallos + 1))
    [[ $Q ]] || { echo "  ✘ $nombre"; diff <($a "$@" 2>/dev/null) <($b "$@" 2>/dev/null) | sed 's/^/      /'; }
  fi
}
[[ $Q ]] || echo "Python sin --clases, igual que el original:"
compara "accesos.log"             "${ORIGINAL[*]}" "${PY[*]}" lab/accesos.log
compara "casos.log, --top 2"      "${ORIGINAL[*]}" "${PY[*]}" lab/casos.log --top 2
[[ $Q ]] || echo "Rust igual que Python:"
compara "log vacío, --clases"     "${PY[*]}" "$RS" /dev/null --clases
compara "casos.log, --clases"     "${PY[*]}" "$RS" lab/casos.log --clases
compara "accesos.log, --clases"   "${PY[*]}" "$RS" lab/accesos.log --clases
compara "--top 3 --clases"        "${PY[*]}" "$RS" lab/accesos.log --top 3 --clases
compara "sin --clases"            "${PY[*]}" "$RS" lab/accesos.log
[[ $Q ]] || { ((fallos)) && echo "$fallos caso(s) distintos" || echo "Todo en verde"; }
((fallos == 0))
