#!/usr/bin/env bash
# Prueba diferencial: el script de Python es el oráculo de tu programa en Rust.
# Uso (desde rust/):
#   bash exercises/11-migracion/diferencial.sh            compara la salida con varios logs y opciones
#   bash exercises/11-migracion/diferencial.sh -q         lo mismo, sin mostrar nada; solo el código de salida
#   bash exercises/11-migracion/diferencial.sh --lineas LOG   dice qué líneas de LOG acepta uno y rechaza el otro
cd "$(dirname "$0")/../.." || exit 2
PY=(python3 referencia/logstats.py)
RS=lab/logstats/target/release/logstats
(cd lab/logstats && cargo build -q --release) || { echo "lab/logstats no compila"; exit 2; }

if [[ $1 == --lineas ]]; then
  n=0
  while IFS= read -r linea; do
    n=$((n + 1))
    py=$(printf '%s\n' "$linea" | "${PY[@]}" /dev/stdin | sed -n 1p)
    rs=$(printf '%s\n' "$linea" | "$RS" /dev/stdin 2>/dev/null | sed -n 1p)
    veredicto() { [[ $1 == "peticiones: 1" ]] && echo válida || echo inválida; }
    [[ $py == "$rs" ]] || echo "línea $n: Python dice $(veredicto "$py"), Rust dice $(veredicto "$rs")"
  done < "$2"
  exit 0
fi

# Un log de 400 líneas con un error: 0.25 % pone a prueba el redondeo
redondeo=$(mktemp)
trap 'rm -f "$redondeo"' EXIT
head -n 400 lab/grande.log | sed '1s/" [0-9][0-9][0-9] /" 500 /; 2,$s/" [0-9][0-9][0-9] /" 200 /' > "$redondeo"

fallos=0
caso() {  # caso NOMBRE LOG [OPCIONES…]
  local nombre=$1; shift
  if diff <("${PY[@]}" "$@" 2>/dev/null) <("$RS" "$@" 2>/dev/null) > /dev/null; then
    [[ $Q ]] || echo "  ✔ $nombre"
  else
    fallos=$((fallos + 1))
    [[ $Q ]] || { echo "  ✘ $nombre"; diff <("${PY[@]}" "$@" 2>/dev/null) <("$RS" "$@" 2>/dev/null) | sed 's/^/      /'; }
  fi
}
[[ $1 == -q ]] && Q=1
caso "log vacío"                    /dev/null
caso "casos raros"                  lab/casos.log
caso "casos raros, --top 1"         lab/casos.log --top 1
caso "redondeo (0.25 %)"            "$redondeo"
caso "un millón de líneas"          lab/grande.log
caso "un millón, --top 0"           lab/grande.log --top 0
caso "un millón, --top 20"          lab/grande.log --top 20
[[ $Q ]] || { ((fallos)) && echo "$fallos caso(s) distintos" || echo "Todo igual que Python"; }
((fallos == 0))
