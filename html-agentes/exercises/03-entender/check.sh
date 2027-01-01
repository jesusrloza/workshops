#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
R="python3 scripts/revisar.py"
if pre_mode; then
  title "03 · Antes de empezar"
  check "el repo de práctica está en $LAB (ejercicio 01)" "haz el paso 1 del 01" git -C $LAB rev-parse -q --verify main
  pre_done
fi

title "03 · Entender código"
check "el mapa pasa (cajas con su archivo, camino marcado y recorrido en orden)" \
  "paso 2: $R mapa $LAB/salida/mapa.html --repo $LAB" \
  bash -c "$R mapa $LAB/salida/mapa.html --repo $LAB >/dev/null"
check "el recorrido pasa por los tres sitios: navegador, servidor y motor" \
  "paso 3: si falta uno, el mapa se saltó una parte del viaje" \
  bash -c "for f in public/index.html src/servidor.ts src/motor.ts; do grep -Eq \"data-paso=[^>]*data-archivo=\\\"\$f\\\"|data-archivo=\\\"\$f\\\"[^>]*data-paso=\" $LAB/salida/mapa.html || exit 1; done"
summary
