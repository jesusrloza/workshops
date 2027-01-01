#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
D=/tmp/lab-shell

if pre_mode; then
  title "00b · Antes de empezar"
  pre_podman
  check "tienes nano (si no, vale tu editor gráfico)" "sudo apt install nano" command -v nano
  pre_done
fi

title "00b · Shell mínima"
check "existe la carpeta $D (paso 7)" "mkdir -p $D" test -d "$D"
check "notas.txt tiene 'uno' y 'dos', en ese orden (paso 7)" "echo uno > $D/notas.txt; echo dos >> $D/notas.txt" \
  test "$(cat "$D/notas.txt" 2>/dev/null)" = $'uno\ndos'
check "reloj.txt tiene 3 'tic' (paso 8)" "redirige el bucle con > $D/reloj.txt" \
  test "$(grep -c '^tic [0-9][0-9]:[0-9][0-9]:[0-9][0-9]$' "$D/reloj.txt" 2>/dev/null)" = 3
check "las 3 horas de reloj.txt son distintas: comillas simples (paso 8)" \
  "con comillas dobles el reloj se congela: usa sh -c '…'" \
  test "$(sort -u "$D/reloj.txt" 2>/dev/null | wc -l)" = 3
check "version.txt tiene la versión de Alpine, escrita desde tu máquina (paso 9)" \
  "el > debe ir FUERA de las comillas" grep -q '^3\.22' "$D/version.txt"
check "editaste nota.md (paso 10)" "nano $D/nota.md, escribe algo, Ctrl-O, Ctrl-X" test -s "$D/nota.md"
summary "🎉 ¡Listo! Ya hablas el idioma de los comandos del taller. Sigue con el 01."
