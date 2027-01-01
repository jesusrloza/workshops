#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "04 · Antes de empezar"
  pre_rust
  pre_nuevo funciones
  pre_done
fi

title "04 · Funciones y control de flujo"
check "existe el proyecto lab/funciones" "paso 1: cargo new lab/funciones (desde rust/)" proyecto funciones
check "clasifica los estados con match" "pasos 5 y 6: clase() con un brazo _" salida funciones "404  error del cliente"
check "suma los bytes y los muestra legibles" "pasos 7 y 8: el for y legible()" salida funciones "bytes:      7.6 KiB"
check "cuenta los errores" "paso 7: if es_error(estado)" salida funciones "errores:    2"
check "clippy no da avisos" "lee el aviso con: cargo clippy" sin_avisos funciones
summary
