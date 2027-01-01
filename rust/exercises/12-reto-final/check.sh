#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "12 · Antes de empezar"
  pre_rust
  pre_done
fi

P=$LAB/logstats
python_con_clases() { python3 "$LAB/logstats.py" "$LAB/accesos.log" --clases | grep -q '^  2xx '; }
prueba_unitaria()   { (cd "$P" && cargo test -q por_clase 2>/dev/null | grep -q 'test result: ok. 1 passed'); }
todo_en_verde()     { bash "$(dirname "$0")/prueba.sh" -q; }

title "12 · Reto final"
check "existe el proyecto lab/logstats" "paso 1: el comando test -d … lo recupera" proyecto logstats
check "existen lab/logstats.py, lab/accesos.log y lab/casos.log" "paso 1: los tres cp y genera-log.py" \
  test -f "$LAB/logstats.py" -a -f "$LAB/accesos.log" -a -f "$LAB/casos.log"
check "tu Python entiende --clases" "paso 3: imprime «por clase:» y una línea por clase" python_con_clases
check "hay una prueba por_clase y pasa" "pasos 4 y 5: #[test] fn por_clase() en lib.rs" prueba_unitaria
check "las pruebas del reto están en verde" "pasos 3 y 5: bash exercises/12-reto-final/prueba.sh" todo_en_verde
check "clippy no da avisos" "lee el aviso con: cargo clippy --all-targets" sin_avisos logstats
summary
