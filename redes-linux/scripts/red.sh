#!/usr/bin/env bash
# Crea una red del laboratorio: un "switch" sin IP, sin DNS y sin salida a internet.
# Uso: bash scripts/red.sh NOMBRE        p. ej.  bash scripts/red.sh rl-lan
set -euo pipefail
name=${1:?uso: bash scripts/red.sh NOMBRE   (p. ej. rl-lan)}
[[ $name == rl-* ]] || { echo "Las redes del taller empiezan por rl- (así cleanup.sh las encuentra): rl-$name" >&2; exit 1; }
cmd=(podman network create --internal --disable-dns --ipam-driver none --label lab.workshop=redes-linux "$name")
printf '+ %s\n' "${cmd[*]}"
"${cmd[@]}" >/dev/null
echo "✔ red $name lista"
