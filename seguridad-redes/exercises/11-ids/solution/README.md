# Soluciones · 11

Las reglas de los retos 1 y 2 están en [`retos.rules`](retos.rules). Se añaden al final de `oficina.rules` y se recargan:

```console
$ podman exec -i rl-router sh -c 'cat >> /etc/suricata/oficina.rules' < exercises/11-ids/solution/retos.rules
$ podman exec rl-router suricatasc -c reload-rules
{"message": "done", "return": "OK"}
```

**1.** Dos `content` en el mismo *buffer*. `distance:0` obliga a que `select` aparezca **después** de `union`, a cualquier distancia:

```text
alert http $EXTERNAL_NET any -> $HOME_NET any (msg:"OFICINA posible inyección SQL: UNION SELECT en la URL"; flow:established,to_server; http.uri; content:"union"; nocase; content:"select"; nocase; distance:0; classtype:web-application-attack; sid:1000005; rev:1;)
```

```console
$ podman exec rl-router sh -c ': > /var/log/suricata/fast.log'
$ podman exec rl-atacante curl -s -o /dev/null 'http://198.51.100.2/buscar?q=1+UNION+SELECT+usuario,clave+FROM+usuarios--'
$ podman exec rl-atacante curl -s -o /dev/null 'http://198.51.100.2/buscar?q=1+UNI/**/ON+SELECT+usuario'
$ podman exec rl-router cat /var/log/suricata/fast.log
12/12/2026-21:07:00.249295  [**] [1:1000005:1] OFICINA posible inyección SQL: UNION SELECT en la URL [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 198.51.100.66:43384 -> 198.51.100.2:80
```

Una alerta, no dos: `UNI/**/ON` la engaña. En MySQL, `/**/` es un comentario vacío y la consulta sigue funcionando. Por eso las firmas de inyección de ET usan expresiones regulares (`pcre`) y aun así se quedan cortas. Contra la inyección SQL, la defensa de verdad está en la aplicación (consultas con parámetros); el IDS solo avisa de los intentos más torpes.

**2.** Con el proxy, `pc1` no resuelve el nombre: manda a Squid `CONNECT juego.apuestas.example:443`. Así lo ve Suricata en la `lan`:

```console
$ podman exec rl-pc1 curl -s -o /dev/null -w '%{http_code}\n' -x http://10.10.1.254:3128 https://juego.apuestas.example/
000
$ podman exec rl-router cat /var/log/suricata/eve.json | jq -c 'select(.event_type == "http" and .in_iface == "lan") | {src_ip, metodo: .http.http_method, host: .http.hostname, url: .http.url, estado: .http.status}' | tail -n 1
{"src_ip":"10.10.1.10","metodo":"CONNECT","host":"juego.apuestas.example","url":"juego.apuestas.example:443","estado":403}
```

(`000` porque Squid contesta 403 al `CONNECT` y curl no llega a abrir el túnel.) Una regla con `http.uri; content:"apuestas.example"` **no salta**: en un `CONNECT`, la URL no es una ruta y el *buffer* `http.uri` queda vacío. El nombre está en `http.host`:

```text
alert http 10.10.0.0/16 any -> any any (msg:"OFICINA HTTPS a un dominio de apuestas por el proxy"; flow:established,to_server; http.method; content:"CONNECT"; http.host; content:"apuestas.example"; endswith; classtype:policy-violation; sid:1000006; rev:1;)
```

```text
12/12/2026-21:07:00.439330  [**] [1:1000006:1] OFICINA HTTPS a un dominio de apuestas por el proxy [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {TCP} 10.10.1.10:53728 -> 10.10.1.254:3128
```

**3.** Para que Suricata pueda cortar, los paquetes tienen que pasar **por** él. nftables los pone en una cola (`queue`) y Suricata, arrancado con `-q 0`, los lee y devuelve un veredicto: aceptar o descartar. La cola va en una tabla aparte, [`ips.nft`](ips.nft), con prioridad `filter - 10` para que actúe antes que el firewall del 03:

```text
table inet ips {
	chain reenvio {
		type filter hook forward priority filter - 10; policy accept;
		iifname "wan" oifname "dmz" queue num 0 bypass
		iifname "dmz" oifname "wan" queue num 0 bypass
	}
}
```

`bypass` deja pasar los paquetes si Suricata no está escuchando la cola: si se cae, la web sigue funcionando (sin inspección). Sin `bypass`, la DMZ se quedaría sin red. La regla, [`ips.rules`](ips.rules), cambia `alert` por `drop`:

```text
drop http $EXTERNAL_NET any -> $HOME_NET any (msg:"OFICINA bloqueado: /etc/passwd en la URL"; flow:established,to_server; http.uri; content:"/etc/passwd"; nocase; classtype:web-application-attack; sid:1000010; rev:1;)
```

```console
$ podman exec rl-router sh -c 'kill $(cat /var/run/suricata.pid); while [ -e /var/run/suricata.pid ]; do sleep 1; done'
$ podman cp exercises/11-ids/solution/ips.nft rl-router:/etc/ips.nft
$ podman exec -i rl-router sh -c 'cat >> /etc/suricata/oficina.rules' < exercises/11-ids/solution/ips.rules
$ podman exec rl-router nft -f /etc/ips.nft
$ podman exec rl-router suricata -c /etc/suricata/oficina.yaml -q 0 -D
$ podman exec rl-atacante curl -sS -m 5 -o /dev/null -w '%{http_code}\n' 'http://198.51.100.2/ver?archivo=/etc/passwd'
curl: (28) Operation timed out after 5002 milliseconds with 0 bytes received
000
$ podman exec rl-atacante curl -s -m 5 -o /dev/null -w '%{http_code}\n' http://198.51.100.2/
301
$ podman exec rl-router grep 1000010 /var/log/suricata/fast.log
12/12/2026-20:58:23.052221  [Drop] [**] [1:1000010:1] OFICINA bloqueado: /etc/passwd en la URL [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 198.51.100.66:33602 -> 10.10.2.10:80
```

Tres detalles:

- **`[Drop]`** al principio de la línea: esta alerta sí cortó.
- **El destino es `10.10.2.10`**, no la IP pública. En la cadena `forward`, el DNAT del 04 ya se ha aplicado.
- **Las alertas `alert` de ET siguen siendo solo alertas.** En modo IPS, Suricata descarta únicamente lo que tiene acción `drop`. Pasar miles de reglas de ET a `drop` es lo que hace un IPS de empresa con sus perfiles, y también lo que provoca que corte tráfico legítimo.

Para volver al IDS del ejercicio: `nft delete table inet ips`, parar Suricata, quitar la regla `drop` y arrancarlo otra vez con `--af-packet`. O, más rápido, `bash scripts/escenario.sh 11`.

**4.** nginx termina el TLS en `srv` y pasa la petición en claro a `127.0.0.1:8081`: ahí está el contenido. Un Suricata en `srv` que escuche `lo`, solo con la regla de [`srv.rules`](srv.rules) (con `-S`, ignora las 53 000 de ET y ocupa unos 90 MB):

```text
alert http any any -> any 8081 (msg:"SRV /etc/passwd en la URL, ya descifrada por nginx"; flow:established,to_server; http.uri; content:"/etc/passwd"; nocase; classtype:web-application-attack; sid:1000020; rev:1;)
```

```console
$ podman cp exercises/11-ids/solution/srv.rules rl-srv:/etc/suricata/srv.rules
$ podman exec rl-srv sh -c 'mkdir -p /var/log/suricata-srv && suricata -i lo -S /etc/suricata/srv.rules -l /var/log/suricata-srv --pidfile /run/suricata-srv.pid --set outputs.1.eve-log.xff.enabled=yes --set outputs.1.eve-log.xff.mode=overwrite -D'
$ podman exec rl-atacante curl -sk -o /dev/null --resolve www.oficina.lab:443:198.51.100.2 'https://www.oficina.lab/ver?archivo=/etc/passwd'
$ podman exec rl-srv cat /var/log/suricata-srv/fast.log
12/12/2026-21:05:03.662958  [**] [1:1000020:1] SRV /etc/passwd en la URL, ya descifrada por nginx [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 127.0.0.1:35562 -> 127.0.0.1:8081
$ podman exec rl-srv grep '"event_type":"alert"' /var/log/suricata-srv/eve.json | jq -c '{src_ip, dest_ip, sig: .alert.signature_id}'
{"src_ip":"198.51.100.66","dest_ip":"127.0.0.1","sig":1000020}
```

En `fast.log`, el origen es `127.0.0.1`: quien habla con la aplicación es nginx. La IP del atacante va en la cabecera `X-Forwarded-For`, que añade la configuración de nginx del 10 (`proxy_set_header X-Forwarded-For …`). Con `xff` en modo `overwrite`, Suricata la pone como `src_ip` en `eve.json`. Ojo: esa cabecera solo es de fiar si la pone **tu** proxy. Si un atacante llega directo a la aplicación, puede escribir en ella la IP que quiera.

Es la otra forma de mirar dentro del HTTPS, sin romper el cifrado como el `ssl_bump` del 10: poner el sensor donde el tráfico ya está descifrado. Para pararlo: `podman exec rl-srv sh -c 'kill $(cat /run/suricata-srv.pid)'`.
