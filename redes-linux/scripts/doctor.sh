#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el taller de Redes Linux.  Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"

title "Podman"
check "podman está instalado" "sudo apt install podman" command -v podman
command -v podman >/dev/null && printf '    %sversión: %s%s\n' "$C_DIM" "$(podman --version)" "$C_0"
check "podman responde (podman info)" "ejecuta 'podman info' y lee el error" podman info
check "modo rootless (sin sudo)" "no uses sudo con podman en este taller" \
  test "$(podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null)" = "true"
check "backend de red netavark" "Podman 4+ con netavark (podman info --format '{{.Host.NetworkBackend}}')" \
  test "$(podman info --format '{{.Host.NetworkBackend}}' 2>/dev/null)" = "netavark"
check "$USER tiene rango en /etc/subuid" "sudo usermod --add-subuids 100000-165535 $USER" grep -q "^$USER:" /etc/subuid

title "Herramientas"
check "python3 instalado (lo usan algunos check.sh)" "sudo apt install python3" command -v python3
check "iproute2 en tu máquina (ejercicio 01)" "sudo apt install iproute2" command -v ip

title "Informativo"
if image_exists localhost/rl-net:1; then
  printf '  %s✔%s la imagen de los equipos (localhost/rl-net:1) ya está construida\n' "$C_OK" "$C_0"
else
  printf '  %s–%s aún no existe localhost/rl-net:1: la construyes en el ejercicio 00b, paso 2\n' "$C_DIM" "$C_0"
fi
if command -v tcpdump >/dev/null; then
  printf '  %s✔%s tcpdump en tu máquina: podrás capturar el tráfico de los switches desde fuera\n' "$C_OK" "$C_0"
else
  printf '  %s–%s tcpdump no está en tu máquina (opcional: sudo apt install tcpdump). Dentro de los equipos sí está.\n' "$C_DIM" "$C_0"
fi

summary "✅ Todo listo. Empieza por docs/index.html o exercises/00b-laboratorio/"
