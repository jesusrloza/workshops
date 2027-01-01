#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "01 · Antes de empezar"
  check "curl instalado" "Ubuntu/Debian: sudo apt install curl" has_cmd curl
  check "un enlazador de C (cc)" "Ubuntu/Debian: sudo apt install build-essential (ver el paso 1)" has_cmd cc
  pre_done
fi

title "01 · Instalación"
check "rustup, cargo y rustc están en el PATH" "paso 1; si ya instalaste, abre otra terminal o: source ~/.cargo/env" \
  bash -c 'command -v rustup && command -v cargo && command -v rustc'
check "Rust $RUST_MIN o más reciente (edición 2024)" "paso 4: rustup update" rust_reciente
check "hay una toolchain por defecto" "paso 2: rustup default stable" rustup default
check "componentes clippy y rustfmt" "paso 3: rustup component add clippy rustfmt" \
  bash -c 'rustup component list --installed | grep -q ^clippy && rustup component list --installed | grep -q ^rustfmt'
check "rust-analyzer y rust-src (para el editor)" "paso 5: rustup component add rust-analyzer rust-src" \
  bash -c 'rustup component list --installed | grep -q ^rust-analyzer && rustup component list --installed | grep -q ^rust-src'
check "la documentación offline (rust-docs)" "rustup component add rust-docs" \
  bash -c 'rustup component list --installed | grep -q ^rust-docs'
summary
