#!/usr/bin/env bash
# Rellena respuestas.txt con los valores reales de tu máquina (lo usa el probador del taller).
# Uso: bash exercises/01-tu-maquina/solution/respuestas.sh > exercises/01-tu-maquina/respuestas.txt
source "$(dirname "$0")/../mi-red.sh"
cat <<FIN
interfaz = $(mi_interfaz)
ip = $(mi_ip)
prefijo = $(mi_prefijo)
gateway = $(mi_gateway)
mac_gateway = $(mi_mac_gateway)
dns = $(mis_dns | head -1)
puerto_local = $(mis_puertos_locales | head -1)
FIN
