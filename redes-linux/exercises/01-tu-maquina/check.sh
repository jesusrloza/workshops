#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
source "$(dirname "$0")/mi-red.sh"
R="$(dirname "$0")/respuestas.txt"
if pre_mode; then
  title "01 · Antes de empezar"
  check "ip instalado (iproute2)" "sudo apt install iproute2" command -v ip
  check "ss instalado (iproute2)" "sudo apt install iproute2" command -v ss
  pre_done
fi

title "01 · Tu máquina en la red"
check "existe respuestas.txt" "paso 8:  cp exercises/01-tu-maquina/respuestas.plantilla exercises/01-tu-maquina/respuestas.txt" file_exists "$R"
if [[ -z $(mi_interfaz) ]]; then
  printf '  %s!%s tu máquina no tiene ruta por defecto (¿sin red?): conéctate y vuelve a ejecutar\n' "$C_HINT" "$C_0"
  FAILS=$((FAILS + 1)); summary; exit
fi
igual()    { [[ ${1,,} == "${2,,}" && -n $1 ]]; }
en_lista() { [[ -n $1 ]] && grep -qixF -- "$1" <<<"$2"; }
check "interfaz de salida ($(respuesta "$R" interfaz))" "paso 3: la que aparece tras 'dev' en la ruta default" \
  igual "$(respuesta "$R" interfaz)" "$(mi_interfaz)"
check "tu IPv4 ($(respuesta "$R" ip))" "paso 2: la dirección de esa interfaz, sin el /…" igual "$(respuesta "$R" ip)" "$(mi_ip)"
check "su prefijo ($(respuesta "$R" prefijo))" "paso 2: el número tras la / (solo el número)" \
  igual "$(respuesta "$R" prefijo | tr -d /)" "$(mi_prefijo)"
check "gateway ($(respuesta "$R" gateway))" "paso 3: la IP tras 'via' en la ruta default" igual "$(respuesta "$R" gateway)" "$(mi_gateway)"
check "MAC del gateway ($(respuesta "$R" mac_gateway))" "paso 5: ip neigh show $(mi_gateway)  (si no sale, haz antes ping -c1 $(mi_gateway))" \
  igual "$(respuesta "$R" mac_gateway)" "$(mi_mac_gateway)"
check "un DNS que usas ($(respuesta "$R" dns))" "paso 7: /etc/resolv.conf o resolvectl dns" en_lista "$(respuesta "$R" dns)" "$(mis_dns)"
if [[ -n $(mis_puertos_locales) ]]; then
  check "un puerto que solo escucha en local ($(respuesta "$R" puerto_local))" "paso 6: ss -tln, líneas con 127.x o [::1]" \
    en_lista "$(respuesta "$R" puerto_local)" "$(mis_puertos_locales)"
fi
summary
