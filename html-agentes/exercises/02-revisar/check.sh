#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
R="python3 scripts/revisar.py"
if pre_mode; then
  title "02 · Antes de empezar"
  check "el repo de práctica está en $LAB, con la rama podio (ejercicio 01)" "haz el paso 1 del 01" \
    bash -c "git -C $LAB rev-parse -q --verify podio >/dev/null"
  pre_done
fi

title "02 · Revisar"
check "la revisión pasa (cada nota con severidad y una línea que el PR cambia)" \
  "paso 2: $R revision $LAB/salida/revision.html --repo $LAB" \
  bash -c "$R revision $LAB/salida/revision.html --repo $LAB >/dev/null"
check "alguna nota bloquea o pide ojo en el cliente (donde está el fallo del podio)" \
  "paso 3: ¿encontró el fallo del marcador? si no, pídeselo con el ticket #15" \
  bash -c "grep -Eq 'data-severidad=\"(bloquea|ojo)\"[^>]*data-archivo=\"public/index.html\"|data-archivo=\"public/index.html\"[^>]*data-severidad=\"(bloquea|ojo)\"' $LAB/salida/revision.html"
check "la explicación pasa (recorre todos los archivos, en orden, y dice dónde fijarse)" \
  "paso 4: $R explicacion $LAB/salida/explicacion.html --repo $LAB" \
  bash -c "$R explicacion $LAB/salida/explicacion.html --repo $LAB >/dev/null"
summary
