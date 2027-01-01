#!/usr/bin/env bash
# Funciones comunes de los check.sh de todos los talleres.
# Cada taller tiene su scripts/lib.sh, que hace source de este archivo y añade sus propias funciones.
#      bash exercises/NN-*/check.sh         → verifica el ejercicio terminado
#      bash exercises/NN-*/check.sh --pre   → comprueba que puedes empezarlo

LAB_ARGS="$*"

if [[ -t 1 ]]; then
  C_OK=$'\e[32m'; C_FAIL=$'\e[31m'; C_HINT=$'\e[33m'; C_DIM=$'\e[2m'; C_B=$'\e[1m'; C_0=$'\e[0m'
else
  C_OK=; C_FAIL=; C_HINT=; C_DIM=; C_B=; C_0=
fi

PASS=0
FAILS=0

title() { printf '\n%s== %s ==%s\n' "$C_B" "$*" "$C_0"; }

# check "descripción" "pista si falla" comando [args...]
check() {
  local desc=$1 hint=$2; shift 2
  if "$@" >/dev/null 2>&1; then
    printf '  %s✔%s %s\n' "$C_OK" "$C_0" "$desc"; PASS=$((PASS + 1))
  else
    printf '  %s✘%s %s\n' "$C_FAIL" "$C_0" "$desc"
    printf '    %s↳ pista: %s%s\n' "$C_HINT" "$hint" "$C_0"; FAILS=$((FAILS + 1))
  fi
}

# Helpers de consulta genéricos
http_contains()    { curl -fsS --max-time 5 "$1" | grep -q -- "$2"; }
file_exists()      { [[ -f "$1" ]]; }

# summary ["mensaje de éxito"]
summary() {
  local okmsg=${1:-🎉 ¡Ejercicio completado!}
  printf '\n%sResultado:%s %d correctas, %d pendientes\n' "$C_B" "$C_0" "$PASS" "$FAILS"
  if (( FAILS == 0 )); then
    printf '%s%s%s\n' "$C_OK" "$okmsg" "$C_0"
  else
    if pre_mode; then
      printf '%sResuelve lo pendiente (las pistas dicen cómo) y vuelve a ejecutar con --pre.%s\n' "$C_DIM" "$C_0"
    else
      printf '%sSigue los pasos del README y vuelve a ejecutar este script.%s\n' "$C_DIM" "$C_0"
    fi
  fi
  (( FAILS == 0 ))
}

# ------------------------------------------------------------------------------
# Modo "antes de empezar":  bash exercises/NN-*/check.sh --pre
# Comprueba que nada de ejercicios anteriores estorba (puertos, nombres) y que
# existe lo que el ejercicio necesita (imágenes de ejercicios previos, herramientas).
#
#   if pre_mode; then
#     title "04 · Antes de empezar"
#     pre_port 8080
#     pre_name lab-web
#     pre_done
#   fi
# ------------------------------------------------------------------------------
pre_mode() { [[ ${LAB_ARGS:-} == *--pre* ]]; }

# ¿Hay algo escuchando en el puerto? (sin depender de ss/netstat)
port_busy() { timeout 1 bash -c "</dev/tcp/127.0.0.1/$1" 2>/dev/null; }

port_free() { ! port_busy "$1"; }

pre_done() {
  summary "✅ Todo listo: puedes empezar el ejercicio."
  exit $?
}
