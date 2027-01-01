#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "10 · Antes de empezar"
  pre_rust
  pre_nuevo logstats
  pre_done
fi

P=$LAB/logstats
pruebas_ok()   { (cd "$P" && cargo test -q --lib >/dev/null 2>&1); }
hay_doc_tests() { (cd "$P" && cargo test --doc 2>&1 | grep -qE 'test result: ok\. [1-9]'); }
igual_que_python() {  # $@: opciones para los dos programas
  diff <(python3 "$LAB/../referencia/logstats.py" "$LAB/accesos.log" "$@") \
       <(cd "$P" && cargo run -q -- ../accesos.log "$@" 2>/dev/null) >/dev/null
}

title "10 · Módulos, crates y pruebas"
check "existe el proyecto lab/logstats" "paso 1: cargo new lab/logstats (desde rust/)" proyecto logstats
check "la lógica está en la biblioteca, src/lib.rs" "pasos 2 y 3: mueve todo menos main a src/lib.rs" test -f "$P/src/lib.rs"
check "Peticion vive en su módulo, src/peticion.rs" "paso 4: mod peticion; en lib.rs" test -f "$P/src/peticion.rs"
check "las pruebas unitarias pasan" "paso 5: cargo test" pruebas_ok
check "hay doc tests y pasan" "paso 6: un ejemplo con \`\`\` en el /// de una función pub" hay_doc_tests
check "clap es una dependencia" "paso 7: cargo add clap --features derive" grep -q '^clap' "$P/Cargo.toml"
check "misma salida que Python sin opciones (top 5)" "paso 7: default_value_t = 5" igual_que_python
check "misma salida que Python con --top 3" "paso 7: #[arg(long)] en el campo top" igual_que_python --top 3
check "--top tres da un error" "paso 7: top debe ser un número (usize)" \
  salida_error logstats "invalid value 'tres'" ../accesos.log --top tres
check "clippy no da avisos" "lee el aviso con: cargo clippy --all-targets" sin_avisos logstats
summary
