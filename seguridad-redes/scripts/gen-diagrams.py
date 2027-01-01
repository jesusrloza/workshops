"""Genera los diagramas SVG de docs/assets/diagrams. Uso: python3 scripts/gen-diagrams.py docs/assets/diagrams"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "_shared"))
from diagrams import *  # noqa: E402,F401,F403  (D, esc…)

# 1. reconocimiento (01)
d = D("reconocimiento", 760, 400, "Lo que ve un atacante: desde internet, una IP con el puerto 80; con una ruta, el router le deja llegar a toda la oficina; desde la LAN, todos los servicios de srv, también el eco olvidado del 5000/udp")
d.rect(16, 40, 222, 262, "d-zone"); d.text(28, 64, "INTERNET", "d-ttl", "start"); d.text(226, 64, "198.51.100.0/24", "d-mono", "end")
d.box(30, 84, 194, 76, "atacante", "198.51.100.66", "d-r", mono=True, icon="skull")
d.box(30, 210, 194, 70, "web", "198.51.100.80", mono=True, icon="server")
d.box(296, 146, 160, 92, "router", "wan · 198.51.100.2", "d-a", "NAT y DNAT :80", mono=True, icon="router")
d.rect(512, 40, 232, 262, "d-zp"); d.text(524, 64, "OFICINA", "d-ttl", "start")
d.box(526, 84, 204, 76, "LAN", "10.10.1.0/24", "d-t", "pc1 · pc2 · pc3", mono=True, icon="laptop")
d.box(526, 200, 204, 86, "srv (DMZ)", "10.10.2.10", "d-t", "53 · 80 · 443 · 5000/udp", mono=True, icon="server")
d.arrow(226, 140, 292, 172, "①", lx=262, ly=146)
d.arrow(458, 172, 522, 124, "②", purple=True, lx=482, ly=138)
d.arrow(458, 214, 522, 236, "DNAT", lx=490, ly=214)
d.arrow(628, 162, 628, 196, "③", purple=True, lx=644, ly=184)
d.text(24, 332, "① Desde internet, la oficina es una IP con un puerto abierto: el 80 que publica el DNAT.", "d-sm", "start")
d.text(24, 354, "② Con una ruta hacia 10.10.0.0/16, el router lo reenvía todo: NAT no es un firewall.", "d-sm", "start")
d.text(24, 376, "③ Desde la LAN se ve cada servicio de srv, también el eco del 5000/udp que nadie recordaba.", "d-sm", "start")
d.save()

# 2. firewall de host (02)
d = D("firewall-host", 760, 360, "Firewall de host en srv: la cadena entrada acepta las conexiones establecidas, el DNS, la web, el HTTPS y el ping; lo demás se apunta en el log (NFLOG 1) y se descarta")
d.box(16, 70, 180, 76, "La oficina", "pc1 · resolvedor", "d-t", "y web por el DNAT", mono=True, icon="laptop")
d.box(16, 206, 180, 76, "Un escaneo", "22 · 5000/udp · …", "d-r", mono=True, icon="skull")
d.rect(240, 30, 292, 282, "d-zp")
d.icon(256, 44, "brick-wall", 20); d.text(284, 60, "srv · cadena entrada", "d-txt", "start")
rules = [("ct state established,related", "ok"), ("iifname lo · icmp echo", "ok"), ("tcp dport { 53, 80, 443 }", "ok"),
         ("udp dport 53", "ok"), ("log group 1", None), ("policy drop", "no")]
for i, (r, k) in enumerate(rules):
    y = 98 + i * 34
    if k: d.icon(256, y - 15, "check" if k == "ok" else "ban", 18, "d-ico-" + k)
    d.text(284, y, r, "d-mono", "start")
d.box(584, 70, 160, 92, "servicios", "dnsmasq · httpd", "d-t", "socat (443)", mono=True, icon="server")
d.arrow(198, 108, 236, 108, kind="ok")
d.arrow(534, 116, 580, 116, kind="ok")
d.arrow(198, 244, 236, 244, kind="no")
d.arrow(534, 244, 580, 244)
d.box(584, 206, 160, 76, "log", "nflog:1", mono=True, icon="file-text", sub2="tcpdump · tshark")
d.text(380, 340, "Las respuestas a lo que inicia srv (su curl a internet) entran por la primera regla, la del estado.", "d-mut")
d.save()

# 3. firewall por zonas (03): la matriz del mapa zonas
d = D("firewall-zonas", 760, 380, "Firewall por zonas en el router: de la LAN a internet todo, de la LAN a la DMZ la web y el ping, de la DMZ a internet la web y el DNS, de internet a la DMZ solo lo publicado con DNAT; de la DMZ y de internet a la LAN, nada")
zonas = [("LAN", "lan", "laptop"), ("DMZ", "dmz", "server"), ("Internet", "wan", "globe")]
celdas = {(0, 1): ("ok", "web y ping", "jump lan_dmz"), (0, 2): ("ok", "todo", "accept"),
          (1, 0): ("no", "nada", "sin casilla: drop"), (1, 2): ("ok", "web y DNS", "jump dmz_wan"),
          (2, 0): ("no", "nada", "sin casilla: drop"), (2, 1): ("ok", "lo publicado", "ct status dnat")}
d.text(110, 52, "origen ↓ · destino →", "d-mut")
for j, (z, i, ico) in enumerate(zonas):
    d.box(210 + j * 180, 24, 172, 56, z, i, mono=True, icon=ico)
for i, (z, n, ico) in enumerate(zonas):
    y = 96 + i * 76
    d.box(16, y, 180, 64, z, n, mono=True, icon=ico)
    for j in range(3):
        x = 210 + j * 180
        if i == j:
            d.rect(x, y, 172, 64, "d-zone"); d.text(x + 86, y + 37, "—", "d-mut"); continue
        k, t, sub = celdas[(i, j)]
        d.rect(x, y, 172, 64, "d-box")
        d.icon(x + 12, y + 22, "check" if k == "ok" else "ban", 20, "d-ico-" + k)
        d.text(x + 42, y + 28, t, "d-txt", "start")
        d.text(x + 42, y + 47, sub, "d-mono" if k == "ok" else "d-mut", "start")
d.text(380, 342, "iifname . oifname vmap @zonas: lo que no tiene casilla sigue hacia abajo, a log group 1 y policy drop.", "d-mut")
d.text(380, 362, "Las respuestas no necesitan casilla: entran por ct state established,related, la primera regla.", "d-mut")
d.save()

# 4. DNAT (04): solo se traduce lo que va a la IP pública
d = D("dnat", 760, 400, "DNAT en el router: lo que llega a 198.51.100.2 por el 80 o el 443 se traduce a srv (10.10.2.10) y la cadena reenvio lo acepta con ct status dnat; lo que va a cualquier otra dirección de la oficina no se traduce y se descarta")
d.rect(16, 40, 222, 262, "d-zone"); d.text(28, 64, "INTERNET", "d-ttl", "start"); d.text(226, 64, "198.51.100.0/24", "d-mono", "end")
d.box(30, 84, 194, 76, "web", "198.51.100.80", mono=True, icon="server", key="web")
d.box(30, 206, 194, 76, "atacante", "198.51.100.66", "d-r", mono=True, icon="skull", key="atacante")
d.box(286, 134, 180, 116, "router", "ip daddr 198.51.100.2", "d-a", "→ 10.10.2.10", mono=True, icon="router", key="router")
d.rect(512, 40, 232, 262, "d-zp"); d.text(524, 64, "OFICINA", "d-ttl", "start")
d.box(526, 84, 204, 76, "srv (DMZ)", "10.10.2.10", "d-t", "80 · 443", mono=True, icon="server", key="srv")
d.box(526, 206, 204, 76, "LAN", "10.10.1.0/24", "d-t", "pc1 · pc2 · pc3", mono=True, icon="laptop")
d.arrow(226, 122, 282, 162, kind="ok")
d.arrow(468, 162, 522, 122, kind="ok")
d.arrow(226, 244, 282, 222)
d.arrow(468, 222, 522, 244, kind="no")
with d.static():
    d.text(248, 128, "①", "d-mono"); d.text(248, 250, "②", "d-mono")
    d.text(24, 332, "① A la IP pública, por el 80 o el 443: el NAT lo traduce a srv y el filtro lo acepta (ct status dnat).", "d-sm", "start")
    d.text(24, 354, "② A cualquier otra dirección (10.10.1.77:80): no se traduce, es internet → LAN y se descarta.", "d-sm", "start")
    d.text(24, 376, "Desde la LAN, la IP pública también lleva a srv (hairpin): la regla mira el destino, no la interfaz.", "d-sm", "start")
WEB, VIP, SRV, ATK, LAN = "198.51.100.80:60358", "198.51.100.2:80", "10.10.2.10:80", "198.51.100.66:52974", "10.10.1.77:80"
d.anim(nodes={"web": 127, "atacante": 127, "router": 376, "srv": 628}, lane=316, h=466,
       table=dict(x=196, y=382, w=368, title="conntrack del router", rows=[f"{WEB} → {VIP}", f"  responde {SRV}"]),
       steps=[
    dict(at="web", src=WEB, dst=VIP, cap="web pide la página a 198.51.100.2:80, la IP pública de la oficina."),
    dict(at="router", src=WEB, dst=VIP, cap="Llega al router por la wan. El NAT va antes que el filtro."),
    dict(at="router", src=WEB, dst=SRV, chg="dst", rows=2, hit=1, cap="DNAT: el destino pasa a ser srv, 10.10.2.10:80, y conntrack apunta el cambio."),
    dict(at="router", src=WEB, dst=SRV, rows=2, cap="El filtro ya ve el destino traducido: la casilla internet → DMZ lo acepta (ct status dnat)."),
    dict(at="srv", src=WEB, dst=SRV, rows=2, cap="srv recibe la petición de 198.51.100.80: el origen no se tocó."),
    dict(at="srv", src=SRV, dst=WEB, back=1, chg="src dst", rows=2, cap="srv contesta a web. No sabe nada de la traducción."),
    dict(at="router", src=VIP, dst=WEB, back=1, chg="src", rows=2, hit=0, cap="conntrack reconoce la conexión y deshace el cambio: la respuesta sale de 198.51.100.2:80."),
    dict(at="web", src=VIP, dst=WEB, back=1, rows=2, cap="web recibe la respuesta de la IP a la que llamó. srv nunca se vio desde fuera."),
    dict(at="atacante", src=ATK, dst=LAN, rows=2, cap="El atacante, con una ruta, prueba 10.10.1.77:80, una dirección de la LAN."),
    dict(at="router", src=ATK, dst=LAN, drop=1, rows=2, cap="No va a la IP pública: no se traduce. Es internet → LAN, sin casilla: se descarta."),
])
d.save()

# 5. conntrack (05): lo conocido entra por la primera regla; lo nuevo baja por la lista
d = D("conntrack", 760, 400, "La tabla de conexiones del router: lo que pertenece a una conexión conocida se acepta en la primera regla; solo lo nuevo baja hasta la lista de bloqueo, el límite por IP y la regla del log, que también tiene su propio límite")
d.box(16, 62, 180, 76, "Conocida", "ESTABLISHED", "d-t", "ya en la tabla", mono=True, icon="laptop")
d.box(16, 214, 180, 76, "Nueva", "198.51.100.66", "d-r", "primer SYN", mono=True, icon="skull", key="nueva")
d.rect(240, 30, 300, 300, "d-zp n-router")
d.icon(256, 44, "brick-wall", 20); d.text(284, 60, "router · reenvio y wan_dmz", "d-txt", "start")
rules = [("ct state established,related", "ok"), ("vmap @zonas → wan_dmz", None), ("ip saddr @bloqueados", "no"),
         ("add @ritmo { ip saddr limit … }", "no"), ("ct status dnat", "ok"), ("limit rate 10/second log", None),
         ("policy drop", "no")]
with d.static():
    for i, (r, k) in enumerate(rules):
        y = 96 + i * 34
        if k: d.icon(256, y - 15, "check" if k == "ok" else "ban", 18, "d-ico-" + k)
        d.text(284, y, r, "d-mono", "start")
d.box(584, 62, 160, 76, "conntrack", "262 144 entradas", mono=True, icon="gauge", sub2="5 días si calla", key="conntrack")
d.box(584, 214, 160, 76, "log", "nflog:1", mono=True, icon="file-text", sub2="como mucho 10/s")
d.arrow(198, 92, 236, 92, kind="ok")
d.arrow(542, 100, 580, 100, both=True)
d.arrow(198, 252, 236, 252)
d.arrow(542, 266, 580, 252)
with d.static():
    d.text(380, 358, "Solo el primer paquete de cada conexión recorre la lista: los demás, a la primera regla.", "d-mut")
    d.text(380, 380, "Por eso un veto no corta lo ya abierto: hay que borrarlo también de la tabla (conntrack -D).", "d-mut")
ATK, VIP, SRV = "198.51.100.66:52974", "198.51.100.2:80", "10.10.2.10:80"
d.anim(nodes={"nueva": 122, "router": 390}, lane=342, h=410,
       table=dict(x=252, y=72, w=276, dy=30, title="reglas, de arriba abajo",
                  rows=[("✓ " if k == "ok" else "✗ " if k == "no" else "  ") + r for r, k in rules]),
       steps=[
    dict(at="nueva", src=ATK, dst=VIP, rows=7, cap="El atacante abre una conexión con la web publicada. Su primer SYN no está en la tabla."),
    dict(at="router", src=ATK, dst=SRV, chg="dst", rows=7, cap="El DNAT ya lo llevó a srv. No es de una conexión conocida: baja por la lista."),
    dict(at="router", src=ATK, dst=SRV, rows=7, hit=4, cap="No está vetado ni pasa del límite por IP: «ct status dnat» lo acepta."),
    dict(at="router", src=ATK, dst=SRV, rows=7, lit="conntrack", cap="conntrack apunta la conexión. Los paquetes que sigan ya son ESTABLISHED."),
    dict(at="router", src=ATK, dst=SRV, rows=7, hit=0, cap="El siguiente paquete entra por la primera regla, sin bajar por la lista."),
    dict(at="router", src=ATK, dst=SRV, rows=7, hit=0, cap="Lo vetas en @bloqueados… y sigue entrando: la primera regla va antes que el veto."),
    dict(at="router", src=ATK, dst=SRV, drop=1, rows=7, hit=2, lit="conntrack", cap="Con conntrack -D se borra la entrada: el siguiente paquete baja y @bloqueados lo descarta."),
])
d.save()

# 6. bastión SSH (06)
d = D("ssh-bastion", 760, 400, "Ana, desde casa (web), entra con ssh -J: la primera conexión va a la IP pública del router, que la traduce a srv, el bastión de la DMZ; la segunda va de srv a pc1 por el 22, la única casilla de la DMZ a la LAN. La clave privada se queda en casa; el atacante solo ve un SSH que pide clave")
d.rect(16, 40, 222, 262, "d-zone"); d.text(28, 64, "INTERNET", "d-ttl", "start"); d.text(226, 64, "198.51.100.0/24", "d-mono", "end")
d.box(30, 84, 194, 76, "casa de ana (web)", "id_ed25519", "d-t", "la clave privada", mono=True, icon="laptop")
d.box(30, 206, 194, 76, "atacante", "198.51.100.66", "d-r", mono=True, icon="skull")
d.box(286, 134, 180, 116, "router", "198.51.100.2:22", "d-a", "→ 10.10.2.10:22", mono=True, icon="router")
d.rect(512, 40, 232, 262, "d-zp"); d.text(524, 64, "OFICINA", "d-ttl", "start")
d.box(526, 84, 204, 76, "srv · bastión (DMZ)", "authorized_keys", "d-t", "PermitOpen *:22", mono=True, icon="server")
d.box(526, 206, 204, 76, "pc1 (LAN)", "10.10.1.10:22", "d-t", "solo desde srv", mono=True, icon="laptop")
d.arrow(226, 122, 282, 162, "①", kind="ok", lx=248, ly=128)
d.arrow(468, 162, 522, 122, kind="ok")
d.arrow(628, 162, 628, 202, "②", purple=True, lx=644, ly=188)
d.arrow(226, 244, 282, 222, "solo claves", kind="no", lx=330, ly=270)
d.text(24, 332, "① ssh -J ana@198.51.100.2: el DNAT lleva el 22 de la IP pública a srv, que solo acepta claves.", "d-sm", "start")
d.text(24, 354, "② srv abre el túnel hasta pc1:22 (casilla dmz → lan); la sesión con pc1 se cifra de punta a punta desde casa.", "d-sm", "start")
d.text(24, 376, "En el bastión no hay ninguna clave privada: si alguien lo toma, no encuentra con qué saltar a la LAN.", "d-sm", "start")
d.save()

# 7. TLS y PKI (07): la cadena de confianza y el mTLS del panel
d = D("tls-pki", 760, 400, "La cadena de confianza: la CA de la oficina (en pc2) firma el certificado de srv y el de ana. pc1 confía en la CA, así que acepta el certificado de srv; srv también confía en ella, así que en el puerto 8443 acepta el certificado de ana y rechaza cualquier otro")
d.box(270, 24, 220, 84, "CA de la oficina (pc2)", "ca.crt · CA:TRUE", "d-a", "ca.key no sale de aquí", mono=True, icon="shield")
d.box(30, 196, 230, 92, "pc1 · ana", "confía en ca.crt", "d-t", "ana.crt (clientAuth)", mono=True, icon="laptop")
d.box(500, 196, 230, 92, "srv · www.oficina.lab", "www.crt (serverAuth)", "d-t", ":443 y :8443 (mTLS)", mono=True, icon="server")
d.box(270, 312, 220, 60, "certificado falso", "CN=ana, autofirmado", "d-r", mono=True, icon="skull")
d.arrow(320, 110, 180, 192, "firma", lx=226, ly=144)
d.arrow(440, 110, 580, 192, "firma", lx=534, ly=144)
d.arrow(264, 226, 496, 226, "TLS :443 ✓", kind="ok", lx=380, ly=216)
d.arrow(264, 262, 496, 262, "mTLS :8443 ✓ ana.crt", purple=True, lx=380, ly=252)
d.arrow(492, 340, 560, 292, kind="no")
d.text(560, 352, "unknown ca", "d-mono", "start")
d.save()

# 8. VPN con WireGuard (08): el acceso remoto de ana y el túnel entre sedes
d = D("vpn-wireguard", 760, 400, "Ana, desde casa (web), entra en la oficina por un túnel de WireGuard hasta el router (UDP 51820): por internet solo viaja UDP cifrado, y dentro la zona vpn llega a la DMZ como la LAN. Un segundo túnel une el router con router2, de la sede 2. El atacante ya no ve el SSH, y el 51820 no le contesta")
d.rect(16, 40, 222, 262, "d-zone"); d.text(28, 64, "INTERNET", "d-ttl", "start"); d.text(226, 64, "198.51.100.0/24", "d-mono", "end")
d.box(30, 84, 194, 76, "casa de ana (web)", "vpn 10.10.9.2", "d-t", "ana.key", mono=True, icon="laptop", key="web")
d.box(30, 206, 194, 76, "atacante", "198.51.100.66", "d-r", mono=True, icon="skull", key="atacante")
d.box(286, 84, 180, 116, "router", "vpn :51820", "d-a", "sede2 :51821", mono=True, icon="router", key="router")
d.rect(512, 40, 232, 166, "d-zp"); d.text(524, 64, "OFICINA", "d-ttl", "start"); d.text(732, 64, "10.10.0.0/16", "d-mono", "end")
d.box(526, 76, 204, 52, "srv (DMZ)", "10.10.2.10", "d-t", mono=True, icon="server", key="srv")
d.box(526, 140, 204, 52, "pc1 (LAN)", "10.10.1.10", "d-t", mono=True, icon="laptop")
d.rect(286, 226, 458, 84, "d-zp"); d.text(732, 246, "SEDE 2 · 10.20.0.0/16", "d-ttl", "end")
d.box(300, 252, 180, 50, "router2", "oficina :51820", "d-a", mono=True, icon="router")
d.box(552, 252, 178, 50, "pc4", "10.20.1.10", "d-t", mono=True, icon="laptop")
d.arrow(226, 122, 282, 122, purple=True)
d.arrow(468, 116, 522, 102, kind="ok")
d.arrow(226, 244, 282, 186, "22 ✗ · 51820 calla", kind="no", lx=128, ly=297)
d.arrow(390, 202, 390, 248, purple=True, both=True)
d.arrow(482, 277, 548, 277, kind="ok")
with d.static():
    d.text(254, 112, "①", "d-mono"); d.text(406, 230, "②", "d-mono")
    d.text(24, 340, "① ana entra por la VPN: por internet solo viaja UDP cifrado; dentro, la zona vpn llega a la DMZ como la LAN.", "d-sm", "start")
    d.text(24, 362, "② Un túnel entre router y router2 une las dos sedes por internet, que cuenta como un solo salto.", "d-sm", "start")
    d.text(24, 384, "La IP pública ya no publica el 22, y el 51820 no contesta a quien no tenga una clave autorizada.", "d-sm", "start")
# Animado: el ping de ana a srv del paso 6 del 08 (tcpdump -ni wan y -ni vpn en el router; son dos pings, el mismo
# en los dos lados del túnel) y el nmap -sU del paso 5 (el 51820 sale open|filtered: no contesta).
ANA, RT, WEB, SRV = "10.10.9.2", "198.51.100.2:51820", "198.51.100.80:52724", "10.10.2.10"
UDP = "UDP, length 128"
d.anim(nodes={"web": 170, "router": 376, "srv": 590}, lane=322, pw=306, h=556,
       fields=(("origen", "src"), ("destino", "dst"), ("proto", "pro"), ("dentro", "dat")),
       table=dict(x=16, y=428, w=728, dy=20, title="tcpdump en el router: -i wan y -i vpn", rows=[
           "wan  IP 198.51.100.80.52724 > 198.51.100.2.51820: UDP, length 128",
           "vpn  IP 10.10.9.2 > 10.10.2.10: ICMP echo request, id 17824, seq 1, length 64",
           "vpn  IP 10.10.2.10 > 10.10.9.2: ICMP echo reply, id 17824, seq 1, length 64",
           "wan  IP 198.51.100.2.51820 > 198.51.100.80.52724: UDP, length 128"]),
       steps=[
    dict(at="web", src=ANA, dst=SRV, pro="ICMP echo request", dat="en claro: length 64",
         cap="ana, desde casa, hace ping a srv. Su ruta lleva la 10.10.0.0/16 por vpn: sale con la IP del túnel, 10.10.9.2."),
    dict(at="web", src=WEB, dst=RT, pro=UDP, dat=f"cifrado: {ANA} → {SRV}", chg="src dst pro dat",
         cap="WireGuard lo cifra con la clave de sesión del handshake y lo mete en UDP hacia el endpoint del router."),
    dict(at="router", src=WEB, dst=RT, pro=UDP, dat=f"cifrado: {ANA} → {SRV}", rows=4, hit=0,
         cap="En internet solo se ve UDP entre IP públicas, 128 bytes como cualquier ping. Ni ICMP, ni srv, ni la 10.10.9.2."),
    dict(at="router", src=ANA, dst=SRV, pro="ICMP echo request", dat="en claro: length 64", chg="src dst pro dat", rows=4, hit=1,
         cap="Lo descifra con la clave de ana y lo acepta solo si el origen está en sus allowed-\u2060ips: 10.10.9.2/32."),
    dict(at="srv", src=ANA, dst=SRV, pro="ICMP echo request", dat="en claro: length 64", rows=4, lit="router",
         cap="Entra por la interfaz vpn, una zona más: la casilla vpn . dmz salta a lan_dmz, y llega a srv."),
    dict(at="router", back=1, src=SRV, dst=ANA, pro="ICMP echo reply", dat="en claro: length 64", chg="src dst pro", rows=4, hit=2,
         cap="srv contesta a la 10.10.9.2. Al router le llega en claro, por la DMZ, y lo enruta hacia la interfaz vpn."),
    dict(at="web", back=1, src=RT, dst=WEB, pro=UDP, dat=f"cifrado: {SRV} → {ANA}", chg="src dst pro dat", rows=4, hit=3,
         cap="El par de 10.10.9.2 es ana (allowed-\u2060ips): cifra con su clave y lo manda a donde ana escribió la última vez."),
    dict(at="web", back=1, src=SRV, dst=ANA, pro="ICMP echo reply", dat="en claro: length 64", chg="src dst pro dat", rows=4,
         cap="web lo descifra: la respuesta de srv sale por su interfaz vpn como si ana estuviera en la oficina."),
    dict(at="router", drop=1, lit="atacante", src="198.51.100.66:…", dst=RT, pro="UDP (sonda de nmap)", dat="sin clave autorizada", chg="src pro dat",
         cap="El atacante sondea el 51820. Sin una clave autorizada, se tira sin contestar: nmap dice open|filtered."),
])
d.save()

# 9. IPsec (09): IKE negocia, ESP cifra, y la interfaz xfrm lo une con el firewall por zonas
d = D("ipsec", 760, 400, "IPsec entre las sedes: los dos routers negocian con IKE (UDP 500 y 4500) y, una vez de acuerdo, cifran el tráfico entre 10.10.0.0/16 y 10.20.0.0/16 con ESP. En cada router, una interfaz xfrm (sede2 y oficina) recoge lo que entra y sale del túnel, así que el firewall por zonas del 08 sirve sin cambios")
d.rect(16, 40, 200, 240, "d-zp"); d.text(28, 64, "OFICINA", "d-ttl", "start"); d.text(204, 64, "10.10.0.0/16", "d-mono", "end")
d.box(30, 84, 172, 60, "pc1 (LAN)", "10.10.1.10", "d-t", mono=True, icon="laptop", key="pc1")
d.box(30, 160, 172, 60, "srv (DMZ)", "10.10.2.10", "d-t", mono=True, icon="server")
d.rect(544, 40, 200, 240, "d-zp"); d.text(556, 64, "SEDE 2", "d-ttl", "start"); d.text(732, 64, "10.20.0.0/16", "d-mono", "end")
d.box(558, 122, 172, 60, "pc4", "10.20.1.10", "d-t", mono=True, icon="laptop", key="pc4")
d.box(228, 84, 116, 136, "router", "198.51.100.2", "d-a", "xfrm sede2", mono=True, icon="router", key="router")
d.box(416, 84, 116, 136, "router2", "198.51.100.3", "d-a", "xfrm oficina", mono=True, icon="router", key="router2")
d.arrow(204, 114, 224, 130, kind="ok")
d.arrow(204, 190, 224, 174, kind="ok")
d.arrow(534, 152, 554, 152, kind="ok")
d.arrow(348, 124, 412, 124, both=True)
d.arrow(348, 184, 412, 184, purple=True, both=True)
d.rect(228, 236, 304, 44, "d-zone"); d.text(380, 263, "INTERNET", "d-ttl")
d.text(380, 114, "IKE", "d-mono"); d.text(380, 174, "ESP", "d-mono")
with d.static():
    d.text(358, 114, "①", "d-mono"); d.text(358, 174, "②", "d-mono")
    d.text(24, 316, "① IKE (UDP 500, después 4500): los routers se autentican (PSK o certificados) y acuerdan propuestas y selectores.", "d-sm", "start")
    d.text(24, 340, "② ESP (protocolo 50): el kernel cifra los paquetes de 10.10.0.0/16 ↔ 10.20.0.0/16 con las SA que instaló charon.", "d-sm", "start")
    d.text(24, 364, "La interfaz xfrm (if_id 42) se llama sede2, como el túnel del 08: el firewall por zonas no cambia.", "d-sm", "start")
# Animado: la negociación del paso 4 del 09 (swanctl --initiate), las SA del paso 5 (swanctl --list-sas, recortadas),
# el ESP del paso 6 (tcpdump -ni wan esp; el interior, de tcpdump -ni sede2) y el NO_PROPOSAL_CHOSEN del paso 7.
R1, R2, PC1, PC4 = "198.51.100.2", "198.51.100.3", "10.10.1.10", "10.20.1.10"
INI, AUT = "UDP · IKE_SA_INIT", "UDP · IKE_AUTH"
OUT, IN = "ESP(spi=0xc0e14705,seq=0x8)", "ESP(spi=0xc5fc95e4,seq=0x9)"
d.anim(nodes={"pc1": 160, "router": 286, "router2": 474, "pc4": 600}, lane=294, pw=306, h=556,
       fields=(("origen", "src"), ("destino", "dst"), ("proto", "pro"), ("dentro", "dat")),
       table=dict(x=16, y=400, w=728, title="swanctl --list-sas en el router", rows=[
           "sede2: #1, ESTABLISHED, IKEv2", "sede2: #1, reqid 1, INSTALLED, TUNNEL, ESP:AES_GCM_16-256",
           "in  c5fc95e4 (-|0x0000002a)", "out c0e14705 (-|0x0000002a)", "local  10.10.0.0/16", "remote 10.20.0.0/16"]),
       steps=[
    dict(at="router2", src=f"{R1}:500", dst=f"{R2}:500", pro=INI, dat="en claro: SA KE No",
         cap="Fase 1, por UDP 500 y en claro: el router ofrece sus propuestas (SA) y su mitad de Diffie-\u2060Hellman (KE)."),
    dict(at="router", back=1, src=f"{R2}:500", dst=f"{R1}:500", pro=INI, dat="en claro: SA KE No", chg="src dst",
         cap="router2 elige una propuesta (AES_CBC_256…) y manda su mitad: ya comparten una clave que nunca viajó."),
    dict(at="router2", src=f"{R1}:4500", dst=f"{R2}:4500", pro=AUT, dat="cifrado: IDi AUTH SA TSi TSr", chg="src dst pro dat",
         cap="IKE_AUTH, ya cifrado y por el 4500: quién es (IDi), la prueba con la PSK (AUTH) y qué redes van al túnel (TS)."),
    dict(at="router", back=1, src=f"{R2}:4500", dst=f"{R1}:4500", pro=AUT, dat="cifrado: IDr AUTH SA TSi TSr", chg="src dst dat",
         rows=6, hit=1, cap="router2 se autentica y acepta los selectores. charon instala en el kernel la SA de ESP: un SPI por sentido."),
    dict(at="router", src=PC1, dst=PC4, pro="ICMP echo request", dat="en claro: length 64", chg="src dst pro dat", rows=6, hit=5,
         cap="pc1 hace ping a pc4. El router lo enruta por sede2, y el destino cae en los selectores del túnel."),
    dict(at="router", src=R1, dst=R2, pro=OUT, dat=f"cifrado: {PC1} → {PC4}", chg="src dst pro dat", rows=6, hit=3,
         cap="El kernel lo mete entero, cifrado, en un paquete nuevo entre las IP públicas, con el SPI de la SA de salida."),
    dict(at="router2", src=R1, dst=R2, pro=OUT, dat=f"cifrado: {PC1} → {PC4}", rows=6,
         cap="En internet solo se ven dos IP públicas, el protocolo 50 (sin puertos), el SPI y 120 bytes. Nada de dentro."),
    dict(at="pc4", src=PC1, dst=PC4, pro="ICMP echo request", dat="en claro: length 64", chg="src dst pro dat", rows=6, lit="router2",
         cap="router2 busca la SA por el SPI, descifra y saca el original por su interfaz oficina: pc4 lo recibe tal cual."),
    dict(at="router", back=1, src=R2, dst=R1, pro=IN, dat=f"cifrado: {PC4} → {PC1}", chg="src dst pro dat", rows=6, hit=2,
         cap="La respuesta vuelve cifrada con la SA del otro sentido: otro SPI. El seq sube en cada paquete (anti-replay)."),
    dict(at="pc1", back=1, src=PC4, dst=PC1, pro="ICMP echo reply", dat="en claro: length 64", chg="src dst pro dat", rows=6, lit="router",
         cap="El router la descifra y entra por sede2, como con WireGuard: el firewall por zonas la trata como en el 08."),
    dict(at="router", back=1, drop=1, src=f"{R2}:500", dst=f"{R1}:500", pro=INI, dat="en claro: N(NO_PROP)", chg="src dst pro dat",
         cap="Si router2 solo acepta otras propuestas (paso 7), contesta NO_PROPOSAL_CHOSEN: el túnel muere en la fase 1."),
])
d.save()

# 10. Proxy (Squid en el router, hacia fuera) y proxy inverso (nginx en srv, hacia dentro)
d = D("proxy", 760, 400, "Dos proxies en la oficina. Hacia fuera, pc1 ya no puede abrir webs de internet directamente: el firewall rechaza los puertos 80 y 443 de lan a wan, y la navegación pasa por Squid, en el router (10.10.1.254:3128), que apunta y filtra cada petición. Hacia dentro, lo que llega a la IP pública por el 80 y el 443 va, por el DNAT del 04, a nginx en srv, que termina el TLS y reenvía a la aplicación, que solo escucha en 127.0.0.1:8081")
d.rect(16, 40, 232, 240, "d-zp"); d.text(28, 64, "OFICINA", "d-ttl", "start"); d.text(236, 64, "10.10.0.0/16", "d-mono", "end")
d.box(30, 84, 204, 60, "pc1 (LAN)", "10.10.1.10", "d-t", mono=True, icon="laptop", key="pc1")
d.box(30, 176, 204, 84, "srv (DMZ)", "nginx :80 :443", "d-t", "app 127.0.0.1:8081", mono=True, icon="server", key="srv")
d.box(300, 84, 160, 176, "router", "Squid :3128", "d-a", "DNAT 80, 443", mono=True, icon="router", key="router")
d.rect(512, 40, 232, 240, "d-zone"); d.text(524, 64, "INTERNET", "d-ttl", "start"); d.text(732, 64, "198.51.100.0/24", "d-mono", "end")
d.box(526, 84, 204, 60, "www.ejemplo.org", "198.51.100.80", "d-t", mono=True, icon="globe", key="www")
d.box(526, 190, 204, 60, "visitante", "web, atacante", "d-r", mono=True, icon="laptop", key="visitante")
d.arrow(236, 100, 296, 100, kind="no"); d.text(253, 84, "80, 443", "d-sm", "start")
d.arrow(236, 130, 296, 130, purple=True)
d.arrow(464, 114, 522, 114, kind="ok")
d.arrow(522, 220, 464, 220, purple=True)
d.arrow(296, 220, 238, 220, kind="ok")
with d.static():
    d.text(266, 122, "①", "d-mono"); d.text(493, 212, "②", "d-mono")
    d.text(24, 316, "① La LAN solo navega por Squid (3128): el firewall rechaza el 80 y el 443 directos, y el proxy apunta y filtra cada URL.", "d-sm", "start")
    d.text(24, 340, "Con HTTPS, Squid solo ve el nombre (CONNECT); para ver la URL tiene que descifrar con su propia CA.", "d-sm", "start")
    d.text(24, 364, "② Lo que llega a la IP pública va, por el DNAT, a nginx: termina el TLS, añade cabeceras y reenvía a la aplicación.", "d-sm", "start")
# Animado: pasos 3, 2 y 4 (curl de pc1 directo y por Squid, y access.log de Squid, sin la hora ni los ms) y paso 6
# (curl de web a la IP pública y access.log de nginx). Sin el puerto de origen donde la guía no lo enseña.
PC, SQ, WWW, RT = "10.10.1.10", "10.10.1.254:3128", "198.51.100.80", "198.51.100.2"
d.anim(nodes={"pc1": 161, "srv": 161, "router": 380, "www": 599, "visitante": 599}, lane=296, pw=290, h=512,
       fields=(("origen", "src"), ("destino", "dst"), ("pide", "req")),
       table=dict(x=16, y=384, w=728, dy=20, title="access.log: Squid (router) y nginx (srv)", rows=[
           "squid  10.10.1.10 TCP_MISS/200 323 GET http://www.ejemplo.org/",
           "squid  10.10.1.10 TCP_DENIED/403 3919 GET http://www.ejemplo.org/descargas/programa.exe",
           "squid  10.10.1.10 TCP_TUNNEL/200 1769 CONNECT www.ejemplo.org:443",
           'nginx  198.51.100.80 "GET / HTTP/1.1" 200 15']),
       steps=[
    dict(at="router", drop=1, lit="pc1", src=PC, dst=f"{WWW}:80", req="GET / (directo)",
         cap="pc1 intenta ir directo a www.ejemplo.org:80. La cadena lan_wan lo rechaza con un reset: falla en 1 ms."),
    dict(at="router", src=PC, dst=SQ, req="GET http://www.ejemplo.org/", chg="dst req",
         cap="Con http_proxy, pc1 se lo pide a Squid, en el router. Al proxy le manda la URL completa, no solo la ruta."),
    dict(at="www", src=RT, dst=f"{WWW}:80", req="GET /", chg="src dst req",
         cap="Squid abre su propia conexión con la web, desde la IP del router: son dos conexiones, no una."),
    dict(at="pc1", back=1, src=SQ, dst=PC, req="200 OK + Via: … (squid)", chg="src dst req", rows=1, hit=0,
         cap="Squid le pasa la respuesta, con su cabecera Via, y apunta en access.log quién pidió qué URL."),
    dict(at="router", drop=1, src=PC, dst=SQ, req="GET …/programa.exe", chg="src dst req", rows=2, hit=1,
         cap="Por HTTP, Squid ve la URL: acaba en .exe, la acl ejecutables lo prohíbe y contesta 403. No sale nada."),
    dict(at="router", src=PC, dst=SQ, req="CONNECT www.ejemplo.org:443", chg="req", rows=2, lit="pc1",
         cap="El mismo archivo por HTTPS: pc1 solo pide un túnel con CONNECT. Squid ve el nombre y el puerto, nada más."),
    dict(at="www", src=RT, dst=f"{WWW}:443", req="cifrado: …/programa.exe", chg="src dst req", rows=3, hit=2,
         cap="Dentro del túnel van bytes cifrados de pc1 a web (TCP_TUNNEL): el .exe pasa y la regla de URL no se entera."),
    dict(at="router", src=WWW, dst=f"{RT}:443", req="cifrado: GET /", chg="src dst req", rows=3, lit="visitante",
         cap="Hacia dentro: web, desde internet, pide https://www.oficina.lab/ a la IP pública de la oficina."),
    dict(at="srv", src=WWW, dst="10.10.2.10:443", req="cifrado: GET /", chg="dst", rows=3,
         cap="El DNAT del 04 lo lleva al 443 de srv, donde ahora escucha nginx. El origen no cambia."),
    dict(at="srv", src="127.0.0.1", dst="127.0.0.1:8081", req="GET / + X-Forwarded-For", chg="src dst req", rows=3,
         cap="nginx termina el TLS y reenvía en claro a la aplicación, en 127.0.0.1:8081: desde fuera no se llega a ella."),
    dict(at="visitante", back=1, src=f"{RT}:443", dst=WWW, req="200 OK + HSTS, nosniff, DENY", chg="src dst req", rows=4, hit=3,
         cap="La respuesta sale con Server: nginx y tres cabeceras de seguridad; el log de nginx tiene la IP real de web."),
])
d.save()

# 11. IDS (11): Suricata en el router mira una copia del tráfico de wan y lan
d = D("ids", 760, 466, "Suricata en el router de la oficina, escuchando una copia del tráfico de dos interfaces: wan (internet, donde están el atacante y la web pública) y lan (pc1, pc2 y pc3). No está en el camino de los paquetes: solo mira y escribe alertas en fast.log y todo lo que ve en eve.json. Lo que va cifrado por HTTPS hasta nginx en srv solo lo ve por fuera: IPs, puertos y el nombre del servidor (SNI)")
d.rect(16, 40, 222, 232, "d-zone"); d.text(28, 64, "INTERNET", "d-ttl", "start"); d.text(226, 64, "198.51.100.0/24", "d-mono", "end")
d.box(30, 84, 194, 70, "atacante", "198.51.100.66", "d-r", mono=True, icon="skull")
d.box(30, 180, 194, 70, "web", "198.51.100.80", mono=True, icon="server")
d.rect(286, 84, 180, 156, "d-a"); d.icon(296, 94, "router", 18); d.text(376, 112, "router")
for i, t in enumerate(("wan 198.51.100.2", "dmz 10.10.2.254", "lan 10.10.1.254")):
    d.text(376, 140 + i * 20, t, "d-mono")
d.text(376, 222, "DNAT 80, 443", "d-mut")
d.rect(512, 40, 232, 232, "d-zp"); d.text(524, 64, "OFICINA", "d-ttl", "start"); d.text(732, 64, "10.10.0.0/16", "d-mono", "end")
d.box(526, 76, 204, 84, "srv (DMZ)", "10.10.2.10", "d-t", "nginx → 127.0.0.1:8081", mono=True, icon="server")
d.box(526, 176, 204, 84, "LAN", "pc1 10.10.1.10", "d-t", "pc2 · pc3", mono=True, icon="laptop")
d.arrow(226, 118, 282, 118)
d.arrow(468, 118, 522, 118, "②", lx=495, ly=108)
d.arrow(468, 218, 522, 218, both=True)
d.box(286, 292, 180, 76, "Suricata", "af-packet", "d-p", "copia de wan y lan", mono=True, icon="radar")
d.el.append('<path d="M254 118 V310 H286" class="d-zp"/>'); d.text(262, 210, "①", "d-mono", "start")
d.el.append('<path d="M495 218 V310 H466" class="d-zp"/>'); d.text(487, 266, "①", "d-mono", "end")
d.box(30, 292, 194, 76, "fast.log", "alertas", sub2="una línea por regla", icon="file-text")
d.box(526, 292, 204, 76, "eve.json", "http · dns · tls · flow", sub2="todo lo que ve", mono=True, icon="file-text")
d.arrow(284, 344, 228, 344, "③", purple=True, lx=256, ly=336)
d.arrow(468, 344, 522, 344, purple=True)
d.text(24, 398, "① Escucha wan y lan: en la lan se ve qué equipo fue (pc1, pc2…); en la wan todo sale de la IP del router.", "d-sm", "start")
d.text(24, 420, "② HTTP se lee entero; HTTPS, solo IPs, puertos y SNI: el TLS lo termina nginx, en srv.", "d-sm", "start")
d.text(24, 442, "③ Solo avisa, no bloquea: está fuera del camino. El IPS de los retos va en medio, con nft queue.", "d-sm", "start")
d.save()

# 12. Análisis de tráfico (12): un minuto capturado en el router, cuatro cosas raras
d = D("analisis-trafico", 760, 520, "Un minuto de tráfico capturado en el router, por la wan y la lan a la vez, en /tmp/oficina.pcapng. Dentro hay cuatro cosas raras mezcladas con la navegación normal de pc1: el atacante escanea 1000 puertos de la IP pública; pc3 abre 15 conexiones SSH seguidas contra srv; pc2 saca un archivo troceado en consultas DNS a cdn-fotos.example; y pc2 pide la misma URL por el proxy cada 5 segundos exactos. Suricata solo avisa del escaneo")
d.box(16, 24, 200, 84, "pc1 · normal", "10.10.1.10", sub2="navega a saltos", mono=True, icon="laptop")
d.box(280, 24, 200, 84, "router", "tshark -i wan -i lan", "d-a", "→ /tmp/oficina.pcapng", mono=True, icon="router")
d.box(544, 24, 200, 84, "Suricata (11)", "fast.log: 1 alerta", "d-p", "solo la del ①", icon="radar")
d.arrow(218, 66, 276, 66)
d.arrow(380, 110, 380, 144, purple=True); d.text(390, 132, "2814 paquetes", "d-mono", "start")
d.rect(16, 148, 728, 284, "d-zp"); d.text(28, 172, "En la captura: cuatro cosas raras", "d-ttl", "start")
cards = (
    ("① atacante 198.51.100.66", True, ("1000 puertos de la IP pública en 0,03 s", "SYN sin ACK: 998 contestan RST"), "-z conv,ip"),
    ("② pc3 → srv:22", False, ("15 conexiones SSH en 1,2 s", "iguales: mismo tamaño, una cada 80 ms"), "-z conv,tcp"),
    ("③ pc2 → DNS", False, ("un archivo troceado en nombres largos:", "1.666f6c….sync.cdn-fotos.example"), "xxd -r -p → clientes.csv"),
    ("④ pc2 → proxy :3128", False, ("la misma URL cada 5,0 s: una baliza", "pc1, en cambio: 11, 6, 14 s"), "frame.time_relative"),
)
for i, (ttl, alerta, (l1, l2), cmd) in enumerate(cards):
    x, y = 30 + (i % 2) * 356, 186 + (i // 2) * 120
    d.rect(x, y, 344, 108, "d-r")
    d.text(x + 16, y + 26, ttl, "d-txt", "start")
    d.rect(x + 232, y + 10, 100, 24, "d-t" if alerta else "d-box", 6)
    d.text(x + 282, y + 27, "Suricata ✔" if alerta else "Suricata —", "d-sm")
    d.text(x + 16, y + 50, l1, "d-sm", "start")
    d.text(x + 16, y + 70, l2, "d-mono" if l2.startswith("1.") else "d-sm", "start")
    d.text(x + 16, y + 94, cmd, "d-mono", "start")
d.text(24, 460, "① Lo ruidoso tiene firma: Suricata avisó del escaneo al momento, con la regla 4 de la oficina.", "d-sm", "start")
d.text(24, 482, "② ③ ④ No tienen firma: SSH va cifrado, y el DNS y el proxy parecen normales. Se ven por la forma del tráfico:", "d-sm", "start")
d.text(24, 504, "cuántas conexiones, cuánto miden y cada cuánto. tshark relee el archivo (-r) todas las veces que haga falta.", "d-sm", "start")
d.save()

# 14. Segmentación y zero trust: hasta dónde llega pc3, comprometido
d = D("zero-trust", 760, 400, "pc3, un equipo comprometido de la LAN, ya no llega a lo que no necesita. Este-oeste: pc1 y pc3 hablan sin pasar por el router, así que es el firewall de host de pc1 el que corta su SSH a pc3. Norte-sur: el router deja la web de srv a toda la LAN y el SSH solo a @admins (pc1 y la VPN de ana). El panel está detrás de nginx, en /admin/: entra el certificado de ana firmado por la CA; sin él, 403, venga de la IP que venga")
d.rect(16, 40, 244, 262, "d-zp"); d.text(28, 64, "LAN", "d-ttl", "start"); d.text(248, 64, "10.10.1.0/24", "d-mono", "end")
d.box(30, 84, 216, 76, "pc1 · ana", "22 solo desde srv", "d-t", "ana.crt (CA del 07)", mono=True, icon="laptop")
d.box(30, 206, 216, 76, "pc3", "comprometido", "d-r", mono=True, icon="skull")
d.box(300, 134, 156, 116, "router", "lan_dmz", "d-a", "22 solo @admins", mono=True, icon="router")
d.rect(496, 40, 248, 262, "d-zone"); d.text(508, 64, "DMZ", "d-ttl", "start"); d.text(732, 64, "10.10.2.10", "d-mono", "end")
d.box(510, 84, 220, 92, "srv · nginx :443", "/admin/ → panel", "d-t", "solo CN=ana de la CA", mono=True, icon="server")
d.box(510, 206, 220, 76, "srv · 22 y 8443", "SSH y el panel aparte", "d-t", mono=True, icon="server")
d.arrow(138, 204, 138, 164, "①", kind="no", lx=110, ly=190)
d.arrow(248, 122, 296, 160, "③", purple=True, lx=284, ly=124)
d.arrow(458, 160, 506, 130, purple=True)
d.arrow(248, 232, 296, 222, kind="ok")
d.arrow(458, 200, 506, 160, "web", kind="ok", lx=494, ly=206)
d.arrow(458, 236, 506, 244, "②", kind="no", lx=482, ly=268)
d.text(24, 332, "① Este-oeste: pc1 y pc3 hablan sin pasar por el router; solo el firewall de host de pc1 puede cortar a pc3.", "d-sm", "start")
d.text(24, 354, "② Norte-sur: el router deja la web (80, 443) a toda la LAN, y el SSH solo a @admins (pc1 y la VPN de ana).", "d-sm", "start")
d.text(24, 376, "③ El panel, detrás de nginx en /admin/: entra el certificado de ana; sin él, 403, venga de la IP que venga.", "d-sm", "start")
d.save()
