#!/usr/bin/env bash
# Funciones de los check.sh del taller de Podman.
# Uso: source "$(dirname "$0")/../../scripts/lib.sh"
# Lo común (check, title, summary, pre_mode, pre_done…) está en _shared/lib/check.sh.
source "$(dirname "${BASH_SOURCE[0]}")/../../_shared/lib/check.sh"

# Helpers de consulta
image_exists()     { podman image exists "$1"; }
container_exists() { podman container exists "$1"; }
container_running(){ [[ "$(podman inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" == "true" ]]; }
volume_exists()    { podman volume exists "$1"; }
network_exists()   { podman network exists "$1"; }
pod_exists()       { podman pod exists "$1"; }
pod_running()      { [[ "$(podman pod inspect -f '{{.State}}' "$1" 2>/dev/null)" == "Running" ]]; }

# ------------------------------------------------------------------ --pre ---
# Quién ocupa el puerto y cómo liberarlo
port_hint() {
  local who unit pod
  who=$(podman ps --format '{{.Names}} {{.Ports}}' 2>/dev/null | grep -E ":$1->" | awk '{print $1}' | head -1)
  if [[ -z $who ]]; then
    echo "lo usa un programa que no es de Podman: míralo con  ss -ltnp 'sport = :$1'"
    return
  fi
  unit=$(podman inspect -f '{{index .Config.Labels "PODMAN_SYSTEMD_UNIT"}}' "$who" 2>/dev/null)
  if [[ -n $unit && $unit != "<no value>" ]]; then
    echo "lo usa $who, que gestiona systemd:  systemctl --user stop $unit"
  elif pod=$(podman inspect -f '{{.Pod}}' "$who" 2>/dev/null) && [[ -n $pod ]]; then
    pod=$(podman pod inspect -f '{{.Name}}' "$pod" 2>/dev/null)
    echo "lo usa el pod $pod:  podman pod rm -f $pod"
  else
    echo "lo usa el contenedor $who:  podman rm -f $who"
  fi
}

no_container() { ! podman container exists "$1"; }
no_pod()       { ! podman pod exists "$1"; }
no_network()   { ! podman network exists "$1"; }

pre_port()  { check "el puerto $1 está libre" "$(port_hint "$1")" port_free "$1"; }
pre_name()  { check "no existe ya un contenedor $1" "quedó de antes:  podman rm -f $1" no_container "$1"; }
pre_pod()   { check "no existe ya el pod $1" "quedó de antes:  podman pod rm -f $1" no_pod "$1"; }
pre_net()   { check "no existe ya la red $1" "quedó de antes:  podman network rm -f $1" no_network "$1"; }
no_volume()    { ! podman volume exists "$1"; }
pre_volume(){ check "no existe ya el volumen $1" "quedó de antes (y borrarlo borra sus datos):  podman volume rm $1" no_volume "$1"; }

# El reto 03.3 (o un pull equivocado) puede dejar alpine:3.22 de otra arquitectura
host_arch() { case $(uname -m) in x86_64) echo amd64 ;; aarch64|arm64) echo arm64 ;; *) uname -m ;; esac; }
alpine_ok() {
  ! podman image exists docker.io/library/alpine:3.22 ||
    [[ $(podman image inspect -f '{{.Architecture}}' docker.io/library/alpine:3.22) == "$(host_arch)" ]]
}
pre_alpine() {
  check "alpine:3.22 es de tu arquitectura ($(host_arch))" \
    "podman pull --arch $(host_arch) docker.io/library/alpine:3.22" alpine_ok
}
systemd_user_ok() { systemctl --user show-environment; }
pre_systemd() {
  check "systemd de usuario responde" \
    "entra con un login normal (no con su/sudo); por SSH, comprueba que existe \$XDG_RUNTIME_DIR" systemd_user_ok
}
# pre_image IMAGEN "cómo conseguirla"
pre_image() { check "existe la imagen $1" "$2" image_exists "$1"; }
pre_podman(){ check "Podman responde" "ejecuta  bash scripts/doctor.sh" podman info; }

