#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
F="$(dirname "$0")/10-oficina.conf"
if pre_mode; then
  title "06 · Antes de empezar"
  pre_podman
  pre_image
  pre_oficina 05
  check "el router limita las conexiones nuevas por IP (ejercicio 05)" "bash scripts/escenario.sh 05" \
    bash -c "podman exec rl-router nft list chain inet filtro wan_dmz | grep -q '@ritmo'"
  pre_done
fi

# La configuración efectiva de sshd en srv (para ana, si se pasa "ana")
efectiva() { podman exec rl-srv sshd -T ${1:+-C user=$1,host=pc1,addr=10.10.1.10}; }
desde_internet() {
  podman exec rl-atacante ip route replace 10.10.0.0/16 via 198.51.100.2
  podman exec rl-atacante "$@"; local rc=$?
  podman exec rl-atacante ip route del 10.10.0.0/16 via 198.51.100.2
  return $rc
}

title "06 · SSH a fondo"
check "sshd escucha en srv" "paso 1:  ssh-keygen -A  y  /usr/sbin/sshd  en srv" bash -c "podman exec rl-srv ss -tln | grep -q ':22 '"
check "sshd no acepta contraseñas" "paso 4: PasswordAuthentication no y KbdInteractiveAuthentication no" \
  bash -c "$(declare -f efectiva); efectiva | grep -qx 'passwordauthentication no' && efectiva | grep -qx 'kbdinteractiveauthentication no'"
check "sshd no deja entrar a root" "paso 4: PermitRootLogin no" bash -c "$(declare -f efectiva); efectiva | grep -qx 'permitrootlogin no'"
check "pc1 entra en srv como ana con su clave" "paso 3: la clave de pc1 en /home/ana/.ssh/authorized_keys de srv, y srv en known_hosts" \
  bash -c "podman exec rl-pc1 ssh -o BatchMode=yes ana@srv.oficina.lab true"
check "con contraseña, srv dice que no" "paso 4: recarga sshd con  kill -HUP \$(cat /run/sshd.pid)" \
  bash -c "podman exec rl-pc1 ssh -o BatchMode=yes -o PubkeyAuthentication=no ana@srv.oficina.lab true 2>&1 | grep -q 'Permission denied (publickey)'"
check "ana solo puede abrir túneles al panel y al 22" "paso 5: Match User ana, AllowTcpForwarding local y PermitOpen" \
  bash -c "$(declare -f efectiva); efectiva ana | grep -q '^permitopen 127.0.0.1:8080' && efectiva | grep -qx 'allowtcpforwarding no'"
check "el túnel de pc1 llega al panel de srv" "paso 5:  ssh -f -N -L 8080:127.0.0.1:8080 ana@srv.oficina.lab  en pc1" \
  bash -c "podman exec rl-pc1 curl -s --max-time 3 http://127.0.0.1:8080/ | grep -q Panel"
check "desde internet se llega a pc1 a través del bastión (ssh -J)" "paso 6: DNAT del 22, casilla dmz . lan y la clave de web en srv y pc1" \
  bash -c "podman exec rl-web ssh -o BatchMode=yes -J ana@198.51.100.2 ana@10.10.1.10 hostname | grep -qx pc1"
check "desde internet no se llega directamente al SSH de pc1" "wan . lan no debe tener casilla" desde_internet sh -c '! nc -z -w 2 10.10.1.10 22'
check "la DMZ sigue sin poder hacer ping a la LAN" "dmz_lan: solo ip saddr 10.10.2.10 tcp dport 22" cant_ping srv 10.10.1.10
check "guardaste la configuración en exercises/06-ssh/10-oficina.conf" "paso 7:  podman cp rl-srv:/etc/ssh/sshd_config.d/10-oficina.conf exercises/06-ssh/" \
  bash -c "grep -q '^PasswordAuthentication no' '$F' && grep -q PermitOpen '$F'"
summary
