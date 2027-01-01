#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "06 · Antes de empezar"
  pre_rust
  pre_nuevo registro
  pre_done
fi

title "06 · Structs, enums y match"
check "existe el proyecto lab/registro" "paso 1: cargo new lab/registro (desde rust/)" proyecto registro
check "convierte una línea del log en una Peticion" "paso 7: Peticion::desde_linea" \
  salida registro "10.0.0.9 GET /no-existe → ErrorCliente: error del cliente"
check "descarta las líneas inválidas con None" "paso 7: el brazo None del match" \
  salida registro "inválida: esto no es una línea de log"
check "clippy no da avisos" "lee el aviso con: cargo clippy" sin_avisos registro
summary
