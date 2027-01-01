#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "08 · Antes de empezar"
  pre_rust
  pre_nuevo resumen
  pre_done
fi

# La salida de tu programa es idéntica a la del script de Python (el oráculo)
igual_que_python() {
  diff <(python3 "$LAB/../referencia/logstats.py" "$LAB/accesos.log" --top 3) \
       <(cd "$LAB/resumen" && cargo run -q -- ../accesos.log 2>/dev/null) >/dev/null
}

title "08 · Colecciones e iteradores"
check "existe el proyecto lab/resumen" "paso 1: cargo new lab/resumen (desde rust/)" proyecto resumen
check "existe el log de mil líneas lab/accesos.log" "paso 1: python3 referencia/genera-log.py 1000 > lab/accesos.log" test -f "$LAB/accesos.log"
check "cuenta las IP distintas con un HashSet" "paso 5: collect() en un HashSet<&str>" \
  salida resumen "ips únicas: 188" ../accesos.log
check "ordena las rutas más pedidas" "pasos 6 y 7: HashMap con entry() y sort_by" \
  salida resumen "       136  /static/style.css" ../accesos.log
check "da la misma salida que el script de Python" "paso 7: compara con diff y revisa el orden de las líneas" igual_que_python
check "clippy no da avisos" "lee el aviso con: cargo clippy" sin_avisos resumen
summary
