#!/usr/bin/env bash
# Revisa que tu máquina esté lista para el laboratorio.
# Uso: bash scripts/doctor.sh
source "$(dirname "$0")/lib.sh"

title "Podman"
check "podman está instalado" "sudo apt install podman" command -v podman
if command -v podman >/dev/null; then
  printf '    %sversión: %s%s\n' "$C_DIM" "$(podman --version)" "$C_0"
fi
check "podman responde (podman info)" "ejecuta 'podman info' y lee el error" podman info
check "modo rootless (sin sudo)" "no uses sudo con podman en este lab" \
  test "$(podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null)" = "true"

title "User namespaces (rootless)"
check "$USER tiene rango en /etc/subuid" "sudo usermod --add-subuids 100000-165535 $USER" grep -q "^$USER:" /etc/subuid
check "$USER tiene rango en /etc/subgid" "sudo usermod --add-subgids 100000-165535 $USER" grep -q "^$USER:" /etc/subgid

title "Herramientas extra"
check "podman-compose instalado (ejercicio 10)" "sudo apt install podman-compose" command -v podman-compose
check "curl instalado (para los check.sh)" "sudo apt install curl" command -v curl
check "systemd de usuario activo (ejercicio 11)" "necesitas una sesión de systemd --user" systemctl --user is-system-running
check "red: se puede llegar a docker.io" "revisa tu conexión o proxy" \
  curl -sS --max-time 8 -o /dev/null https://registry-1.docker.io/v2/

title "Informativo"
printf '    backend de red:     %s\n' "$(podman info --format '{{.Host.NetworkBackend}}' 2>/dev/null)"
printf '    cgroups:            %s\n' "$(podman info --format '{{.Host.CgroupsVersion}}' 2>/dev/null)"
printf '    storage driver:     %s\n' "$(podman info --format '{{.Store.GraphDriverName}}' 2>/dev/null)"
printf '    puerto sin root mín: %s\n' "$(cat /proc/sys/net/ipv4/ip_unprivileged_port_start 2>/dev/null)"
printf '    linger:             %s\n' "$(loginctl show-user "$USER" -p Linger --value 2>/dev/null)"

summary "✅ Todo listo. Empieza por docs/index.html o exercises/01-alpine-interactivo/"
