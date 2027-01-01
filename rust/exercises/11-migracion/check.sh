#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "11 · Antes de empezar"
  pre_rust
  check "está /usr/bin/time (para medir la memoria)" "instálalo: sudo apt install time (Debian/Ubuntu) o sudo dnf install time (Fedora)" test -x /usr/bin/time
  pre_done
fi

P=$LAB/logstats
pruebas_ok() { (cd "$P" && cargo test -q >/dev/null 2>&1); }
igual_que_python() { bash "$(dirname "$0")/diferencial.sh" -q; }
poca_memoria() {  # menos de 50 MB con el log de un millón de líneas
  local f kb
  f=$(mktemp)
  /usr/bin/time -f '%M' -o "$f" "$P/target/release/logstats" "$LAB/grande.log" >/dev/null 2>&1
  kb=$(tail -n 1 "$f"); rm -f "$f"
  [[ $kb =~ ^[0-9]+$ ]] && ((kb < 51200))
}

title "11 · La migración"
check "existe el proyecto lab/logstats" "paso 1: el comando test -d … lo recupera" proyecto logstats
check "existen lab/casos.log y lab/grande.log" "paso 1: cp de casos.log y genera-log.py 1000000" \
  test -f "$LAB/casos.log" -a -f "$LAB/grande.log"
check "regex es una dependencia" "paso 4: cargo add regex" grep -q '^regex' "$P/Cargo.toml"
check "las pruebas pasan" "pasos 4 y 6: cargo test (¿cambiaste las pruebas de Corta y de resumir?)" pruebas_ok
check "la prueba diferencial sale igual que Python" "paso 4: bash exercises/11-migracion/diferencial.sh" igual_que_python
check "resumir lee por partes (BufRead)" "paso 6: resumir(lector: impl BufRead, …)" grep -q 'BufRead' "$P/src/lib.rs"
check "un millón de líneas con menos de 50 MB de memoria" "paso 6: no guardes el texto ni las peticiones" poca_memoria
check "clippy no da avisos" "lee el aviso con: cargo clippy --all-targets" sin_avisos logstats
summary
