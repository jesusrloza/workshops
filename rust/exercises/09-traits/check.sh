#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "09 · Antes de empezar"
  pre_rust
  pre_nuevo informe
  pre_done
fi

MAIN=$LAB/informe/src/main.rs
en_main()    { grep -qE -- "$1" "$MAIN"; }
sin_descripcion() { ! grep -q 'descripcion' "$MAIN"; }
igual_que_python() {
  diff <(python3 "$LAB/../referencia/logstats.py" "$LAB/accesos.log" --top 3) \
       <(cd "$LAB/informe" && cargo run -q -- ../accesos.log 2>/dev/null) >/dev/null
}

title "09 · Traits y genéricos"
check "existe el proyecto lab/informe" "paso 1: cargo new lab/informe (desde rust/)" proyecto informe
check "existen los logs lab/accesos.log y lab/mixto.log" "paso 1: genera-log.py y los dos echo" \
  test -f "$LAB/accesos.log" -a -f "$LAB/mixto.log"
check "ErrorLinea se muestra con Display" "paso 3: impl fmt::Display for ErrorLinea" \
  salida_error informe "línea 4: faltan campos (tiene 1 de 10)" ../mixto.log
check "ya no queda el método descripcion" "paso 3: Display lo sustituye; bórralo" sin_descripcion
check "ErrorLinea implementa Error" "paso 5: #[derive(Debug)] y impl Error for ErrorLinea {}" en_main 'impl (std::error::)?Error for ErrorLinea'
check "el resumen se muestra con Display" "paso 6: impl fmt::Display for Resumen" en_main 'impl (fmt::|std::fmt::)?Display for Resumen'
check "contar es genérica" "paso 8: fn contar<T: Eq + Hash>" en_main 'fn contar<T'
check "da la misma salida que el script de Python" "paso 8: ¿quitaste la línea de \"basura\" del paso 4?" igual_que_python
check "clippy no da avisos" "lee el aviso con: cargo clippy" sin_avisos informe
summary
