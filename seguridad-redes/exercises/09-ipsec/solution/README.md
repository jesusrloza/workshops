# Soluciones · 09

**1.**
```console
$ podman exec rl-router2 sh -c "sed -i 's/secret = 0x./secret = 0x0/' /etc/swanctl/conf.d/psk.conf && swanctl --load-creds"
loaded ike secret 'ike-sedes'
$ podman exec rl-router swanctl --terminate --ike sede2 >/dev/null
$ podman exec rl-router swanctl --initiate --child sede2 | grep -E 'AUTH|failed'
initiate failed: establishing CHILD_SA 'sede2' failed
[ENC] parsed IKE_SA_INIT response 0 [ SA KE No N(NATD_S_IP) N(NATD_D_IP) N(FRAG_SUP) N(HASH_ALG) N(CHDLESS_SUP) N(MULT_AUTH) ]
[ENC] generating IKE_AUTH request 1 [ IDi N(INIT_CONTACT) IDr AUTH SA TSi TSr N(MOBIKE_SUP) N(ADD_4_ADDR) N(ADD_4_ADDR) N(ADD_4_ADDR) N(MULT_AUTH) N(EAP_ONLY) N(MSG_ID_SYN_SUP) ]
[ENC] parsed IKE_AUTH response 1 [ N(AUTH_FAILED) ]
[IKE] received AUTHENTICATION_FAILED notify error
```
El `sed` cambia el primer carácter de la clave. `IKE_SA_INIT` sale bien, porque las propuestas coinciden y la PSK todavía no se usa. El fallo llega en `IKE_AUTH`, todavía en la fase 1, cuando cada lado prueba que conoce la clave. `router2` no da más pistas que `AUTH_FAILED`, a propósito: no le dice a un desconocido qué parte ha fallado. Para arreglarlo, la clave buena se copia del router:

```console
$ podman exec rl-router cat /etc/swanctl/conf.d/psk.conf | podman exec -i rl-router2 sh -c 'cat > /etc/swanctl/conf.d/psk.conf && swanctl --load-creds'
loaded ike secret 'ike-sedes'
$ podman exec rl-router swanctl --initiate --child sede2 | tail -1
initiate completed successfully
```
`cat > archivo` reutiliza el archivo existente, que conserva sus permisos `600`.

**2.**
```console
$ podman cp exercises/08-vpn-wireguard/solution/router2.nft rl-router2:/etc/router2.nft
$ podman exec rl-router2 nft -f /etc/router2.nft
$ podman exec rl-router swanctl --terminate --ike sede2 >/dev/null
$ podman exec rl-router swanctl --initiate --child sede2 --timeout 10 | tail -2
initiate failed: CHILD_SA 'sede2' not established after 10000ms
```
Sin respuesta: el firewall solo deja entrar el 51820 de WireGuard, y el `IKE_SA_INIT` muere en la cadena `entrada` de `router2`. Sin `--timeout`, charon reintenta durante casi tres minutos antes de rendirse. [`router2.nft`](router2.nft) abre IKE y ESP:

```console
$ podman cp exercises/09-ipsec/solution/router2.nft rl-router2:/etc/router2.nft
$ podman exec rl-router2 nft -f /etc/router2.nft
$ podman exec rl-router swanctl --initiate --child sede2 | tail -1
initiate completed successfully
$ podman exec rl-pc1 ping -c1 -W2 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
64 bytes from 10.20.1.10: icmp_seq=1 ttl=62 time=0.227 ms

--- 10.20.1.10 ping statistics ---
1 packets transmitted, 1 received, 0% packet loss, time 0ms
rtt min/avg/max/mdev = 0.227/0.227/0.227/0.000 ms
$ podman exec rl-pc4 curl -s http://10.10.2.10/
Hola desde srv
$ podman exec rl-atacante nmap -n -Pn -sU -p 500,4500 198.51.100.3
Starting Nmap 7.97 ( https://nmap.org ) at 2026-12-10 19:34 +0000
Nmap scan report for 198.51.100.3
Host is up (0.00012s latency).

PORT     STATE         SERVICE
500/udp  open          isakmp
4500/udp open|filtered nat-t-ike
MAC Address: BE:C1:BF:E8:EB:0A (Unknown)

Nmap done: 1 IP address (1 host up) scanned in 1.38 seconds
```
La cadena `reenvio` no cambia, porque la interfaz `xfrm` de `router2` se llama `oficina`, como la de WireGuard. Elegir bien el nombre de la interfaz en el paso 2 ahorra tocar el firewall.

La diferencia está en el `nmap`. Con WireGuard, el 51820 sale `open|filtered`: no contesta a nadie que no traiga una clave conocida. El 500 de IKE sale `open`: charon contesta al `IKE_SA_INIT` de cualquiera (aquí, a la sonda de `nmap`), porque la autenticación llega después, en `IKE_AUTH`. Un atacante sabe que ahí hay una VPN IPsec, y puede intentar sacarle más (`ike-version` de `nmap`) o cargarla de negociaciones a medias. Como `router2` solo habla con la oficina, se puede cerrar más: `ip saddr 198.51.100.2` en las dos reglas. Es lo que hace FortiGate cuando el túnel tiene la IP remota fija: solo atiende IKE de ese par.

**3.**
```console
$ podman exec rl-router sh -c "sed -i 's/^\(\t*\)if_id_out = 42$/&\n\1start_action = trap/' /etc/swanctl/conf.d/sede2.conf && grep -n start_action /etc/swanctl/conf.d/sede2.conf && swanctl --load-conns"
23:				start_action = trap
loaded connection 'sede2'
successfully loaded 1 connections, 0 unloaded
$ podman exec rl-router swanctl --terminate --ike sede2 >/dev/null
$ podman exec rl-router swanctl --list-sas
$ podman exec rl-pc1 ping -c3 10.20.1.10
PING 10.20.1.10 (10.20.1.10) 56(84) bytes of data.
From 10.10.1.254 icmp_seq=1 Destination Host Unreachable
64 bytes from 10.20.1.10: icmp_seq=2 ttl=62 time=0.247 ms
64 bytes from 10.20.1.10: icmp_seq=3 ttl=62 time=0.218 ms

--- 10.20.1.10 ping statistics ---
3 packets transmitted, 2 received, +1 errors, 33.3333% packet loss, time 2040ms
rtt min/avg/max/mdev = 0.218/0.232/0.247/0.014 ms
$ podman exec rl-router swanctl --list-sas | head -2
sede2: #7, ESTABLISHED, IKEv2, b61cd0f52e0d2698_i* 63c8cdfc32bf4088_r
  local  '198.51.100.2' @ 198.51.100.2[4500]
```
Con `trap`, charon instala en el kernel una política «trampa» sin SA. El primer paquete que la cumple no se puede cifrar: se pierde, y el kernel avisa a charon (un *acquire*), que negocia en ese momento. Por eso falla el primer ping y no los demás. Las otras opciones son `start`, que levanta el túnel al cargar la configuración, y `none`, que es lo de ahora.

En producción se añade la **detección de pares muertos** (DPD): `dpd_delay = 30s` en la conexión y `dpd_action = trap` en el `children`. Si el otro lado deja de contestar (un reinicio, un corte), charon borra las SA en vez de seguir cifrando hacia la nada, y la trampa vuelve a levantar el túnel con el siguiente paquete. En FortiGate son *Dead Peer Detection* y *Auto-negotiate*.

**4.**
```console
$ for r in router:198.51.100.2 router2:198.51.100.3; do n=${r%%:*} ip=${r#*:}; podman exec rl-$n openssl req -new -newkey ec -pkeyopt ec_paramgen_curve:P-256 -noenc -keyout /etc/swanctl/private/$n.key -out /tmp/$n.csr -subj "/O=Oficina Lab/CN=$n" 2>/dev/null; podman exec rl-$n cat /tmp/$n.csr | podman exec -i rl-pc2 sh -c "cat > /tmp/$n.csr && printf '%s\n' 'basicConstraints = CA:FALSE' 'keyUsage = critical, digitalSignature' 'subjectAltName = IP:$ip' > /tmp/$n.ext && openssl x509 -req -in /tmp/$n.csr -CA /root/ca/ca.crt -CAkey /root/ca/ca.key -days 365 -extfile /tmp/$n.ext 2>/dev/null" | podman exec -i rl-$n sh -c "cat > /etc/swanctl/x509/$n.crt"; podman exec rl-pc2 cat /root/ca/ca.crt | podman exec -i rl-$n sh -c 'cat > /etc/swanctl/x509ca/ca.crt'; done
$ podman exec rl-router openssl x509 -in /etc/swanctl/x509/router.crt -noout -subject -issuer -ext subjectAltName
subject=O=Oficina Lab, CN=router
issuer=O=Oficina Lab, CN=CA de la oficina
X509v3 Subject Alternative Name: 
    IP Address:198.51.100.2
$ podman exec rl-router sh -c "sed -i 's/auth = psk/auth = pubkey/; /id = 198.51.100.2/a\			certs = router.crt' /etc/swanctl/conf.d/sede2.conf && rm /etc/swanctl/conf.d/psk.conf"
$ podman exec rl-router2 sh -c "sed -i 's/auth = psk/auth = pubkey/; /id = 198.51.100.3/a\			certs = router2.crt' /etc/swanctl/conf.d/oficina.conf && rm /etc/swanctl/conf.d/psk.conf"
$ podman exec rl-router sed -n 8,16p /etc/swanctl/conf.d/sede2.conf
		local {
			auth = pubkey
			id = 198.51.100.2
			certs = router.crt
		}
		remote {
			auth = pubkey
			id = 198.51.100.3
		}
$ podman exec rl-router2 swanctl --load-all
loaded certificate from '/etc/swanctl/x509/router2.crt'
loaded certificate from '/etc/swanctl/x509ca/ca.crt'
loaded ECDSA key from '/etc/swanctl/private/router2.key'
no authorities found, 0 unloaded
no pools found, 0 unloaded
loaded connection 'oficina'
successfully loaded 1 connections, 0 unloaded
$ podman exec rl-router swanctl --load-all
loaded certificate from '/etc/swanctl/x509/router.crt'
loaded certificate from '/etc/swanctl/x509ca/ca.crt'
loaded ECDSA key from '/etc/swanctl/private/router.key'
no authorities found, 0 unloaded
no pools found, 0 unloaded
loaded connection 'sede2'
successfully loaded 1 connections, 0 unloaded
$ podman exec rl-router swanctl --terminate --ike sede2 >/dev/null
$ podman exec rl-router swanctl --initiate --child sede2 | grep -E 'authentication|cert|established|failed|completed'
[IKE] received cert request for "O=Oficina Lab, CN=CA de la oficina"
[IKE] sending cert request for "O=Oficina Lab, CN=CA de la oficina"
[IKE] authentication of '198.51.100.2' (myself) with ECDSA_WITH_SHA256_DER successful
[IKE] sending end entity cert "O=Oficina Lab, CN=router"
[IKE] received end entity cert "O=Oficina Lab, CN=router2"
[CFG]   using certificate "O=Oficina Lab, CN=router2"
[CFG]   using trusted ca certificate "O=Oficina Lab, CN=CA de la oficina"
[CFG] checking certificate status of "O=Oficina Lab, CN=router2"
[CFG] certificate status is not available
[IKE] authentication of '198.51.100.3' with ECDSA_WITH_SHA256_DER successful
[IKE] IKE_SA sede2[8] established between 198.51.100.2[198.51.100.2]...198.51.100.3[198.51.100.3]
[IKE] CHILD_SA sede2{11} established with SPIs c3dec472_i c52a33ec_o and TS 10.10.0.0/16 === 10.20.0.0/16
initiate completed successfully
```
Es lo mismo que el 07, ahora entre routers. Cada uno pide un certificado de «CA de la oficina» (`cert request`), presenta el suyo y comprueba el del otro contra la CA. Además, la identidad que se negocia (`id = 198.51.100.3`) tiene que estar en el certificado: sin `subjectAltName = IP:…`, `router2` presentaría un certificado válido pero de otra identidad, y la autenticación fallaría.

Lo que se gana frente a la PSK:
- **No hay secreto compartido.** Cada clave privada se crea en su router y no sale de él.
- **Una sede nueva no toca las demás.** Basta con un certificado nuevo firmado por la misma CA.
- **Se puede revocar un router** sin cambiar nada en los otros. La línea `certificate status is not available` avisa de que no hay lista de revocación (CRL) que consultar; una PKI de verdad la publica.

En FortiGate, el certificado del equipo se importa en *System › Certificates*, la CA como *CA Certificate*, y en la fase 1 del túnel se elige *Signature* en lugar de *Pre-shared Key*.
