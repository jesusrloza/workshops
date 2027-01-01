#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "07 · Antes de empezar"
  pre_rust
  pre_nuevo lector
  pre_done
fi

title "07 · Errores: Option y Result"
check "existe el proyecto lab/lector" "paso 1: cargo new lab/lector (desde rust/)" proyecto lector
check "existe el log de prueba lab/accesos.log" "paso 1: genera-log.py 5 y las dos líneas con echo" test -f "$LAB/accesos.log"
check "lee el log y suma las líneas válidas" "pasos 4 a 7: fs::read_to_string y desde_linea con Result" \
  salida lector "válidas: 5, bytes: 196433" ../accesos.log
check "dice qué falla en cada línea inválida" "pasos 6 y 7: map_err y eprintln! con descripcion()" \
  salida_error lector "línea 6: el estado no es un número: 2OO" ../accesos.log
check "el error del archivo dice qué archivo era" "paso 7: map_err(|e| format!(\"{ruta}: {e}\"))" \
  salida_error lector "../no-existe.log: " ../no-existe.log
check "clippy no da avisos" "lee el aviso con: cargo clippy" sin_avisos lector
summary
