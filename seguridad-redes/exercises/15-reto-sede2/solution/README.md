# Soluciones · 15

## El reto

[`reto.sh`](reto.sh) lo aplica todo sobre `bash scripts/escenario.sh 14`, en el orden del paso 3, y [`router2.nft`](router2.nft) es el firewall de `router2`. Están comentados. Para probarlos:

```console
$ bash scripts/escenario.sh 14
$ bash exercises/15-reto-sede2/solution/reto.sh
$ bash exercises/15-reto-sede2/check.sh
```

Lo que conviene mirar al comparar con tu solución:

**Firewall de `router2`.** Es el del reto 2 del 09 con tres cambios: IKE y ESP solo desde `198.51.100.2`, de la oficina a la sede 2 solo ping, y un `log` al final de cada cadena. El túnel no se cae al cargarlo: IKE y ESP de `router` siguen permitidos, y lo que inicia `router2` vuelve por `established`. Desde internet, el 500 pasa de `open` a `open|filtered` (ya no contesta nadie):

```console
$ podman exec rl-atacante nmap -n -sU -p 500,4500 198.51.100.3 | grep udp
500/udp  open|filtered isakmp
4500/udp open|filtered nat-t-ike
$ podman exec rl-pc3 nmap -n -Pn -p 22 10.20.1.10 | grep tcp
22/tcp filtered ssh
```

**Navegación.** Basta con ampliar la `acl oficina` de Squid; las prohibiciones (`deny`) van antes del `allow`, así que valen también para la sede 2. El DNS y el proxy van **al** router, no a través de él: no necesitan casilla en el mapa `zonas`. En el registro de Squid, luis aparece con su IP real, porque entre sedes no hay NAT:

```console
$ podman exec rl-router tail -n 2 /var/log/squid/access.log
1797378729.064      2 10.20.1.10 TCP_MISS/200 323 GET http://ejemplo.org/ - HIER_DIRECT/198.51.100.80 text/html
1797378729.178      0 10.20.1.10 TCP_DENIED/403 3854 GET http://apuestas.example/ - HIER_NONE/- text/html
```

**SSH de luis.** Lo de `ana` en el 06, con dos cosas que es fácil olvidar: `AllowUsers` (si no, `Permission denied` aunque la clave esté bien) y comprobar la huella antes de fiarse de `ssh-keyscan`:

```console
$ podman exec rl-pc4 ssh-keygen -lF srv.oficina.lab
# Host srv.oficina.lab found: line 2 
srv.oficina.lab ED25519 SHA256:TGE/F1QZJlRcUajy6nv8tGVa6emfdd37nQccmckWZW4
$ podman exec rl-srv ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub
256 SHA256:TGE/F1QZJlRcUajy6nv8tGVa6emfdd37nQccmckWZW4 root@srv (ED25519)
```

En `@admins` entra `10.20.1.10`, no `10.20.1.0/24`: el día que la sede 2 tenga más equipos, ninguno hereda el SSH de luis.

**Panel de luis.** La petición nace en `pc4`, viaja a `pc2`, y vuelve el certificado: la clave privada no sale de `pc4`, y la de la CA no sale de `pc2`. En el `map` de nginx, una línea más:

```console
$ podman exec rl-pc4 openssl x509 -in /root/luis.crt -noout -subject -issuer -enddate
subject=O=Oficina Lab, CN=luis
issuer=O=Oficina Lab, CN=CA de la oficina
notAfter=Jan 14 23:52:25 2027 GMT
$ podman exec rl-srv grep -A3 '^map' /etc/nginx/http.d/oficina.conf
map "$ssl_client_verify:$ssl_client_s_dn" $admin {
	"~^SUCCESS:CN=ana,"  1;
	"~^SUCCESS:CN=luis," 1;
```

**Detección.** La regla mira los SYN al 22 de `srv` desde la LAN, menos `pc1`. Suricata los ve en la interfaz `lan` **antes** de que el firewall los descarte (escucha una copia, como en el 11):

```text
alert tcp [10.10.1.0/24,!10.10.1.10] any -> 10.10.2.10 22 (msg:"OFICINA SSH a srv desde un equipo que no administra"; flow:to_server; flags:S,12; classtype:attempted-admin; sid:1000010; rev:1;)
```

```console
$ podman exec rl-pc3 nc -w 1 10.10.2.10 22
$ podman exec rl-router grep 1000010 /var/log/suricata/fast.log
12/15/2026-23:52:59.277378  [**] [1:1000010:1] OFICINA SSH a srv desde un equipo que no administra [**] [Classification: Attempted Administrator Privilege Gain] [Priority: 1] {TCP} 10.10.1.100:53136 -> 10.10.2.10:22
```

Fíjate en lo que **no** ve: el SSH de luis entra en el router por el túnel, ya descifrado, por la interfaz `sede2`, que Suricata no escucha; y por la `wan` solo pasa ESP. Un IDS solo ve las interfaces que le das, y nada de lo que va cifrado.

**Evidencia.** La captura en la `wan` de `router2` mientras luis entra en `srv`:

```console
$ podman exec -d rl-pc4 sh -c 'sleep 2; ssh -o BatchMode=yes luis@srv.oficina.lab hostname'
$ podman exec rl-router2 tshark -i wan -a duration:5 -q -w /tmp/sede2.pcapng
Capturing on 'wan'
48 packets captured
$ podman exec rl-router2 tshark -r /tmp/sede2.pcapng -q -z io,phs

===================================================================
Protocol Hierarchy Statistics
Filter: 

eth                                      frames:48 bytes:14180
  ip                                     frames:48 bytes:14180
    esp                                  frames:48 bytes:14180
===================================================================
```

Todo ESP: quien mire la línea de la sede 2 sabe que las dos sedes hablan, cuánto y cuándo, pero no qué.

## Retos

**1.** Una cadena con solo el ping, y el mapa `zonas` sin las dos casillas que lo dejaban pasar todo:

```console
$ podman exec -it rl-router sh
router:/# nft add chain inet filtro lan_sede2
router:/# nft add rule inet filtro lan_sede2 icmp type echo-request accept
router:/# nft delete element inet filtro zonas '{ "lan" . "sede2", "sede2" . "lan" }'
router:/# nft add element inet filtro zonas '{ "lan" . "sede2" : jump lan_sede2 }'
router:/# exit
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10 | grep transmitted
1 packets transmitted, 1 received, 0% packet loss, time 0ms
$ podman exec rl-pc4 ping -c1 -W2 10.10.1.10 | grep transmitted
1 packets transmitted, 0 received, 100% packet loss, time 0ms
$ podman exec rl-pc3 nmap -n -Pn -p 22 10.20.1.10 | grep tcp
22/tcp filtered ssh
```

Ahora el tráfico de `pc3` hacia la sede 2 se queda en el router de la oficina, sin llegar al túnel. Son dos firewalls en el mismo camino, cada uno con su política: si uno se configura mal, el otro sigue ahí. El `check.sh` sigue en verde: luis va a la DMZ (`sede2 . dmz`) y el DNS y el proxy van al router (`input`).

**2.** `AllowUsers` admite `usuario@origen`:

```console
$ podman exec rl-srv sh -c "sed -i 's/^AllowUsers ana luis$/AllowUsers ana luis@10.20.1.10/' /etc/ssh/sshd_config.d/10-oficina.conf && sshd -t && kill -HUP \$(cat /run/sshd.pid)"
$ podman exec rl-pc4 ssh -o BatchMode=yes luis@srv.oficina.lab hostname
srv
$ podman exec rl-pc4 cat /root/.ssh/id_ed25519 | podman exec -i rl-pc1 sh -c 'umask 077; cat > /tmp/robada'
$ podman exec rl-pc1 ssh -o BatchMode=yes -i /tmp/robada luis@srv.oficina.lab hostname
luis@srv.oficina.lab: Permission denied (publickey).
$ podman exec rl-pc1 rm /tmp/robada
```

La clave es buena, pero viene de donde no debe. Es la misma idea que el `@admins` del router, ahora en el propio servicio: si alguien cambia el firewall, `sshd` sigue diciendo que no. Una clave con frase de paso (reto 2 del 06) sería otra capa más.

**3.** Primero, la CRL. `openssl ca` necesita una configuración mínima y una base de datos donde apuntar lo revocado:

```console
$ podman exec -it rl-pc2 sh
pc2:/# cd /root/ca
pc2:/root/ca# touch index.txt
pc2:/root/ca# printf '%s\n' '[ca]' 'default_ca = oficina' '[oficina]' 'database = /root/ca/index.txt' 'default_md = sha256' 'default_crl_days = 7' > crl.cnf
pc2:/root/ca# openssl ca -config crl.cnf -cert ca.crt -keyfile ca.key -revoke luis.crt
Using configuration from crl.cnf
Adding Entry with serial number 0C19054CD7B55C1C6CD646E2C41F40A2F3B0E5AA to DB for /O=Oficina Lab/CN=luis
Revoking Certificate 0C19054CD7B55C1C6CD646E2C41F40A2F3B0E5AA.
Database updated
pc2:/root/ca# openssl ca -config crl.cnf -cert ca.crt -keyfile ca.key -gencrl -out ca.crl
Using configuration from crl.cnf
pc2:/root/ca# openssl crl -in ca.crl -noout -text | grep -A2 Revoked
Revoked Certificates:
    Serial Number: 0C19054CD7B55C1C6CD646E2C41F40A2F3B0E5AA
        Revocation Date: Dec 15 23:59:14 2026 GMT
pc2:/root/ca# exit
$ podman exec rl-pc2 cat /root/ca/ca.crl | podman exec -i rl-srv sh -c 'cat > /etc/tls/ca.crl'
$ podman exec rl-srv sed -i 's|^\tssl_client_certificate /etc/tls/ca.crt;$|&\n\tssl_crl /etc/tls/ca.crl;|' /etc/nginx/http.d/oficina.conf
$ podman exec rl-srv nginx -s reload
$ podman exec rl-pc4 curl -s --cert /root/luis.crt --key /root/luis.key https://www.oficina.lab/admin/
<html>
<head><title>400 The SSL certificate error</title></head>
<body>
<center><h1>400 Bad Request</h1></center>
<center>The SSL certificate error</center>
<hr><center>nginx</center>
</body>
</html>
$ podman exec rl-pc1 curl -s --cert /root/ana.crt --key /root/ana.key https://www.oficina.lab/admin/
Panel de administración de srv
```

Con la CRL, luis queda fuera aunque su línea siga en el `map`: el certificado ya no valida (400, como el certificado falso del 14). La CRL caduca a los `default_crl_days` y hay que volver a generarla y copiarla antes; por eso en la práctica se publica en una URL o se consulta por OCSP. El resto de la baja:

```console
$ podman exec rl-router nft delete element inet filtro admins '{ 10.20.1.10 }'
$ podman exec rl-srv sh -c "sed -i 's/^AllowUsers .*/AllowUsers ana/' /etc/ssh/sshd_config.d/10-oficina.conf && deluser --remove-home luis && sshd -t && kill -HUP \$(cat /run/sshd.pid)"
deluser: can't find luis in /etc/group
$ podman exec rl-srv sed -i '/CN=luis,/d' /etc/nginx/http.d/oficina.conf
$ podman exec rl-srv nginx -s reload
$ bash exercises/15-reto-sede2/check.sh | grep -E "✘|Resultado"
  ✘ luis existe en srv y no tiene contraseña
  ✘ luis entra en srv desde pc4 con su clave
  ✘ @admins tiene a pc4, pero no a toda la sede 2
  ✘ /admin/ con el certificado de luis: el panel
Resultado: 17 correctas, 4 pendientes
```

El aviso de `deluser` no es un error: borra el grupo `luis` junto con el usuario y luego no lo encuentra. Cinco sitios en tres equipos (la CA en `pc2`, `@admins` en el router y `sshd`, el usuario y el `map` en `srv`), y la línea del certificado sigue en verde: **firmado** por la CA lo está; lo que cambió es que ahora además está revocado, y eso solo lo sabe quien consulta la CRL. Con políticas por grupo de usuarios (FortiGate con un directorio, o un proxy ZTNA), la baja sería quitar a luis de un grupo.
