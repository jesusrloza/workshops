#!/usr/bin/env bash
# Funciones de los check.sh del taller de Redes Linux.
# Uso: source "$(dirname "$0")/../../scripts/lib.sh"
# Lo común (check, title, summary, pre_mode, pre_done…) está en _shared/lib/check.sh.
source "$(dirname "${BASH_SOURCE[0]}")/../../_shared/lib/check.sh"

RL_IMAGE=localhost/rl-net:1
RL_LABEL=lab.workshop=redes-linux

# en EQUIPO comando…   → ejecuta el comando dentro del equipo rl-EQUIPO
en() { local e=$1; shift; podman exec "rl-$e" "$@"; }

image_exists()   { podman image exists "$1"; }
network_exists() { podman network exists "$1"; }
equipo_running() { [[ "$(podman inspect -f '{{.State.Running}}' "rl-$1" 2>/dev/null)" == "true" ]]; }
# on_network EQUIPO RED
on_network()     { podman inspect -f '{{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{end}}' "rl-$1" 2>/dev/null | grep -qw -- "$2"; }
# has_addr EQUIPO 10.10.1.10/24 [INTERFAZ]
has_addr()       { en "$1" ip -o -4 addr show ${3:+dev "$3"} | grep -qw "inet $2"; }
# has_addr6 EQUIPO PREFIJO [INTERFAZ]   → tiene una IPv6 global que empieza por PREFIJO (2001:db8:10:1: o la dirección entera)
has_addr6()      { en "$1" ip -o -6 addr show ${3:+dev "$3"} scope global | grep -v dadfailed | grep -q "inet6 $2"; }
# default6_ra EQUIPO    → tiene ruta IPv6 por defecto aprendida por RA (proto ra)
default6_ra()    { en "$1" ip -6 route show default | grep -q "proto ra"; }
has_iface()      { en "$1" ip link show "$2"; }
can_ping()       { en "$1" ping -c1 -W2 "$2"; }
cant_ping()      { ! can_ping "$@"; }
# ttl_is EQUIPO DESTINO TTL   → el TTL de la respuesta (64 menos un salto por cada router)
ttl_is()         { [[ $(en "$1" ping -c1 -W2 "$2" | grep -o 'ttl=[0-9]*' | cut -d= -f2) == "$3" ]]; }
default_via()    { en "$1" ip -4 route show default | grep -qw "via $2"; }
forwarding_on()  { [[ $(en "$1" cat /proc/sys/net/ipv4/ip_forward) == 1 ]]; }
neigh_has()      { en "$1" ip neigh show "$2" | grep -q lladdr; }
file_in()        { en "$1" test -s "$2"; }
# mtu_is EQUIPO INTERFAZ N
mtu_is()         { [[ $(en "$1" cat "/sys/class/net/$2/mtu") == "$3" ]]; }
# no_nft_table EQUIPO TABLA   → el equipo no tiene esa tabla de nftables (familia ip)
no_nft_table()   { ! en "$1" nft list table ip "$2"; }
# listening EQUIPO tcp|udp PUERTO   → hay algo escuchando en ese puerto
listening()      { en "$1" ss -Hln --"$2" "sport = :$3" | grep -q .; }
# OSPF (ejercicio 13)
ospf_running()   { en "$1" pgrep -f '^/usr/lib/frr/ospfd'; }
# ospf_full ROUTER INTERFAZ → hay un vecino en estado Full por esa interfaz
ospf_full()      { en "$1" vtysh -c 'show ip ospf neighbor' | grep -E "Full.* $2:"; }
# route_ospf ROUTER PREFIJO INTERFAZ → la ruta al prefijo la aprendió OSPF y sale por esa interfaz
route_ospf()     { en "$1" ip route show "$2" | grep "proto ospf" | grep -qw "dev $3"; }
ospf_cost()      { en "$1" vtysh -c "show ip ospf interface $2" | grep -q "Cost: $3\b"; }

# Respuestas de un ejercicio:  respuesta ARCHIVO clave  → el valor de "clave = valor" (sin espacios ni comentarios)
respuesta() {
  sed -n "s/^[[:space:]]*$2[[:space:]]*=[[:space:]]*//p" "$1" 2>/dev/null | sed 's/[[:space:]]*#.*//; s/[[:space:]]*$//' | tail -1
}

# ------------------------------------------------------------------ --pre ---
no_container() { ! podman container exists "$1"; }
no_network()   { ! podman network exists "$1"; }
pre_podman()   { check "Podman responde" "ejecuta  bash scripts/doctor.sh" podman info; }
pre_image()    { check "existe la imagen $RL_IMAGE" "constrúyela (00b, paso 2):  podman build -t $RL_IMAGE rl-net/" image_exists "$RL_IMAGE"; }
pre_no_equipo(){ check "no existe ya el equipo rl-$1" "quedó de antes:  podman rm -f rl-$1" no_container "rl-$1"; }
pre_no_red()   { check "no existe ya la red $1" "quedó de antes:  podman network rm -f $1   (o bash scripts/cleanup.sh)" no_network "$1"; }
# pre_equipo EQUIPO "cómo conseguirlo"
pre_equipo()   { check "el equipo rl-$1 está encendido" "$2" equipo_running "$1"; }
# pre_oficina NN   → la oficina está como al final del ejercicio NN (equipos encendidos y pc1 llega a srv)
pre_oficina() {
  local e
  for e in pc1 pc2 router srv; do pre_equipo $e "haz el $1, o reconstrúyela:  bash scripts/escenario.sh $1"; done
  check "pc1 llega a srv a través del router" "bash scripts/escenario.sh $1" can_ping pc1 10.10.2.10
}
pre_python()   { check "python3 instalado (lo usa check.sh)" "sudo apt install python3" command -v python3; }
