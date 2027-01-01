#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "03 · Antes de empezar"
  pre_rust
  pre_nuevo tipos
  pre_done
fi

title "03 · Variables y tipos"
check "existe el proyecto lab/tipos" "paso 1: cargo new lab/tipos (desde rust/)" proyecto tipos
check "desestructura la tupla de la petición" "paso 9" salida tipos "GET /index.html → 200 (5120 bytes)"
check "lee fuera del array con get(), sin pánico" "paso 10: estados.get(i)" salida tipos "estados.get(4) = None"
check "clippy no da avisos" "lee el aviso con: cargo clippy" sin_avisos tipos
summary
