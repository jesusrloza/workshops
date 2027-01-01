#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "05 · Antes de empezar"
  pre_rust
  pre_nuevo prestamos
  pre_done
fi

title "05 · Ownership y borrowing"
check "existe el proyecto lab/prestamos" "paso 1: cargo new lab/prestamos (desde rust/)" proyecto prestamos
check "compila: ningún préstamo sobrevive a su dueño" "paso 11: m necesita su propia copia (to_string)" \
  bash -c "cd '$LAB/prestamos' && cargo build -q 2>/dev/null"
check "extrae el método de la petición" "pasos 9 a 11: metodo(&peticion)" salida prestamos "método: GET"
check "clippy no da avisos" "lee el aviso con: cargo clippy" sin_avisos prestamos
summary
