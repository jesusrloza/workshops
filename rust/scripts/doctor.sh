#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el taller.  Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"
title "Herramientas"
check "curl instalado (para descargar rustup)" "Ubuntu/Debian: sudo apt install curl" has_cmd curl
check "un enlazador de C (cc)" "Ubuntu/Debian: sudo apt install build-essential · Fedora: sudo dnf install gcc · macOS: xcode-select --install" has_cmd cc
check "rustup en el PATH" "ejercicio 01, paso 1; si ya lo instalaste: source ~/.cargo/env" has_cmd rustup
check "cargo en el PATH" "ejercicio 01, paso 1" has_cmd cargo
check "Rust $RUST_MIN o más reciente" "rustup update" rust_reciente
summary "✅ Todo listo. Empieza por docs/index.html"
