# 09 · IPsec entre sedes

> **Objetivo:** rehacer el túnel entre la oficina y la sede 2 con **IPsec**, el protocolo que hablan los firewalls de empresa (FortiGate entre ellos) y las nubes. Verás sus dos fases (IKE y ESP), qué se negocia en cada una y cómo falla cuando los dos lados no están de acuerdo. El acceso remoto de `ana` se queda en WireGuard.

![IPsec entre las sedes: los dos routers negocian con IKE (UDP 500 y 4500) y, una vez de acuerdo, cifran el tráfico entre 10.10.0.0/16 y 10.20.0.0/16 con ESP. En cada router, una interfaz xfrm (sede2 y oficina) recoge lo que entra y sale del túnel, así que el firewall por zonas del 08 sirve sin cambios](../../docs/assets/diagrams/ipsec.svg)

Sigues con la red del 08. WireGuard es sencillo y moderno, y por eso está ganando el acceso remoto. Pero entre sedes manda IPsec: es un estándar que entienden todos los firewalls y routers del mercado, así que dos sedes con equipos de marcas distintas siempre se entienden. A cambio, es mucho más complejo: los dos lados **negocian** cómo cifrar, y cada opción que no coincide es una manera de que el túnel no levante. En este ejercicio rompes la sede 2 a propósito para aprender a leer esos fallos.

En Linux, IPsec tiene dos piezas. El **kernel** cifra y descifra los paquetes (ESP), según unas políticas y unas SA (asociaciones de seguridad, el `xfrm` de `ip xfrm`). Un demonio, **charon** de strongSwan, habla IKE con el otro extremo para acordar las claves e instala las SA en el kernel. Se maneja con `swanctl`.

## Antes de empezar

```console
$ bash exercises/09-ipsec/check.sh --pre
```

Si apagaste los equipos o reiniciaste, `bash scripts/escenario.sh 08` reconstruye la red con las dos VPN del 08.

## Pasos

### Paso 1 — Fuera WireGuard entre las sedes

```console
$ podman exec -it rl-router sh
router:/# ip link del sede2
router:/# exit
$ podman exec -it rl-router2 sh
router2:/# ip link del oficina
router2:/# exit
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Net Unreachable

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms

```

Al borrar la interfaz se fue también su ruta: el router vuelve a no saber dónde está la 10.20.0.0/16. La interfaz `vpn` de `ana` sigue en pie.

### Paso 2 — Una interfaz para el túnel

IPsec nació sin interfaces. El kernel tiene una lista de **políticas** («lo que vaya de 10.10.0.0/16 a 10.20.0.0/16, cifrarlo con esta SA») y las aplica al paquete, salga por donde salga. Es el modo **basado en políticas**. Funciona, pero el firewall no tiene una interfaz que nombrar, y el mapa de zonas del 03 deja de servir.

El modo **basado en rutas** crea una interfaz `xfrm`. Todo lo que se enruta por ella se cifra, y todo lo que llega descifrado aparece como entrado por ella, igual que con WireGuard. Si se llama `sede2`, como antes, el firewall del 08 sirve sin tocar una línea. Es también como trabaja FortiGate con sus túneles. El `if_id` es la etiqueta que une la interfaz con las SA que negociará charon:

```console
$ podman exec -it rl-router sh
router:/# ip link add sede2 type xfrm if_id 42 && ip link set sede2 up
router:/# ip route add 10.20.0.0/16 dev sede2
router:/# ip -d link show sede2
7: sede2@NONE: <NOARP,UP,LOWER_UP> mtu 1500 qdisc noqueue state UNKNOWN mode DEFAULT group default qlen 1000
    link/none  promiscuity 0 allmulti 0 minmtu 68 maxmtu 65535 
    xfrm if_id 0x2a addrgenmode random numtxqueues 1 numrxqueues 1 gso_max_size 65536 gso_max_segs 65535 tso_max_size 65536 tso_max_segs 65535 gro_max_size 65536 gso_ipv4_max_size 65536 gro_ipv4_max_size 65536 
router:/# exit
$ podman exec -it rl-router2 sh
router2:/# ip link add oficina type xfrm if_id 42 && ip link set oficina up
router2:/# ip route add 10.10.0.0/16 dev oficina
router2:/# exit
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Host Unreachable

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms

```

Ahora el router sí tiene ruta (el error pasa de *Net* a *Host Unreachable*), pero por la interfaz no sale nada: todavía no hay ninguna SA con la que cifrar.

### Paso 3 — La configuración

La configuración de cada router está en un archivo de `swanctl`. Léela con calma: cada línea es una decisión que el otro lado tiene que compartir.

```console
$ cat exercises/09-ipsec/router.conf
# Túnel IPsec del router (oficina) con router2 (sede 2). Va en /etc/swanctl/conf.d/ y se carga con  swanctl --load-all
connections {
	sede2 {                                     # el nombre de la conexión (la SA de IKE)
		version = 2                             # IKEv2
		local_addrs = 198.51.100.2              # desde dónde negocia este router…
		remote_addrs = 198.51.100.3             # …y con quién
		proposals = aes256-sha256-ecp256        # fase 1 (IKE): cifrado, integridad y grupo DH; tiene que coincidir en los dos lados
		local {
			auth = psk
			id = 198.51.100.2
		}
		remote {
			auth = psk
			id = 198.51.100.3
		}
		children {
			sede2 {                             # fase 2: la SA de ESP, la que cifra el tráfico
				local_ts = 10.10.0.0/16         # selectores de tráfico: qué redes van por el túnel
				remote_ts = 10.20.0.0/16
				esp_proposals = aes256gcm16-ecp256
				if_id_in = 42                   # basado en rutas: las SA se atan a la interfaz xfrm con if_id 42
				if_id_out = 42
			}
		}
	}
}
```

Hay dos niveles, que son las dos **fases** de IPsec:

- **Fase 1, IKE** (`connections.sede2`): los dos routers se autentican y abren un canal cifrado para negociar. Aquí se acuerdan las `proposals`: AES-256 para cifrar, SHA-256 para la integridad y ECP-256 (Diffie-Hellman con curva elíptica) para sacar una clave común sin enviarla. La autenticación es con una **clave compartida** (PSK), igual en los dos lados.
- **Fase 2, ESP** (`children.sede2`): por ese canal se acuerdan las SA que cifran el tráfico de verdad. Llevan sus propias propuestas (`esp_proposals`: AES-GCM, que cifra y autentica a la vez) y los **selectores de tráfico** (`local_ts` y `remote_ts`): qué redes viajan por el túnel. Los del otro lado tienen que ser estos mismos, pero al revés.

`router2.conf` es el espejo:

```console
$ diff exercises/09-ipsec/router.conf exercises/09-ipsec/router2.conf
1c1
< # Túnel IPsec del router (oficina) con router2 (sede 2). Va en /etc/swanctl/conf.d/ y se carga con  swanctl --load-all
---
> # Túnel IPsec de router2 (sede 2) con el router (oficina): el de router.conf, visto desde el otro lado. Va en /etc/swanctl/conf.d/ y se carga con  swanctl --load-all
3c3
< 	sede2 {                                     # el nombre de la conexión (la SA de IKE)
---
> 	oficina {                                   # el nombre de la conexión (la SA de IKE)
5,6c5,6
< 		local_addrs = 198.51.100.2              # desde dónde negocia este router…
< 		remote_addrs = 198.51.100.3             # …y con quién
---
> 		local_addrs = 198.51.100.3              # desde dónde negocia este router…
> 		remote_addrs = 198.51.100.2             # …y con quién
10c10
< 			id = 198.51.100.2
---
> 			id = 198.51.100.3
14c14
< 			id = 198.51.100.3
---
> 			id = 198.51.100.2
17,19c17,19
< 			sede2 {                             # fase 2: la SA de ESP, la que cifra el tráfico
< 				local_ts = 10.10.0.0/16         # selectores de tráfico: qué redes van por el túnel
< 				remote_ts = 10.20.0.0/16
---
> 			oficina {                           # fase 2: la SA de ESP, la que cifra el tráfico
> 				local_ts = 10.20.0.0/16         # selectores de tráfico: qué redes van por el túnel
> 				remote_ts = 10.10.0.0/16
$ echo $?
1
```

(`diff` termina con 1 cuando los archivos difieren: no es un error.) Copia cada archivo a su router. La PSK no va en ellos: se genera una al azar, una sola vez, y se escribe en un archivo aparte en los dos routers. La variable `PSK` vive en tu terminal, así que el secreto no queda en ningún archivo del taller:

```console
$ podman cp exercises/09-ipsec/router.conf rl-router:/etc/swanctl/conf.d/sede2.conf
$ podman cp exercises/09-ipsec/router2.conf rl-router2:/etc/swanctl/conf.d/oficina.conf
$ PSK=$(openssl rand -hex 32)
$ for r in router router2; do podman exec rl-$r sh -c "umask 077; printf '%s\n' 'secrets {' '	ike-sedes {' '		id-oficina = 198.51.100.2' '		id-sede2 = 198.51.100.3' '		secret = 0x$PSK' '	}' '}' > /etc/swanctl/conf.d/psk.conf"; done
$ podman exec rl-router ls -l /etc/swanctl/conf.d
total 8
-rw-------    1 root     root           160 Dec 10 19:30 psk.conf
-rw-rw-r--    1 root     root          1033 Dec 10 19:29 sede2.conf
```

32 bytes al azar (`0x` indica que va en hexadecimal) son una clave de verdad. El punto débil de la PSK es otro: es **la misma** en los dos lados y hay que hacerla llegar de uno a otro. Con muchas sedes, o si se filtra, se cambia en todas a la vez. El reto 4 la sustituye por certificados.

### Paso 4 — Negociar

Arranca charon en los dos routers y carga la configuración. `router2` solo espera; el router inicia la negociación:

```console
$ podman exec -d rl-router /usr/lib/strongswan/charon
36cb9ab7e96f11c62c6b669f75c3dc2140e55402816d36068fbb78ab25f97a41
$ podman exec -d rl-router2 /usr/lib/strongswan/charon
57e4ec1ccb18e6d059371bace9d4da3f67142fd1efa8573385b5a2a4d31d7ebd
$ podman exec rl-router2 swanctl --load-all
loaded ike secret 'ike-sedes'
no authorities found, 0 unloaded
no pools found, 0 unloaded
loaded connection 'oficina'
successfully loaded 1 connections, 0 unloaded
$ podman exec rl-router swanctl --load-all
loaded ike secret 'ike-sedes'
no authorities found, 0 unloaded
no pools found, 0 unloaded
loaded connection 'sede2'
successfully loaded 1 connections, 0 unloaded
$ podman exec rl-router swanctl --initiate --child sede2
[IKE] initiating IKE_SA sede2[1] to 198.51.100.3
[ENC] generating IKE_SA_INIT request 0 [ SA KE No N(NATD_S_IP) N(NATD_D_IP) N(FRAG_SUP) N(HASH_ALG) N(REDIR_SUP) ]
[NET] sending packet: from 198.51.100.2[500] to 198.51.100.3[500] (272 bytes)
[NET] received packet: from 198.51.100.3[500] to 198.51.100.2[500] (280 bytes)
[ENC] parsed IKE_SA_INIT response 0 [ SA KE No N(NATD_S_IP) N(NATD_D_IP) N(FRAG_SUP) N(HASH_ALG) N(CHDLESS_SUP) N(MULT_AUTH) ]
[CFG] selected proposal: IKE:AES_CBC_256/HMAC_SHA2_256_128/PRF_HMAC_SHA2_256/ECP_256
[IKE] authentication of '198.51.100.2' (myself) with pre-shared key
[IKE] establishing CHILD_SA sede2{1}
[ENC] generating IKE_AUTH request 1 [ IDi N(INIT_CONTACT) IDr AUTH SA TSi TSr N(MOBIKE_SUP) N(ADD_4_ADDR) N(ADD_4_ADDR) N(ADD_4_ADDR) N(MULT_AUTH) N(EAP_ONLY) N(MSG_ID_SYN_SUP) ]
[NET] sending packet: from 198.51.100.2[4500] to 198.51.100.3[4500] (304 bytes)
[NET] received packet: from 198.51.100.3[4500] to 198.51.100.2[4500] (224 bytes)
[ENC] parsed IKE_AUTH response 1 [ IDr AUTH SA TSi TSr N(MOBIKE_SUP) N(ADD_4_ADDR) ]
[IKE] authentication of '198.51.100.3' with pre-shared key successful
[IKE] peer supports MOBIKE
[IKE] IKE_SA sede2[1] established between 198.51.100.2[198.51.100.2]...198.51.100.3[198.51.100.3]
[IKE] scheduling rekeying in 12983s
[IKE] maximum IKE_SA lifetime 14423s
[CFG] selected proposal: ESP:AES_GCM_16_256/NO_EXT_SEQ
[IKE] CHILD_SA sede2{1} established with SPIs c5fc95e4_i c0e14705_o and TS 10.10.0.0/16 === 10.20.0.0/16
initiate completed successfully
```

Es la negociación entera de IKEv2, y son solo **dos intercambios** (cuatro paquetes):

1. **`IKE_SA_INIT`** (UDP 500): el router ofrece sus propuestas (`SA`), su mitad de Diffie-Hellman (`KE`) y un número al azar (`No`). `router2` elige una propuesta (`selected proposal`) y manda su mitad. Desde aquí los dos tienen una clave común, y lo que sigue va cifrado. Los `NATD` sirven para detectar si hay NAT por medio.
2. **`IKE_AUTH`** (UDP 4500): cada uno demuestra quién es (`IDi`/`IDr` y `AUTH`, aquí con la PSK) y, en el mismo intercambio, se crea la primera SA de ESP con sus selectores (`TSi`/`TSr`). El salto al 4500 lo hace strongSwan para poder seguir si aparece un NAT (MOBIKE).

Al final: una SA de IKE (`IKE_SA sede2[1]`) y una SA de ESP (`CHILD_SA sede2{1}`) con dos **SPI**, los números que identifican la SA de entrada (`_i`) y la de salida (`_o`). Las dos se renuevan solas antes de caducar (*rekeying*). Ahora, el tráfico:

```console
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
64 bytes from 10.20.1.10: icmp_seq=1 ttl=62 time=0.233 ms

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.233/0.233/0.233/0.000 ms
$ podman exec rl-pc4 curl -s http://10.10.2.10/
Hola desde srv
```

No has tocado el firewall: la interfaz se sigue llamando `sede2`, y sus casillas del 08 (`lan ↔ sede2`, `sede2 . dmz`) valen igual.

### Paso 5 — Las SA, por dentro

```console
$ podman exec rl-router swanctl --list-sas
sede2: #1, ESTABLISHED, IKEv2, 7968f6d9c7b5145a_i* 199ab0531402865f_r
  local  '198.51.100.2' @ 198.51.100.2[4500]
  remote '198.51.100.3' @ 198.51.100.3[4500]
  AES_CBC-256/HMAC_SHA2_256_128/PRF_HMAC_SHA2_256/ECP_256
  established 1s ago, rekeying in 12982s
  sede2: #1, reqid 1, INSTALLED, TUNNEL, ESP:AES_GCM_16-256
    installed 1s ago, rekeying in 3268s, expires in 3959s
    in  c5fc95e4 (-|0x0000002a),    530 bytes,     8 packets,     0s ago
    out c0e14705 (-|0x0000002a),    627 bytes,     7 packets,     0s ago
    local  10.10.0.0/16
    remote 10.20.0.0/16
```

Es la vista de charon: la SA de IKE arriba y la de ESP debajo, con su `if_id` (`0x2a` es 42) y lo que ha pasado por ella. charon se la ha dado al kernel, que es quien cifra. Lo puedes ver con `ip xfrm`: la **política** dice qué tráfico va por el túnel y la **SA** (*state*), con qué se cifra:

```console
$ podman exec rl-router ip xfrm policy list dir out src 10.10.0.0/16 dst 10.20.0.0/16
src 10.10.0.0/16 dst 10.20.0.0/16 
	dir out priority 383615 
	tmpl src 198.51.100.2 dst 198.51.100.3
		proto esp spi 0xc0e14705 reqid 1 mode tunnel
	if_id 0x2a
$ podman exec rl-router ip xfrm state list proto esp | head -8
src 198.51.100.2 dst 198.51.100.3
	proto esp spi 0xc0e14705 reqid 1 mode tunnel
	replay-window 0 flag af-unspec
	aead rfc4106(gcm(aes)) 0xf1b19aec9b8c753331824f50a95df09d69368538a6bec752d22e40a29031e40297f3837b 128
	lastused 2026-12-10 19:30:07
	anti-replay context: seq 0x0, oseq 0xa, bitmap 0x00000000
	if_id 0x2a
src 198.51.100.3 dst 198.51.100.2
```

```anatomia
podman exec rl-router ip xfrm policy list dir out src 10.10.0.0/16 dst 10.20.0.0/16
podman exec rl-router ip xfrm → el subsistema del kernel que aplica IPsec
policy list → lista las **políticas**: qué tráfico debe cifrarse
dir out → solo las de salida
src 10.10.0.0/16 dst 10.20.0.0/16 → filtra: de la red de la oficina a la de la sede 2
```

`mode tunnel`: el paquete original entero (con sus IP privadas) va dentro de uno nuevo entre las IP públicas de los routers. La línea `aead` es la **clave de sesión**, en claro: `root` en el router puede leerla, y con ella descifrar una captura. Por eso las SA se renuevan cada hora (el *rekeying* de arriba), y por eso tener `root` en un router de VPN es tenerlo todo.

### Paso 6 — En el cable

```console
$ podman exec -d rl-pc1 sh -c 'sleep 2; ping -c2 10.20.1.10'
d9f88f88f107fe72e74ed638c6b1926854daea323dca1a1a30745a7ec9ae20cb
$ podman exec rl-router tcpdump -ni wan -c 4 esp
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on wan, link-type EN10MB (Ethernet), snapshot length 262144 bytes
19:30:04.541388 IP 198.51.100.2 > 198.51.100.3: ESP(spi=0xc0e14705,seq=0x8), length 120
19:30:04.541470 IP 198.51.100.3 > 198.51.100.2: ESP(spi=0xc5fc95e4,seq=0x9), length 120
19:30:05.550628 IP 198.51.100.2 > 198.51.100.3: ESP(spi=0xc0e14705,seq=0x9), length 120
19:30:05.550705 IP 198.51.100.3 > 198.51.100.2: ESP(spi=0xc5fc95e4,seq=0xa), length 120
4 packets captured
4 packets received by filter
0 packets dropped by kernel
$ podman exec -d rl-pc1 sh -c 'sleep 2; ping -c1 10.20.1.10'
17525178bb589a3b6430e165fc6e9a09787c80747868d436fec3a973e7b6e526
$ podman exec rl-router tcpdump -ni sede2 -c 2
tcpdump: verbose output suppressed, use -v[v]... for full protocol decode
listening on sede2, link-type RAW (Raw IP), snapshot length 262144 bytes
19:30:07.686528 IP 10.10.1.10 > 10.20.1.10: ICMP echo request, id 36352, seq 1, length 64
19:30:07.686640 IP 10.20.1.10 > 10.10.1.10: ICMP echo reply, id 36352, seq 1, length 64
2 packets captured
2 packets received by filter
0 packets dropped by kernel
```

Es lo mismo que viste con WireGuard en el 08, con otro envoltorio. ESP no va dentro de UDP: es su propio protocolo IP, el 50, sin puertos (por eso el filtro es `esp` y no un puerto). Lleva a la vista el **SPI** de la SA y un número de secuencia (`seq`), que el otro lado usa para rechazar paquetes repetidos. Cuando hay un NAT por medio, ESP no puede atravesarlo (no tiene puertos que traducir) y viaja dentro de UDP 4500: es el **NAT-T** que detectan los `NATD` del paso 4.

### Paso 7 — Cuando no se ponen de acuerdo

Lo más habitual en IPsec es un túnel que no levanta porque un lado está configurado distinto. Provócalo: cambia en `router2` las propuestas de la fase 1 por otras más viejas, como las que tendría un equipo antiguo.

```console
$ podman exec -it rl-router2 sh
router2:/# sed -i 's/proposals = aes256-sha256-ecp256/proposals = aes128-sha1-modp2048/' /etc/swanctl/conf.d/oficina.conf
router2:/# swanctl --load-conns
loaded connection 'oficina'
successfully loaded 1 connections, 0 unloaded
router2:/# exit
$ podman exec rl-router swanctl --terminate --ike sede2
[IKE] deleting IKE_SA sede2[1] between 198.51.100.2[198.51.100.2]...198.51.100.3[198.51.100.3]
[IKE] sending DELETE for IKE_SA sede2[1]
[ENC] generating INFORMATIONAL request 2 [ D ]
[NET] sending packet: from 198.51.100.2[4500] to 198.51.100.3[4500] (80 bytes)
[NET] received packet: from 198.51.100.3[4500] to 198.51.100.2[4500] (80 bytes)
[ENC] parsed INFORMATIONAL response 2 [ ]
[IKE] IKE_SA deleted
terminate completed successfully
$ podman exec rl-router swanctl --initiate --child sede2
[IKE] initiating IKE_SA sede2[2] to 198.51.100.3
initiate failed: establishing CHILD_SA 'sede2' failed
[ENC] generating IKE_SA_INIT request 0 [ SA KE No N(NATD_S_IP) N(NATD_D_IP) N(FRAG_SUP) N(HASH_ALG) N(REDIR_SUP) ]
[NET] sending packet: from 198.51.100.2[500] to 198.51.100.3[500] (272 bytes)
[NET] received packet: from 198.51.100.3[500] to 198.51.100.2[500] (36 bytes)
[ENC] parsed IKE_SA_INIT response 0 [ N(NO_PROP) ]
[IKE] received NO_PROPOSAL_CHOSEN notify error
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Host Unreachable

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 0 received, +1 errors, 100% packet loss, time 0ms

```

`NO_PROPOSAL_CHOSEN` en la respuesta al primer paquete: `router2` no encontró ninguna propuesta del router que él aceptara, y la negociación muere en la fase 1. (La línea `initiate failed` sale antes porque va por otra salida; el orden real es el de los `[…]`.) Cada fallo deja su firma, y saber leerla es la mitad del trabajo con IPsec:

| Error | Fase | Qué no coincide |
|---|---|---|
| `NO_PROPOSAL_CHOSEN` en `IKE_SA_INIT` | 1 | `proposals`: cifrado, integridad o grupo DH de IKE |
| `AUTHENTICATION_FAILED` | 1 | La PSK, o el certificado, o los `id` |
| `NO_PROPOSAL_CHOSEN` en `IKE_AUTH` | 2 | `esp_proposals` |
| `TS_UNACCEPTABLE` | 2 | Los selectores de tráfico (`local_ts`/`remote_ts`) |
| Sin respuesta, reintentos | — | No hay ruta, o un firewall corta UDP 500/4500 o ESP (el reto 2) |

Deja `router2` como estaba:

```console
$ podman cp exercises/09-ipsec/router2.conf rl-router2:/etc/swanctl/conf.d/oficina.conf
$ podman exec rl-router2 swanctl --load-conns
loaded connection 'oficina'
successfully loaded 1 connections, 0 unloaded
$ podman exec rl-router swanctl --initiate --child sede2
[IKE] initiating IKE_SA sede2[3] to 198.51.100.3
[ENC] generating IKE_SA_INIT request 0 [ SA KE No N(NATD_S_IP) N(NATD_D_IP) N(FRAG_SUP) N(HASH_ALG) N(REDIR_SUP) ]
[NET] sending packet: from 198.51.100.2[500] to 198.51.100.3[500] (272 bytes)
[NET] received packet: from 198.51.100.3[500] to 198.51.100.2[500] (280 bytes)
[ENC] parsed IKE_SA_INIT response 0 [ SA KE No N(NATD_S_IP) N(NATD_D_IP) N(FRAG_SUP) N(HASH_ALG) N(CHDLESS_SUP) N(MULT_AUTH) ]
[CFG] selected proposal: IKE:AES_CBC_256/HMAC_SHA2_256_128/PRF_HMAC_SHA2_256/ECP_256
[IKE] authentication of '198.51.100.2' (myself) with pre-shared key
[IKE] establishing CHILD_SA sede2{2}
[ENC] generating IKE_AUTH request 1 [ IDi N(INIT_CONTACT) IDr AUTH SA TSi TSr N(MOBIKE_SUP) N(ADD_4_ADDR) N(ADD_4_ADDR) N(ADD_4_ADDR) N(MULT_AUTH) N(EAP_ONLY) N(MSG_ID_SYN_SUP) ]
[NET] sending packet: from 198.51.100.2[4500] to 198.51.100.3[4500] (304 bytes)
[NET] received packet: from 198.51.100.3[4500] to 198.51.100.2[4500] (224 bytes)
[ENC] parsed IKE_AUTH response 1 [ IDr AUTH SA TSi TSr N(MOBIKE_SUP) N(ADD_4_ADDR) ]
[IKE] authentication of '198.51.100.3' with pre-shared key successful
[IKE] peer supports MOBIKE
[IKE] IKE_SA sede2[3] established between 198.51.100.2[198.51.100.2]...198.51.100.3[198.51.100.3]
[IKE] scheduling rekeying in 13444s
[IKE] maximum IKE_SA lifetime 14884s
[CFG] selected proposal: ESP:AES_GCM_16_256/NO_EXT_SEQ
[IKE] CHILD_SA sede2{2} established with SPIs c5ff1793_i c8f9abb4_o and TS 10.10.0.0/16 === 10.20.0.0/16
initiate completed successfully
```

### WireGuard e IPsec, lado a lado

| | WireGuard (08) | IPsec (09) | En FortiGate |
|---|---|---|---|
| Identidad | Un par de claves por extremo | PSK o certificados | PSK o certificados |
| Negociación | Ninguna: el algoritmo es fijo | Fase 1 (IKE) y fase 2 (ESP), con propuestas | *Phase 1* y *Phase 2* del túnel, con las mismas propuestas |
| Qué viaja por el túnel | `allowed-ips` | Selectores de tráfico (`local_ts`, `remote_ts`) | *Phase 2 selectors* (local y remote address) |
| Interfaz | Siempre (`ip link add … type wireguard`) | Opcional: `xfrm` con `if_id` (basado en rutas) | El túnel es una interfaz (route-based) |
| En el cable | UDP (51820) | UDP 500/4500 para IKE, ESP (protocolo 50) o UDP 4500 con NAT | Lo mismo |
| Ante un desconocido | No contesta | IKE contesta en el 500 (reto 2) | Lo mismo |
| Ver el estado | `wg show` | `swanctl --list-sas`, `ip xfrm` | `diagnose vpn ike gateway list`, `diagnose vpn tunnel list` |
| Ver la negociación | No hay | La salida de `swanctl --initiate` | `diagnose debug application ike -1` |

> 🛡️ **En FortiGate:** el asistente de *VPN › IPsec Wizard* crea a la vez el túnel (una interfaz), la ruta estática hacia la otra red y las dos políticas de firewall, igual que has hecho tú a mano en los pasos 2 a 4. Cuando un túnel con otra marca no levanta, el primer paso es el mismo de aquí: activar la depuración de IKE, leer qué *notify* llega (`NO_PROPOSAL_CHOSEN`, `AUTHENTICATION_FAILED`, `TS_UNACCEPTABLE`) y comparar ese apartado en los dos lados.

## Verifica

```console
$ bash exercises/09-ipsec/check.sh
```

Comprueba que entre las sedes ya no hay WireGuard, que hay una interfaz `xfrm` con `if_id` 42 en cada router, que charon corre en los dos y la PSK solo la lee `root`, que las SA de IKE y de ESP están arriba con los selectores correctos, que las dos sedes se hablan, y que el acceso remoto de `ana` sigue funcionando.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Cambia la PSK solo en `router2` y vuelve a levantar el túnel. ¿Qué error sale y en qué fase? Arréglalo sin generar una PSK nueva.
2. ⭐⭐ Si hiciste el reto 4 del 08, `router2` tiene un firewall pensado para WireGuard. Cárgalo y mira qué le pasa al túnel. Ábrele a IPsec lo justo, y compara con `nmap -sU` lo que ve el atacante con WireGuard y con IPsec.
3. ⭐⭐ Hoy el túnel solo se levanta con `swanctl --initiate`. Haz que el router lo levante solo, la primera vez que haya tráfico hacia la sede 2.
4. ⭐⭐⭐ Sustituye la PSK por certificados firmados por la CA de la oficina (07), uno por router, con su IP pública como identidad.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** La PSK está en `/etc/swanctl/conf.d/psk.conf`; `swanctl --load-creds` la recarga. Lee la respuesta a `IKE_AUTH`.
- **2.** `swanctl --initiate … --timeout 10` evita esperar a que acaben los reintentos. ¿Qué protocolos y puertos usa IPsec? Mira el paso 6.
- **3.** `start_action` en el `children` de `swanctl.conf`. Hay un valor que instala la política y espera al primer paquete.
- **4.** `auth = pubkey` y `certs = …` en `local`. swanctl busca los certificados en `/etc/swanctl/x509/`, las claves en `private/` y las CA en `x509ca/`. Para que la identidad sea la IP, el certificado tiene que llevarla en `subjectAltName`.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

- **1.** `AUTHENTICATION_FAILED`, en `IKE_AUTH` (fase 1). Copia `psk.conf` del router a `router2` con `podman exec … cat … | podman exec -i …`.
- **2.** En `entrada`, por `wan`: `udp dport { 500, 4500 }` y `meta l4proto esp`. El `forward` no cambia: la interfaz `xfrm` de `router2` se llama `oficina`, como la de WireGuard.
- **3.** `start_action = trap` en `children.sede2` del router, y `swanctl --load-conns`. El primer paquete se pierde mientras se negocia.
- **4.** En cada router, clave y CSR con `openssl req`; en `pc2`, firma con `subjectAltName = IP:198.51.100.2` (o `.3`); copia el certificado y `ca.crt` a su sitio; en los `.conf`, `auth = pubkey` y `certs = router.crt`; borra `psk.conf`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el ejercicio 10 parte de esta red. Si la apagas o reinicias, `bash scripts/escenario.sh 09` la reconstruye (sin los retos).

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `ip link add sede2 type xfrm if_id 42` | Interfaz para un túnel IPsec basado en rutas |
| `/usr/lib/strongswan/charon` | El demonio de IKE de strongSwan |
| `swanctl --load-all` / `--load-conns` / `--load-creds` | Cargar la configuración: todo, las conexiones o los secretos |
| `swanctl --initiate --child NOMBRE` | Levantar un túnel y ver la negociación |
| `swanctl --terminate --ike NOMBRE` | Bajarlo |
| `swanctl --list-sas` | Ver las SA de IKE y de ESP |
| `ip xfrm policy` / `ip xfrm state` | Ver lo que el kernel cifra (políticas) y con qué (SA) |
| `tcpdump -ni wan esp` | Ver el tráfico ESP (protocolo 50, sin puertos) |
