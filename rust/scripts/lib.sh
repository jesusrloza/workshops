#!/usr/bin/env bash
# Funciones de los check.sh de este taller.
# Uso: source "$(dirname "$0")/../../scripts/lib.sh"
# Lo común (check, title, summary, pre_mode, pre_done…) está en _shared/lib/check.sh.
source "$(dirname "${BASH_SOURCE[0]}")/../../_shared/lib/check.sh"

# Los proyectos que creas viven en rust/lab/ (Git los ignora)
LAB=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/lab
RUST_MIN=1.85.0   # la primera versión con la edición 2024

has_cmd()     { command -v "$1" >/dev/null; }
rust_reciente() { local v; v=$(rustc --version | awk '{print $2}'); [[ $(printf '%s\n' "$RUST_MIN" "$v" | sort -V | head -1) == "$RUST_MIN" ]]; }
proyecto()    { [[ -f $LAB/$1/Cargo.toml ]]; }
no_proyecto() { [[ ! -e $LAB/$1 ]]; }
# salida PROYECTO TEXTO [ARGS…]: `cargo run` con esos argumentos imprime TEXTO
salida()      { local p=$1 t=$2; shift 2; (cd "$LAB/$p" && cargo run -q -- "$@" 2>/dev/null) | grep -qF -- "$t"; }
# salida_error PROYECTO TEXTO [ARGS…]: lo mismo, pero en la salida de errores (eprintln!, el Error: de main)
salida_error() { local p=$1 t=$2; shift 2; (cd "$LAB/$p" && cargo run -q -- "$@" 2>&1 >/dev/null) | grep -qF -- "$t"; }
sin_avisos()  { (cd "$LAB/$1" && cargo clippy -q -- -D warnings); }
formateado()  { (cd "$LAB/$1" && cargo fmt --check); }

pre_rust() {
  check "cargo está en el PATH" "haz el ejercicio 01; si ya instalaste Rust, abre otra terminal o: source ~/.cargo/env" has_cmd cargo
}
pre_nuevo() { check "no existe ya lab/$1" "quedó de antes; bórralo (desde rust/):  rm -rf lab/$1" no_proyecto "$1"; }
