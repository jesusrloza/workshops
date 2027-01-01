#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "02 · Antes de empezar"
  pre_rust
  pre_nuevo hola
  pre_done
fi

title "02 · Hola, Cargo"
check "existe el proyecto lab/hola" "paso 1: cargo new lab/hola (desde rust/)" proyecto hola
check "sin argumentos saluda al mundo" "paso 7: el programa lee env::args()" salida hola "¡Hola, mundo!"
check "con un argumento saluda a esa persona" "paso 7: cargo run -- Ana" salida hola "¡Hola, Ana!" Ana
check "el código está formateado" "paso 6: cargo fmt" formateado hola
check "clippy no da avisos" "paso 8: cambia len() == 0 por is_empty()" sin_avisos hola
check "existe el binario de release" "paso 9: cargo build --release" test -x "$LAB/hola/target/release/hola"
summary
