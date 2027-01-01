#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
R="python3 scripts/revisar.py"
if pre_mode; then
  title "05 · Antes de empezar"
  check "el repo de práctica está en $LAB (ejercicio 01)" "haz el paso 1 del 01" git -C $LAB rev-parse -q --verify main
  check "hay Chrome o Chromium (revisar.py reproduce la animación con él)" "instala chromium o google-chrome" \
    bash -c "command -v google-chrome || command -v chromium || command -v chromium-browser"
  pre_done
fi

title "05 · Prototipos y animación"
check "la animación pasa (easing intercambiable, CSS final, se mueve y respeta el movimiento reducido)" \
  "paso 2: $R animacion $LAB/salida/animacion.html" \
  bash -c "$R animacion $LAB/salida/animacion.html >/dev/null"
check "el prototipo pasa (sin librerías, se entra con el teclado y dice qué decidió, qué dejó fuera y qué pregunta)" \
  "paso 4: $R prototipo $LAB/salida/prototipo.html --repo $LAB" \
  bash -c "$R prototipo $LAB/salida/prototipo.html --repo $LAB >/dev/null"
check "los prototipos no tocaron el juego (public/ y src/ sin cambios)" \
  "un prototipo desechable no cambia el código: git -C $LAB checkout -- public src" \
  bash -c "git -C $LAB diff --quiet -- public src"
summary
