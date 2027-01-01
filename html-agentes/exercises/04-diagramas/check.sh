#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
R="python3 scripts/revisar.py"
if pre_mode; then
  title "04 · Antes de empezar"
  check "el repo de práctica está en $LAB (ejercicio 01)" "haz el paso 1 del 01" git -C $LAB rev-parse -q --verify main
  check "hay Chrome o Chromium (revisar.py mide los textos con él)" "instala chromium o google-chrome" \
    bash -c "command -v google-chrome || command -v chromium || command -v chromium-browser"
  pre_done
fi

title "04 · Diagramas e ilustraciones"
check "el diagrama pasa (formas con significado, fallo, leyenda, un panel por paso y ningún texto fuera de su forma)" \
  "paso 2: $R diagrama $LAB/salida/diagrama.html --repo $LAB" \
  bash -c "$R diagrama $LAB/salida/diagrama.html --repo $LAB >/dev/null"
check "las figuras pasan (cada SVG funciona suelto y tiene su botón)" \
  "paso 4: $R figuras $LAB/salida/figuras.html" \
  bash -c "$R figuras $LAB/salida/figuras.html >/dev/null"
summary
