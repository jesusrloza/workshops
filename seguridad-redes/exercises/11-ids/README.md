# 11 · IDS con Suricata

> **Objetivo:** poner un **IDS** (Suricata) en el router que mire todo lo que pasa entre internet y la oficina y entre la LAN y el router, y avise cuando algo se parece a un ataque. Leer sus alertas y sus registros, escribir reglas propias y ajustar el ruido. Y ver dónde se queda ciego.

![Suricata en el router de la oficina, escuchando una copia del tráfico de dos interfaces: wan (internet, donde están el atacante y la web pública) y lan (pc1, pc2 y pc3). No está en el camino de los paquetes: solo mira y escribe alertas en fast.log y todo lo que ve en eve.json. Lo que va cifrado por HTTPS hasta nginx en srv solo lo ve por fuera: IPs, puertos y el nombre del servidor (SNI)](../../docs/assets/diagrams/ids.svg)

Sigues con la red del 10. El firewall decide por IP, puerto y estado; el proxy, por URL. Ninguno de los dos te avisa de que alguien está escaneando la oficina o probando ataques contra la web: los bloquea o los deja pasar en silencio. Un **IDS** (*Intrusion Detection System*) hace otra cosa: **mira** una copia del tráfico, lo compara con miles de firmas de ataques conocidos y **avisa**. No bloquea nada (eso es un IPS, en los retos).

Es lo que en un firewall de empresa aparece como «IPS» o «perfil de intrusión», y lo que un SOC lee cada día.

## Antes de empezar

```console
$ bash exercises/11-ids/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 10` reconstruye la red con el proxy y nginx.

## Pasos

### Paso 1 — Dónde poner el sensor

Un IDS solo ve lo que pasa por donde escucha. En la oficina, todo cruza el router, así que es el sitio natural. Suricata viene en la imagen `rl-sec`, con las reglas **ET Open** (Emerging Threats, gratuitas) ya descargadas:

```console
$ podman exec rl-router suricata -V
This is Suricata version 7.0.14 RELEASE
$ podman exec rl-router grep -c '^alert' /var/lib/suricata/rules/suricata.rules
53721
```

Más de 53 000 firmas. La configuración del paquete (`/etc/suricata/suricata.yaml`) es larga y sirve casi tal cual. Lo que cambia en la oficina está en [`oficina.yaml`](oficina.yaml), que la incluye y cambia tres cosas:

```yaml
include: /etc/suricata/suricata.yaml

# Con puntos se cambia solo esa clave; un bloque «vars:» entero sustituiría todas las del paquete
vars.address-groups.HOME_NET: "[10.10.0.0/16,198.51.100.2]"   # la oficina y su IP pública

# Las dos patas que importan: internet y la LAN
af-packet:
  - interface: wan
    threads: 1
  - interface: lan
    threads: 1
  - interface: default

# Las reglas ET Open del paquete y las de la oficina
default-rule-path: /var/lib/suricata/rules
rule-files:
  - suricata.rules
  - /etc/suricata/oficina.rules
```

- **`HOME_NET`** dice qué es «la oficina». Las reglas hablan de `$HOME_NET` y `$EXTERNAL_NET` (todo lo demás): «de fuera hacia dentro» solo tiene sentido si Suricata sabe qué es dentro. La IP pública va incluida porque es a ella a quien atacan desde internet.
- **`af-packet`** son las interfaces que escucha: `wan` para lo que viene de internet y `lan` para saber **qué equipo** de la oficina hizo cada cosa (desde la `wan`, todo parece venir del router, por el NAT).
- **`rule-files`**: las de ET Open y un fichero propio, `oficina.rules`, de momento vacío.

Cópiala y compruébala con `-T`, que carga todo y sale sin arrancar:

```console
$ podman cp exercises/11-ids/oficina.yaml rl-router:/etc/suricata/oficina.yaml
$ podman exec rl-router touch /etc/suricata/oficina.rules
$ podman exec rl-router suricata -T -c /etc/suricata/oficina.yaml
Info: conf-yaml-loader: Including configuration file /etc/suricata/suricata.yaml.
Info: conf-yaml-loader: Configuration node 'af-packet' redefined.
Info: conf-yaml-loader: Configuration node 'default-rule-path' redefined.
Info: conf-yaml-loader: Configuration node 'rule-files' redefined.
i: suricata: This is Suricata version 7.0.14 RELEASE running in SYSTEM mode
i: runmodes: thread stack size of 131072 to too small: setting to 512k
i: suricata: Configuration provided was successfully loaded. Exiting.
```

Los *redefined* son lo esperado: es `oficina.yaml` pisando esas claves del paquete.

### Paso 2 — Arrancarlo

`-D` lo deja en segundo plano. Cargar 53 000 reglas tarda unos 20 segundos y ocupa unos 500 MB de memoria:

```console
$ podman exec rl-router suricata -c /etc/suricata/oficina.yaml --af-packet -D
$ podman exec rl-router sh -c 'until grep -q "Engine started" /var/log/suricata/suricata.log; do sleep 1; done; tail -n 1 /var/log/suricata/suricata.log'
[102 - Suricata-Main] 2026-12-12 21:03:26 Notice: threads: Threads created -> W: 2 FM: 1 FR: 1   Engine started.
$ podman exec rl-router suricatasc -c iface-list
{"message": {"count": 2, "ifaces": ["wan", "lan"]}, "return": "OK"}
```

```anatomia
podman exec rl-router sh -c 'until grep -q "Engine started" /var/log/suricata/suricata.log; do sleep 1; done; tail -n 1 /var/log/suricata/suricata.log'
podman exec rl-router sh -c → shell en el router
until grep -q "Engine started" /var/log/suricata/suricata.log → repite mientras ese texto no aparezca en el log (`-q`: sin imprimir nada)
; do sleep 1; done → espera 1 segundo entre intentos
; tail -n 1 /var/log/suricata/suricata.log → al salir del bucle, muestra la última línea del log
```

```anatomia
podman exec rl-router suricata -c /etc/suricata/oficina.yaml --af-packet -D
podman exec rl-router suricata → arranca Suricata en el router
-c /etc/suricata/oficina.yaml → el archivo de configuración a usar
--af-packet → captura directamente de las interfaces de red con AF_PACKET
-D → modo demonio: se va a segundo plano
```

`suricatasc` habla con Suricata mientras corre, por un *socket*: así se le pregunta qué escucha, se recargan reglas o se ve si sigue vivo (`suricatasc -c uptime`).

### Paso 3 — El primer ataque

Desde `atacante`, un escaneo rápido de puertos (el 01) y una visita con el `User-Agent` de **sqlmap**, una herramienta que automatiza la inyección SQL:

```console
$ podman exec rl-atacante nmap -sS -T4 -F -n -Pn 198.51.100.2 | grep open
80/tcp  open  http
443/tcp open  https
$ podman exec rl-atacante curl -s -o /dev/null -w '%{http_code}\n' -A 'sqlmap/1.8' http://198.51.100.2/
301
$ podman exec rl-router cat /var/log/suricata/fast.log
12/12/2026-21:03:28.895506  [**] [1:2010937:3] ET SCAN Suspicious inbound to mySQL port 3306 [**] [Classification: Potentially Bad Traffic] [Priority: 2] {TCP} 198.51.100.66:44681 -> 198.51.100.2:3306
12/12/2026-21:03:28.896650  [**] [1:2010939:3] ET SCAN Suspicious inbound to PostgreSQL port 5432 [**] [Classification: Potentially Bad Traffic] [Priority: 2] {TCP} 198.51.100.66:44681 -> 198.51.100.2:5432
12/12/2026-21:03:28.896736  [**] [1:2010935:3] ET SCAN Suspicious inbound to MSSQL port 1433 [**] [Classification: Potentially Bad Traffic] [Priority: 2] {TCP} 198.51.100.66:44681 -> 198.51.100.2:1433
12/12/2026-21:03:30.005004  [**] [1:2008538:10] ET SCAN Sqlmap SQL Injection Scan [**] [Classification: Attempted Information Leak] [Priority: 2] {TCP} 198.51.100.66:48454 -> 198.51.100.2:80
```

El firewall descartó los SYN a los puertos de bases de datos sin decir nada. Suricata los vio y avisa. Cada línea de `fast.log` es una alerta:

| Parte | Ejemplo | Qué es |
|---|---|---|
| `[1:2008538:10]` | generador : **sid** : revisión | El `sid` identifica la regla; con él se busca, se suprime o se ajusta |
| `ET SCAN Sqlmap…` | mensaje | Qué cree que pasa; `ET` = Emerging Threats, `SCAN` = la categoría |
| `Classification`, `Priority` | `Attempted Information Leak`, 2 | Tipo y gravedad (1 es la más alta) |
| `{TCP} origen -> destino` | `198.51.100.66:48454 -> 198.51.100.2:80` | Quién y a quién |

Fíjate en que el escaneo solo da alertas por los puertos «interesantes»: ET no avisa de cada SYN. En el paso 6 escribirás una regla que sí lo haga.

### Paso 4 — Lo que ve y lo que no ve

Ahora, el mismo ataque contra la web (pedir `/etc/passwd`, *path traversal*) por HTTP y por HTTPS, y una inyección SQL en la URL:

```console
$ podman exec rl-atacante curl -s -o /dev/null -w '%{http_code}\n' 'http://198.51.100.2/ver?archivo=/etc/passwd'
301
$ podman exec rl-atacante curl -sk -o /dev/null -w '%{http_code}\n' --resolve www.oficina.lab:443:198.51.100.2 'https://www.oficina.lab/ver?archivo=/etc/passwd'
404
$ podman exec rl-atacante curl -s -o /dev/null -w '%{http_code}\n' 'http://198.51.100.2/buscar?q=1+UNION+SELECT+usuario,clave+FROM+usuarios--'
301
$ podman exec rl-router tail -n 1 /var/log/suricata/fast.log
12/12/2026-21:03:32.195709  [**] [1:2049400:1] ET WEB_SERVER /etc/passwd Detected in URI [**] [Classification: Attempted Information Leak] [Priority: 2] {TCP} 198.51.100.66:48466 -> 198.51.100.2:80
```

Tres ataques y **una** alerta:

- **Por HTTP**, Suricata lee la URL y la reconoce, aunque nginx solo conteste con una redirección (301): el IDS avisa del **intento**, no de si funcionó.
- **Por HTTPS**, la URL va cifrada hasta nginx, en `srv`. El router solo ve IPs, puertos y el nombre del servidor (siguiente paso). Es el mismo límite del proxy en el 10.
- **La inyección SQL** pasó sin alerta. Las firmas son patrones concretos: si el ataque no se parece a ninguna, no hay aviso. Un IDS sin alertas no demuestra que no haya ataques.

### Paso 5 — `eve.json`: todo lo que ve

`fast.log` solo tiene alertas. `eve.json` tiene, además, un registro por cada cosa que Suricata entiende: peticiones HTTP, consultas DNS, conexiones TLS, ficheros… Una línea JSON por evento, que se lee con `jq` (en tu máquina):

```console
$ podman exec rl-router cat /var/log/suricata/eve.json | jq -r .event_type | sort | uniq -c
      5 alert
      3 fileinfo
      3 http
      1 stats
      1 tls
$ podman exec rl-router cat /var/log/suricata/eve.json | jq -c 'select(.event_type == "http") | {src_ip, url: .http.url, agente: .http.http_user_agent, estado: .http.status}' | tail -n 3
{"src_ip":"198.51.100.66","url":"/","agente":"sqlmap/1.8","estado":301}
{"src_ip":"198.51.100.66","url":"/ver?archivo=/etc/passwd","agente":"curl/8.14.1","estado":301}
{"src_ip":"198.51.100.66","url":"/buscar?q=1+UNION+SELECT+usuario,clave+FROM+usuarios--","agente":"curl/8.14.1","estado":301}
$ podman exec rl-router cat /var/log/suricata/eve.json | jq -c 'select(.event_type == "tls") | {src_ip, dest_ip, sni: .tls.sni, version: .tls.version}' | tail -n 1
{"src_ip":"198.51.100.66","dest_ip":"198.51.100.2","sni":"www.oficina.lab","version":"TLS 1.3"}
```

```anatomia
podman exec rl-router cat /var/log/suricata/eve.json | jq -c 'select(.event_type == "http") | {src_ip, url: .http.url, agente: .http.http_user_agent, estado: .http.status}' | tail -n 3
eve.json → los eventos, un JSON por línea
jq -c → procesa cada línea y la imprime compacta, en una sola línea
select(.event_type == "http") → se queda solo con los eventos de tipo `http`
{src_ip, → construye un objeto nuevo con solo los campos que interesan; `src_ip` se copia tal cual
url: .http.url → copia el campo anidado `http.url` con el nombre `url`
| tail -n 3 → de todos, muestra los 3 últimos
```

```anatomia
podman exec rl-router cat /var/log/suricata/eve.json | jq -r .event_type | sort | uniq -c
podman exec rl-router cat /var/log/suricata/eve.json → imprime el log `eve.json`: un objeto JSON por línea
| jq → procesa JSON desde la tubería
-r → salida en bruto, sin comillas
.event_type → saca solo ese campo de cada evento
| sort | uniq -c → ordena y cuenta cuántas veces sale cada tipo
```

La inyección SQL no dio alerta, pero **queda registrada**: si mañana alguien pregunta qué pidió `198.51.100.66`, está aquí. De la conexión HTTPS solo queda el SNI y la versión de TLS.

Ahora el DNS. `pc1` pregunta por un dominio de apuestas (el proxy del 10 ya lo bloquea, pero la consulta DNS sale igual):

```console
$ podman exec rl-pc1 dig +short juego.apuestas.example
$ podman exec rl-router cat /var/log/suricata/eve.json | jq -c 'select(.event_type == "dns" and .dns.type == "query") | {in_iface, src_ip, dest_ip, consulta: .dns.rrname}' | tail -n 2
{"in_iface":"lan","src_ip":"10.10.1.10","dest_ip":"10.10.1.254","consulta":"juego.apuestas.example"}
{"in_iface":"wan","src_ip":"198.51.100.2","dest_ip":"198.51.100.80","consulta":"juego.apuestas.example"}
```

La misma consulta, dos veces. En la `lan`, de `pc1` al resolvedor del router; en la `wan`, del **router** al DNS de internet. Si Suricata solo escuchara la `wan`, sabrías que alguien de la oficina preguntó por apuestas, pero no quién. Por eso escucha las dos.

### Paso 6 — Reglas propias

Las reglas ET avisan de ataques genéricos. Lo que importa en **tu** red (qué no debería pasar nunca aquí) lo escribes tú. Las de la oficina están en [`oficina.rules`](oficina.rules):

```console
$ cat exercises/11-ids/oficina.rules
# Reglas de la oficina (sid 1000000 en adelante: el rango para reglas locales)

# 1. Un ping desde internet a la oficina
alert icmp $EXTERNAL_NET any -> $HOME_NET any (msg:"OFICINA ping desde internet"; itype:8; classtype:misc-activity; sid:1000001; rev:1;)

# 2. Un equipo de la LAN pregunta por un dominio de apuestas
alert dns 10.10.0.0/16 any -> any any (msg:"OFICINA consulta DNS a un dominio de apuestas"; dns.query; content:"apuestas.example"; endswith; nocase; classtype:policy-violation; sid:1000002; rev:1;)

# 3. Alguien de internet pide el panel /admin de la web publicada
alert http $EXTERNAL_NET any -> $HOME_NET any (msg:"OFICINA acceso a /admin desde internet"; flow:established,to_server; http.uri; content:"/admin"; startswith; classtype:web-application-attack; sid:1000003; rev:1;)

# 4. Muchos SYN de un mismo origen en poco tiempo: un escaneo (una alerta por minuto como mucho)
alert tcp $EXTERNAL_NET any -> $HOME_NET any (msg:"OFICINA posible escaneo de puertos"; flags:S,12; threshold:type both, track by_src, count 20, seconds 10; classtype:attempted-recon; sid:1000004; rev:1;)
```

Una regla tiene dos partes:

- **Cabecera:** acción (`alert`), protocolo (`icmp`, `tcp`, o uno de aplicación como `dns` o `http`), origen y destino con puertos, y la dirección (`->`). Es como una regla de firewall.
- **Opciones**, entre paréntesis: `msg` (el texto de la alerta), qué buscar y dónde, `classtype` y el `sid`, que tiene que ser único (del 1 000 000 en adelante es el rango local).

Lo interesante es **dónde** busca cada una. `itype:8` es el tipo de ICMP (*echo request*). `dns.query` y `http.uri` son *buffers*: Suricata ya entendió el protocolo y la regla mira solo el nombre consultado o la URL, no el paquete entero. `content` busca el texto; `startswith`, `endswith` y `nocase` lo afinan. `flow:established,to_server` exige una conexión ya abierta y en dirección al servidor.

Cópialas y recarga sin parar Suricata (tarda unos 10 segundos):

```console
$ podman cp exercises/11-ids/oficina.rules rl-router:/etc/suricata/oficina.rules
$ podman exec rl-router suricatasc -c reload-rules
{"message": "done", "return": "OK"}
$ podman exec rl-router sh -c ': > /var/log/suricata/fast.log'
$ podman exec rl-atacante ping -c 1 198.51.100.2 >/dev/null; podman exec rl-pc1 dig +short juego.apuestas.example; podman exec rl-atacante curl -s -o /dev/null http://198.51.100.2/admin/
$ podman exec rl-router cat /var/log/suricata/fast.log
12/12/2026-21:04:09.294096  [**] [1:1000001:1] OFICINA ping desde internet [**] [Classification: Misc activity] [Priority: 3] {ICMP} 198.51.100.66:8 -> 198.51.100.2:0
12/12/2026-21:04:09.294096  [**] [1:2100366:8] GPL ICMP PING *NIX [**] [Classification: Misc activity] [Priority: 3] {ICMP} 198.51.100.66:8 -> 198.51.100.2:0
12/12/2026-21:04:09.400898  [**] [1:1000002:1] OFICINA consulta DNS a un dominio de apuestas [**] [Classification: Potential Corporate Privacy Violation] [Priority: 1] {UDP} 10.10.1.10:37147 -> 10.10.1.254:53
12/12/2026-21:04:09.496145  [**] [1:1000003:1] OFICINA acceso a /admin desde internet [**] [Classification: Web Application Attack] [Priority: 1] {TCP} 198.51.100.66:42498 -> 198.51.100.2:80
```

Las tres saltan. La de apuestas sale **con `pc1` de origen**, porque la regla pide `10.10.0.0/16` y en la `wan` el origen es el router. Y el ping da dos alertas: la tuya y una de ET (`GPL ICMP PING *NIX`) que dice lo mismo.

### Paso 7 — Menos ruido: umbrales y supresiones

Un IDS que avisa de todo es tan inútil como uno que no avisa de nada: nadie lee 10 000 alertas al día. La regla 4 lleva un **umbral**: `threshold:type both, track by_src, count 20, seconds 10` significa «si un mismo origen manda 20 SYN en 10 segundos, una alerta; y no más de una en ese intervalo». Sin el `threshold`, la regla da **100 alertas** por un solo `nmap -F` (una por cada puerto). Con él:

```console
$ podman exec rl-router sh -c ': > /var/log/suricata/fast.log'
$ podman exec rl-atacante nmap -sS -T4 -F -n -Pn 198.51.100.2 | grep -c open
2
$ podman exec rl-router grep -c 'OFICINA posible escaneo' /var/log/suricata/fast.log
1
```

| `type` | Qué hace |
|---|---|
| `limit` | Avisa las primeras N veces de cada intervalo y calla el resto |
| `threshold` | Avisa cada N coincidencias (con 100 SYN y `count 20`, 5 alertas) |
| `both` | Avisa una vez cuando se llega a N en el intervalo |

El ping duplicado se arregla de otra forma: **suprimiendo** la regla de ET, sin tocar el fichero de ET (que `suricata-update` reescribe al actualizar). Las supresiones van en `/etc/suricata/threshold.config`:

```console
$ podman exec rl-router sh -c 'printf "%s\n" "# El ping ya lo avisa la regla 1000001 de la oficina" "suppress gen_id 1, sig_id 2100366" >> /etc/suricata/threshold.config'
$ podman exec rl-router suricatasc -c reload-rules
{"message": "done", "return": "OK"}
$ podman exec rl-router sh -c ': > /var/log/suricata/fast.log'
$ podman exec rl-atacante ping -c 1 198.51.100.2 >/dev/null; sleep 1; podman exec rl-router cat /var/log/suricata/fast.log
12/12/2026-21:04:29.103763  [**] [1:1000001:1] OFICINA ping desde internet [**] [Classification: Misc activity] [Priority: 3] {ICMP} 198.51.100.66:8 -> 198.51.100.2:0
```

Ajustar así es la mayor parte del trabajo con un IDS de verdad. Cada supresión lleva un comentario con el **porqué**: dentro de seis meses alguien querrá saber por qué esa regla está callada.

### Paso 8 — Avisar no es bloquear

Suricata acaba de ver a `198.51.100.66` escanear, probar una inyección y pedir `/etc/passwd`, y **todo eso llegó a nginx**. Un IDS está al lado del camino, no en medio: si Suricata se cae, la red sigue funcionando, y si se equivoca, no corta nada. A cambio, alguien tiene que leer las alertas y actuar.

| | Dónde está | Si se cae | Si se equivoca |
|---|---|---|---|
| **IDS** (este ejercicio) | Mira una copia | La red sigue | Una alerta de más |
| **IPS** (reto 3) | En medio del camino | Según se configure: corta o deja pasar sin mirar | Corta tráfico legítimo |
| **Firewall** (03–05) | En medio del camino | Corta | Corta tráfico legítimo |

La respuesta puede ser a mano (añadir la IP a la lista de bloqueo del 05) o automática, a partir de las alertas de `eve.json`. En una empresa, las alertas no se leen en el router: se envían a un SIEM o a un analizador de logs, que las junta con las del firewall y el resto de equipos.

## Verifica

```console
$ bash exercises/11-ids/check.sh
```

El check provoca cada alerta (ping, DNS de apuestas, `/admin`, un escaneo y sqlmap) y comprueba que aparece en `fast.log`, una sola vez en el caso del escaneo, y que el ping de ET ya no sale.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Escribe una regla que avise de `UNION SELECT` en la URL, en mayúsculas o minúsculas y con lo que sea en medio. ¿La engañarías con `UNI/**/ON`?
2. ⭐⭐ La regla 2 no ve a quien entra a `https://juego.apuestas.example` por el proxy del 10, porque `pc1` no pregunta al DNS: se lo pide a Squid con `CONNECT`. Escribe una regla que lo vea en la `lan`.
3. ⭐⭐ Convierte Suricata en **IPS**: que el tráfico de internet a la DMZ pase **por** Suricata, y que una petición con `/etc/passwd` en la URL no llegue a nginx. Las demás tienen que seguir funcionando.
4. ⭐⭐⭐ Pon un segundo sensor **detrás** del TLS: un Suricata en `srv`, solo con una regla propia, que vea el `/etc/passwd` aunque llegue por HTTPS. ¿Qué IP de origen da la alerta? ¿Cómo sacas la del atacante?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Dos `content` en el mismo *buffer*; `distance:0` hace que el segundo se busque después del primero.
- **2.** Mira en `eve.json` el evento `http` de la `lan` que provoca `curl -x http://10.10.1.254:3128 https://juego.apuestas.example/`. ¿Qué método y qué URL tiene? Prueba `http.uri` y después `http.host`.
- **3.** Una regla de nftables con `queue num 0` manda los paquetes a Suricata, que se arranca con `-q 0` en lugar de `--af-packet`. La acción de la regla es `drop` en vez de `alert`. Pon la cola en una tabla aparte, con una prioridad anterior a la del filtro.
- **4.** nginx descifra y reenvía en claro a `127.0.0.1:8081`: escucha la interfaz `lo` de `srv`. Con `-S` cargas solo tu fichero de reglas (y gastas 90 MB, no 500). Para la IP, mira la configuración de nginx del 10 y la opción `xff` de `eve-log`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

No hace falta: Suricata se queda corriendo y el 12 lo usa. Para pararlo, `podman exec rl-router sh -c 'kill $(cat /var/run/suricata.pid)'`.

## Resumen

| Pieza | Para qué |
|---|---|
| IDS | Mirar una copia del tráfico y avisar; no bloquea |
| `HOME_NET` | Qué es «la oficina» para las reglas |
| `af-packet` | Qué interfaces escucha; la `lan` dice qué equipo fue |
| ET Open | Más de 50 000 firmas gratuitas de ataques conocidos |
| `fast.log` | Una línea por alerta: `sid`, mensaje, prioridad, origen y destino |
| `eve.json` | Todo lo que entiende (HTTP, DNS, TLS…), en JSON; se lee con `jq` |
| `suricatasc` | Hablar con Suricata en marcha: `reload-rules`, `iface-list`, `uptime` |
| Regla propia | Cabecera como un firewall + opciones; `sid` desde 1 000 000 |
| `dns.query`, `http.uri`, `http.host` | Buscar dentro del protocolo ya entendido |
| `threshold` / `suppress` | Menos ruido: una alerta por escaneo, sin duplicados |
| HTTPS | Solo IPs, puertos y SNI; el contenido, solo donde se descifra |
