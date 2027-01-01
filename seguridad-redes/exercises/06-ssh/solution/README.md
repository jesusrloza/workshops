# Soluciones · 06

**1.**
```console
$ podman exec rl-web sh -c "printf '%s\n' 'Host bastion' '	HostName 198.51.100.2' '	User ana' '' 'Host pc1-oficina' '	HostName 10.10.1.10' '	User ana' '	ProxyJump bastion' > /root/.ssh/config"
$ podman exec rl-web ssh pc1-oficina hostname
pc1
```
El archivo queda así:
```text
Host bastion
	HostName 198.51.100.2
	User ana

Host pc1-oficina
	HostName 10.10.1.10
	User ana
	ProxyJump bastion
```
`ProxyJump` admite el nombre de otro bloque `Host`, así que los equipos de la LAN solo necesitan su IP y una línea. Con muchos, un patrón (`Host 10.10.1.*`) con el `ProxyJump` sirve para todos. Otras opciones que suelen ir en este archivo: `IdentityFile` (qué clave usar con cada servidor) y `ServerAliveInterval 60`, que manda algo cada minuto para que una sesión callada no caduque en los firewalls (el temporizador del reto 3 del 05).

**2.**
```console
$ podman exec rl-pc1 ssh-keygen -p -P '' -N 'una frase larga de paso' -f /root/.ssh/id_ed25519
Key has comment 'ana@pc1'
Your identification has been saved with the new passphrase.
$ podman exec rl-pc1 ssh -o BatchMode=yes ana@srv.oficina.lab hostname
ana@srv.oficina.lab: Permission denied (publickey).
```
Sin la frase, la clave no se puede usar, y `BatchMode` no puede preguntarla: `ssh` prueba otras formas de entrar y `srv` no acepta ninguna. Eso es lo que la frase protege: quien copie el archivo de la clave no puede hacer nada con él.

En una terminal, `ssh-add` pregunta la frase una vez y el agente la recuerda mientras dura la sesión. Aquí, sin terminal, la frase se la da un pequeño script por `SSH_ASKPASS` (solo para el laboratorio: un script con la frase escrita la deja a la vista):

```console
$ podman exec -it rl-pc1 sh
pc1:/# printf '#!/bin/sh\necho una frase larga de paso\n' > /tmp/frase && chmod +x /tmp/frase
pc1:/# eval $(ssh-agent) >/dev/null; SSH_ASKPASS=/tmp/frase SSH_ASKPASS_REQUIRE=force ssh-add; ssh-add -l; ssh -o BatchMode=yes ana@srv.oficina.lab hostname; ssh-agent -k
Identity added: /root/.ssh/id_ed25519 (ana@pc1)
256 SHA256:vBK5MUQd3O8b5TqbD1M9roz2RKi+jWAdwbAyv08Q+eI ana@pc1 (ED25519)
srv
unset SSH_AUTH_SOCK;
unset SSH_AGENT_PID;
echo Agent pid 75 killed;
pc1:/# exit
```
Va todo en una línea porque `eval $(ssh-agent)` deja el agente en las variables de **esa** shell. `ssh-add -l` lista las claves cargadas, y `ssh-agent -k` cierra el agente. El resto del taller usa la clave sin frase, así que quítasela: `ssh-keygen -p -P 'una frase larga de paso' -N '' -f /root/.ssh/id_ed25519`.

**3.**
```console
$ podman exec rl-router nft -a list chain inet filtro wan_dmz
table inet filtro {
	chain wan_dmz { # handle 4
		ip saddr @bloqueados drop # handle 18
		ct state new add @ritmo { ip saddr limit rate over 2/second burst 5 packets } counter packets 0 bytes 0 drop # handle 19
		ct status dnat accept # handle 20
	}
}
$ podman exec rl-router nft insert rule inet filtro wan_dmz tcp dport 22 ip saddr != 198.51.100.80 drop
$ podman exec rl-web ssh pc1-oficina hostname
pc1
$ podman exec rl-atacante ssh -o ConnectTimeout=3 ana@198.51.100.2 hostname
ssh: connect to host 198.51.100.2 port 22: Operation timed out
```
Es la idea de los *trusted hosts* de FortiGate: además de la clave, el origen. Para el atacante, el 22 de la IP pública ya no existe, así que tampoco aparece en sus escaneos ni gasta el ritmo del 05. Funciona si `ana` tiene una IP fija en casa, que no es lo habitual. Si no la tiene, la solución de verdad es la VPN del 08: el SSH solo se ve desde dentro del túnel.

**4.**
```console
$ podman exec rl-pc1 sh -c "mkdir -p /root/ca-ssh && ssh-keygen -q -t ed25519 -N '' -C 'CA de usuarios de la oficina' -f /root/ca-ssh/ca"
$ podman exec rl-pc1 cat /root/ca-ssh/ca.pub | podman exec -i rl-srv sh -c 'cat > /etc/ssh/ca_usuarios.pub'
$ podman exec rl-web cat /root/.ssh/id_ed25519.pub | podman exec -i rl-pc1 sh -c 'cat > /tmp/ana-casa.pub && ssh-keygen -s /root/ca-ssh/ca -I ana@casa -n ana -V +1h /tmp/ana-casa.pub'
Signed user key /tmp/ana-casa-cert.pub: id "ana@casa" serial 0 for ana valid from 2026-12-10T01:31:00 to 2026-12-10T02:32:01
$ podman exec rl-pc1 cat /tmp/ana-casa-cert.pub | podman exec -i rl-web sh -c 'cat > /root/.ssh/id_ed25519-cert.pub'
$ podman exec rl-web ssh-keygen -Lf /root/.ssh/id_ed25519-cert.pub
/root/.ssh/id_ed25519-cert.pub:
        Type: ssh-ed25519-cert-v01@openssh.com user certificate
        Public key: ED25519-CERT SHA256:aNX+URZwZPsYTSsqz55w4n4P0SJINV4SWYH2jmnctKw
        Signing CA: ED25519 SHA256:y8ooshKudnkA5nFipsSlgvtYhjmlFGtaV5dU419+yx0 (using ssh-ed25519)
        Key ID: "ana@casa"
        Serial: 0
        Valid: from 2026-12-10T01:31:00 to 2026-12-10T02:32:01
        Principals: 
                ana
        Critical Options: (none)
        Extensions: 
                permit-X11-forwarding
                permit-agent-forwarding
                permit-port-forwarding
                permit-pty
                permit-user-rc
```
En `srv`, `TrustedUserCAKeys` va antes del `Match` (dentro de él no está permitido), y `authorized_keys` se aparta para comprobar que no hace falta:

```console
$ podman exec rl-srv sh -c 'sed -i "/^Match/i TrustedUserCAKeys /etc/ssh/ca_usuarios.pub\n" /etc/ssh/sshd_config.d/10-oficina.conf'
$ podman exec rl-srv mv /home/ana/.ssh/authorized_keys /home/ana/.ssh/authorized_keys.old
$ podman exec rl-srv sh -c 'sshd -t && kill -HUP $(cat /run/sshd.pid)'
$ podman exec rl-web sh -c 'ssh -v ana@198.51.100.2 hostname 2>&1 | grep -E "Server accepts key|Authenticated|^srv"'
debug1: Server accepts key: /root/.ssh/id_ed25519 ED25519-CERT SHA256:aNX+URZwZPsYTSsqz55w4n4P0SJINV4SWYH2jmnctKw
Authenticated to 198.51.100.2 ([198.51.100.2]:22) using "publickey".
srv
```
`srv` no conoce la clave de casa: confía en quien la firmó. Lo que cambia es la gestión:

- **Altas:** una persona nueva recibe un certificado, y no hay que tocar ningún servidor.
- **Bajas:** el certificado caduca solo (aquí, en una hora). Con `authorized_keys`, una clave olvidada vale para siempre.
- **Quién puede ser quién:** `-n ana` dice con qué usuarios vale el certificado (los *principals*). Un certificado para `ana` no sirve para entrar como otra persona.

La clave de la CA es lo más valioso de todo: con ella se firma el acceso a cualquier servidor. Va en un equipo aparte y protegido, no en el portátil de nadie (aquí, `pc1` por comodidad). Es la misma idea que la CA de TLS del 07: confiar en una firma en lugar de en cada clave.

`pc1` ya no entra en `srv`: su clave tampoco está firmada. Firma también `/root/.ssh/id_ed25519.pub` de `pc1` (con `-I ana@pc1`), o devuelve `authorized_keys.old` a su sitio, antes de pasar el check. Para dejarlo todo como al final del ejercicio: `bash scripts/escenario.sh 06`.
