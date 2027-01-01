#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "01 · Antes de empezar"
  check "bash disponible" "instala bash" command -v bash
  pre_done
fi

title "01 · Ejemplo"
check "algo que el ejercicio deja hecho" "qué paso lo hace" true
summary
