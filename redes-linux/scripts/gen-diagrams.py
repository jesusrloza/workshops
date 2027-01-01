"""Genera los diagramas SVG de docs/assets/diagrams. Uso: python3 scripts/gen-diagrams.py docs/assets/diagrams"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "_shared"))
from diagrams import *  # noqa: E402,F401,F403  (D, esc…)


def cable(d, x1, y1, x2, y2):
    """Un cable: línea sin flecha (no tiene sentido de circulación)."""
    d.el.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" class="d-arr"/>')


# 1. laboratorio (00b)
d = D("laboratorio", 760, 330, "El laboratorio: cada equipo es un contenedor con su propia pila de red; cada red rl-* es un switch sin salida; la red de tu máquina no se toca")
d.rect(16, 16, 728, 298, "d-zone"); d.text(100, 42, "TU MÁQUINA", "d-ttl")
d.box(40, 64, 200, 90, "rl-pc1", "eth0 · 10.10.1.10/24", "d-t", "sus IPs, rutas y firewall", mono=True)
d.box(280, 64, 200, 90, "rl-pc2", "eth0 · 10.10.1.20/24", "d-t", "sus IPs, rutas y firewall", mono=True)
d.box(40, 216, 440, 56, "rl-lan", "switch: solo une a los equipos enchufados", "d-p")
cable(d, 140, 156, 140, 214); cable(d, 380, 156, 380, 214)
d.text(150, 190, "eth0", "d-mono", "start"); d.text(390, 190, "eth0", "d-mono", "start")
d.box(536, 64, 184, 90, "Tu red", "wlan0 · 192.168.x.x", "d-box", "la de siempre, intacta", mono=True)
d.rect(536, 216, 184, 56, "d-r")
d.text(628, 240, "✕ sin conexión", "d-txt"); d.text(628, 258, "--internal: sin salida", "d-mono")
d.text(380, 300, "Entras en un equipo con  podman exec -it rl-pc1 sh  · todo sin sudo", "d-mono")
d.save()

# 2. arp (03)
d = D("arp", 760, 320, "ARP: pc1 pregunta por broadcast quién tiene 10.10.1.20; el switch lo reparte a todos; pc2 contesta con su MAC solo a pc1")
d.box(16, 130, 170, 84, "pc1", "10.10.1.10", "d-t", "MAC 26:7a:…:2d:f0", mono=True, key="pc1")
d.box(320, 142, 150, 60, "rl-lan", "switch", "d-p", key="sw")
d.box(560, 60, 180, 84, "pc2", "10.10.1.20", "d-t", "MAC 0e:c0:…:68:38", mono=True, key="pc2")
d.box(560, 210, 180, 84, "pc3", "10.10.1.30", "d-box", "lo recibe y lo ignora", mono=True, key="pc3")
with d.static():
    d.arrow(188, 172, 316, 172, "① who-has .20?", purple=True, ly=162)
    d.arrow(472, 160, 556, 112, purple=True)
    d.arrow(472, 186, 556, 244, purple=True)
    d.text(395, 228, "destino ff:ff:ff:ff:ff:ff", "d-mono")
    d.text(395, 246, "(broadcast: sale por todos los puertos)", "d-mut")
    d.arrow(0, 0, 0, 0, path="M558,78 L101,78 L101,126")
    d.text(334, 66, "② 10.10.1.20 is-at 0e:c0:…:68:38 · solo a pc1 (unicast)", "d-mono")
    d.text(101, 240, "pc1 lo guarda en su", "d-mut"); d.text(101, 256, "tabla de vecinos (ip neigh)", "d-mut")
# Animado: las capturas de los pasos 6 y 7 del 03 y la tabla del switch (bridge fdb). pc2 y pc3 comparten x: pc2 va con (x, y).
M1, M2, BC = "26:7a:17:dc:2d:f0", "0e:c0:13:58:68:38", "ff:ff:ff:ff:ff:ff"
REQ, REP = "who-has 10.10.1.20?", "10.10.1.20 is-at 0e:c0:…"
d.anim(nodes={"pc1": 136, "sw": 395, "pc2": (425, 66)}, lane=230, pw=240, h=420,
       fields=(("origen", "src"), ("destino", "dst"), ("mensaje", "q")),
       table=dict(x=16, y=316, w=400, title="lo que se aprende", rows=[
           f"switch: {M1} en veth0 (pc1)", f"switch: {M2} en veth1 (pc2)",
           f"pc1: 10.10.1.20 lladdr {M2} REACHABLE"]),
       steps=[
    dict(at="pc1", src=M1, dst=BC, q=REQ,
         cap="pc1 quiere hablar con 10.10.1.20, pero no sabe su MAC: lo pregunta a todos, a ff:ff:ff:ff:ff:ff."),
    dict(at="sw", src=M1, dst=BC, q=REQ, rows=1, hit=0,
         cap="El switch apunta en qué puerto está la MAC de pc1 y, como es broadcast, saca la trama por todos."),
    dict(at="pc2", src=M1, dst=BC, q=REQ, lit="pc3", rows=1,
         cap="Les llega a pc2 y a pc3. pc3 no es 10.10.1.20 y la ignora; pc2 sí, y contesta."),
    dict(at="sw", back=1, src=M2, dst=M1, q=REP, chg="src dst q", rows=2, hit=1,
         cap="pc2 contesta solo a la MAC de pc1 (unicast). El switch aprende en qué puerto está pc2."),
    dict(at="pc1", back=1, src=M2, dst=M1, q=REP, rows=3, hit=2,
         cap="Como ya sabe dónde está pc1, el switch la manda solo por veth0: pc3 no la ve. pc1 la guarda en ip neigh."),
    dict(at="pc2", src=M1, dst=M2, q="(ICMP echo request)", chg="src dst q", rows=3,
         cap="Ya puede ir el ping, de MAC a MAC: el switch lo manda solo al puerto de pc2, y pc3 tampoco lo ve."),
])
d.save()

# 3. router (04)
d = D("router", 760, 330, "La oficina: pc1 y pc2 en la LAN 10.10.1.0/24, srv en la DMZ 10.10.2.0/24 y el router con una pata en cada red")
d.rect(16, 40, 230, 236, "d-zp"); d.text(70, 64, "RL-LAN", "d-ttl"); d.text(176, 64, "10.10.1.0/24", "d-mono")
d.box(34, 84, 194, 70, "pc1", "eth0 · 10.10.1.10", "d-t", "default via .254", mono=True)
d.box(34, 180, 194, 70, "pc2", "eth0 · 10.10.1.20", "d-t", "10.10.2.0/24 via .254", mono=True)
d.box(304, 118, 152, 100, "router", "ip_forward=1", "d-a", "un Linux con dos patas", mono=True)
d.rect(514, 40, 230, 236, "d-zp"); d.text(568, 64, "RL-DMZ", "d-ttl"); d.text(674, 64, "10.10.2.0/24", "d-mono")
d.box(532, 133, 194, 70, "srv", "eth0 · 10.10.2.10", "d-t", "default via .254", mono=True)
cable(d, 246, 168, 304, 168); cable(d, 456, 168, 514, 168)
d.text(275, 160, "lan", "d-mono"); d.text(275, 186, ".254", "d-mono")
d.text(485, 160, "dmz", "d-mono"); d.text(485, 186, ".254", "d-mono")
d.text(380, 304, "Cada salto por un router resta 1 al TTL: pc1 → srv llega con ttl 63", "d-mut")
d.save()

# 4. capas (00-conceptos)
d = D("capas", 760, 330, "Encapsulación: al enviar, cada capa añade su cabecera delante de lo que le da la capa de arriba; al recibir se quitan en orden inverso")
rows = [("Aplicación", "lo que quieres enviar", []),
        ("Transporte", "+ puertos", [("TCP", ":51234 → :80", "d-t", 110)]),
        ("Red", "+ IPs", [("IP", "10.10.1.10 → 10.10.2.10", "d-p", 190), ("TCP", "", "d-t", 110)]),
        ("Enlace", "+ MACs", [("Ethernet", "MAC → MAC", "d-a", 110), ("IP", "", "d-p", 190), ("TCP", "", "d-t", 110)])]
for i, (capa, que, heads) in enumerate(rows):
    y = 40 + i * 64
    d.text(24, y + 22, capa, "d-txt", "start"); d.text(24, y + 40, que, "d-mut", "start")
    x = 590 - sum(w for *_, w in heads)
    for t, sub, cls, w in heads:
        d.rect(x, y, w, 48, cls); d.text(x + w / 2, y + (22 if sub else 29), t, "d-sm")
        if sub: d.text(x + w / 2, y + 39, sub, "d-mono")
        x += w
    d.rect(590, y, 150, 48, "d-box"); d.text(665, y + 22, "datos", "d-sm"); d.text(665, y + 39, "GET / HTTP/1.1", "d-mono")
d.text(380, 306, "Un router mira hasta la capa de red; un switch, solo la de enlace. Las MAC cambian en cada salto; las IP, no.", "d-mut")
d.save()

# 5. mtu (05)
d = D("mtu", 760, 330, "PMTUD: pc1 envía 1500 bytes sin permitir fragmentar; el router no cabe por la DMZ (MTU 1400) y le devuelve un ICMP Frag needed; pc1 apunta la MTU del camino y ya no envía paquetes de más de 1400")
d.box(16, 120, 170, 84, "pc1", "lan · MTU 1500", "d-t", "10.10.1.10", mono=True, key="pc1")
d.box(304, 120, 152, 84, "router", "dmz · MTU 1400", "d-a", "lan 1500", mono=True, key="router")
d.box(574, 120, 170, 84, "srv", "eth0 · MTU 1400", "d-t", "10.10.2.10", mono=True, key="srv")
with d.static():
    d.arrow(188, 140, 300, 140, "① 1500 B · DF", ly=130)
    d.arrow(302, 186, 190, 186, "② Frag needed", purple=True, ly=176)
    d.text(246, 222, "ICMP · mtu = 1400", "d-mono")
    d.arrow(458, 162, 570, 162, "③ 1400 B · DF", ly=152)
    d.text(24, 256, "pc1 lo apunta en su caché de rutas:", "d-mut", "start")
    d.text(24, 274, "ip route get 10.10.2.10 → … mtu 1400", "d-mono", "start")
    d.rect(304, 32, 152, 52, "d-r"); d.text(380, 54, "✕ 1500 > 1400", "d-sm"); d.text(380, 72, "DF: no puede partirlo", "d-mut")
    d.text(380, 310, "Si un firewall tira el ICMP ② el paquete grande desaparece sin aviso: un agujero negro de MTU", "d-mut")
# Animado: los ping -M do de los pasos 5 y 6 del 05 y la caché de rutas de pc1 (ip route get). El paquete va arriba de los equipos.
PC, SRV, RT = "10.10.1.10", "10.10.2.10", "10.10.1.254"
FN = "Frag needed, mtu = 1400"
d.anim(nodes={"pc1": 144, "router": 380, "srv": 616}, lane=16, pw=256,
       fields=(("origen", "src"), ("destino", "dst"), ("tamaño", "len"), ("icmp", "icmp")),
       table=dict(x=180, y=224, w=400, title="caché de rutas de pc1 (ip route get)", rows=[
           f"{SRV} via {RT} dev eth0", "    cache expires 598sec mtu 1400"]),
       steps=[
    dict(at="pc1", src=PC, dst=SRV, len="1500 B · DF", icmp="echo request",
         cap="pc1 hace ping a srv con 1472 bytes de datos: 1500 con las cabeceras. -M do pone DF: prohibido partirlo."),
    dict(at="router", drop=1, src=PC, dst=SRV, len="1500 B · DF", icmp="echo request", chg="len",
         cap="Cabe en la LAN (MTU 1500), pero sale por la DMZ, de MTU 1400. Con DF no puede partirlo: lo descarta."),
    dict(at="pc1", back=1, src=RT, dst=PC, len="—", icmp=FN, chg="src dst len icmp",
         cap="Y avisa a pc1 con un ICMP Frag needed que dice cuánto cabe: «From 10.10.1.254 … (mtu = 1400)»."),
    dict(at="pc1", back=1, src=RT, dst=PC, len="—", icmp=FN, rows=2, hit=1,
         cap="pc1 apunta la MTU del camino en su caché de rutas, durante 10 minutos: ip route get la muestra."),
    dict(at="pc1", drop=1, src=PC, dst=SRV, len="1500 B · DF", icmp="echo request", chg="src dst len icmp", rows=2, hit=1,
         cap="Si repite el ping de 1500, pc1 ya ni lo envía: «Message too large». Ahora el error es local."),
    dict(at="router", src=PC, dst=SRV, len="1400 B · DF", icmp="echo request", chg="len", rows=2,
         cap="Con 1372 bytes de datos, el paquete mide 1400: cabe en la LAN y también en la DMZ."),
    dict(at="srv", src=PC, dst=SRV, len="1400 B · DF", icmp="echo request", rows=2,
         cap="Llega a srv, que contesta: «1380 bytes from 10.10.2.10» (los 1400 menos los 20 de la cabecera IP)."),
    dict(at="router", drop=1, src=PC, dst=SRV, len="1500 B · DF", icmp="echo request", chg="len",
         cap="Agujero negro: se borra la caché de pc1 y se repite el ping de 1500. El router lo descarta, como antes…"),
    dict(at="router", back=1, drop=1, src=RT, dst=PC, len="—", icmp=FN, chg="src dst len icmp",
         cap="…pero un firewall en el router tira su propio aviso (nft … drop). pc1 no recibe nada: 100 % de pérdida."),
    dict(at="srv", src=PC, dst=SRV, len="1400 B · DF", icmp="echo request", chg="src dst len icmp",
         cap="Los de 1400 sí pasan. El ping normal funciona y lo grande desaparece: por eso cuesta tanto de diagnosticar."),
])
d.save()

# 6. tcp (06)
d = D("tcp", 760, 360, "TCP: el saludo en tres pasos (SYN, SYN-ACK, ACK), los datos y el cierre con FIN; un puerto cerrado contesta RST y uno filtrado no contesta nada")
d.box(40, 16, 150, 44, "pc1", "cliente · :58634", "d-t", mono=True, key="pc1")
d.box(330, 16, 150, 44, "srv", "servidor · :80", "d-t", mono=True, key="srv")
with d.static():
    for x in (115, 405):
        d.el.append(f'<line x1="{x}" y1="62" x2="{x}" y2="340" class="d-arr" stroke-dasharray="4 4"/>')
    d.arrow(115, 86, 405, 106, "SYN", ly=88)
    d.arrow(405, 126, 115, 146, "SYN, ACK", ly=128, purple=True)
    d.arrow(115, 166, 405, 186, "ACK", ly=168)
    d.text(260, 212, "conexión establecida: datos (GET / … 200 OK)", "d-mut")
    d.arrow(115, 236, 405, 256, "FIN", ly=238)
    d.arrow(405, 276, 115, 296, "FIN, ACK", ly=278, purple=True)
    d.text(125, 326, "TIME-WAIT: le toca a quien cierra primero", "d-mut", "start")
    d.text(450, 96, "① saludo en 3 pasos", "d-mut", "start")
    d.text(450, 246, "② cierre", "d-mut", "start")
    d.rect(540, 120, 204, 74, "d-r"); d.text(642, 142, "Puerto cerrado", "d-sm")
    d.text(642, 162, "SYN → RST, ACK", "d-mono"); d.text(642, 180, "«Connection refused» al instante", "d-mut")
    d.rect(540, 210, 204, 74, "d-a"); d.text(642, 232, "Puerto filtrado", "d-sm")
    d.text(642, 252, "SYN → (nada)", "d-mono"); d.text(642, 270, "«timed out» tras esperar", "d-mut")
# Animado (los guiones de los subtítulos llevan \u2060 para no partir SYN-ACK ni TIME-WAIT): la captura del paso 3 del 06 (tcpdump en srv). El paquete se ve al llegar; los ACK de los datos no se dibujan.
C, S = "10.10.1.10:58634", "10.10.2.10:80"
d.anim(nodes={"pc1": 115, "srv": 405, "router": 260}, lane=80, h=290,
       fields=(("origen", "src"), ("destino", "dst"), ("flags", "flg"), ("seq", "seq"), ("ack", "ack")),
       table=dict(x=530, y=80, w=214, dy=20, title="tcpdump en srv", rows=[
           "pc1 → srv  [S]", "srv → pc1  [S.]", "pc1 → srv  [.]", "pc1 → srv  [P.] GET /",
           "srv → pc1  [P.] 200 OK", "srv → pc1  [F.]", "pc1 → srv  [F.]", "srv → pc1  [.]"]),
       steps=[
    dict(at="srv", src=C, dst=S, flg="SYN", seq="2395259377", ack="—", rows=1, hit=0,
         cap="pc1 pide conexión al 80 de srv con un SYN: lleva su número de secuencia (seq), elegido al azar."),
    dict(at="pc1", back=1, src=S, dst=C, flg="SYN, ACK", seq="903216566", ack="2395259378", chg="flg seq ack", rows=2, hit=1,
         cap="srv acepta con un SYN-\u2060ACK: elige su propio seq y confirma el de pc1 con ack = seq + 1."),
    dict(at="srv", src=C, dst=S, flg="ACK", seq="1", ack="1", chg="flg seq ack", rows=3, hit=2,
         cap="pc1 confirma con un ACK: conexión establecida. tcpdump cuenta desde aquí seq y ack desde 1."),
    dict(at="srv", src=C, dst=S, flg="PSH, ACK", seq="1:75", ack="1", chg="flg seq", rows=4, hit=3,
         cap="pc1 envía la petición: GET / ocupa los bytes 1 a 74 (seq 1:75). PSH: entrégalo ya a la aplicación."),
    dict(at="pc1", back=1, src=S, dst=C, flg="PSH, ACK", seq="1:209", ack="75", chg="seq ack", rows=5, hit=4,
         cap="srv contesta 200 OK. Con ack 75 le dice a pc1: «tengo hasta el byte 74, espero el 75»."),
    dict(at="pc1", back=1, src=S, dst=C, flg="FIN, ACK", seq="224", ack="75", chg="flg seq", rows=6, hit=5,
         cap="srv ya lo envió todo y cierra primero: FIN. (Los ACK sueltos de cada envío de datos no se dibujan.)"),
    dict(at="srv", src=C, dst=S, flg="FIN, ACK", seq="75", ack="225", chg="seq ack", rows=7, hit=6,
         cap="pc1 confirma el FIN de srv (ack 225) y cierra también su lado con otro FIN."),
    dict(at="pc1", back=1, src=S, dst=C, flg="ACK", seq="225", ack="76", chg="flg seq ack", rows=8, hit=7,
         cap="srv confirma el último FIN y queda en TIME-\u2060WAIT un minuto: le toca a quien cierra primero."),
    dict(at="srv", src="10.10.1.10:60472", dst="10.10.2.10:81", flg="SYN", seq="3613302455", ack="—", chg="src dst flg seq ack",
         cap="Otra conexión, ahora al puerto 81 de srv, donde nada escucha. El SYN llega igual que antes."),
    dict(at="pc1", back=1, src="10.10.2.10:81", dst="10.10.1.10:60472", flg="RST, ACK", seq="0", ack="3613302456", chg="flg seq ack",
         cap="Puerto cerrado: srv contesta al instante con RST. nc dice «Connection refused»."),
    dict(at="router", drop=1, src="10.10.1.10:…", dst="10.10.2.10:8080", flg="SYN", seq="…", ack="—", chg="dst flg",
         cap="Puerto filtrado: el router tira el SYN al 8080 sin contestar. nc espera y acaba en «timed out»."),
])
d.save()

# 7. nat (07)
d = D("nat", 760, 340, "NAT: al salir por la wan, el router cambia la IP de origen de pc1 por la suya (masquerade) y lo apunta en conntrack para deshacerlo en la respuesta; con DNAT, lo que llega a su puerto 80 lo manda a srv")
d.rect(16, 30, 210, 150, "d-zp"); d.text(64, 52, "PRIVADA", "d-ttl")
d.box(34, 70, 174, 84, "pc1", "10.10.1.10", "d-t", "lan", mono=True, key="pc1")
d.box(300, 70, 160, 84, "router", "wan · 198.51.100.2", "d-a", "nftables · conntrack", mono=True, key="router")
d.rect(534, 30, 210, 150, "d-zone"); d.text(586, 52, "INTERNET", "d-ttl")
d.box(552, 70, 174, 84, "web", "198.51.100.80", "d-box", "solo ve al router", mono=True, key="web")
d.arrow(210, 112, 296, 112)
d.arrow(462, 112, 548, 112)
with d.static():
    d.text(120, 206, "origen 10.10.1.10:58000", "d-mono"); d.text(120, 224, "destino 198.51.100.80:80", "d-mono")
    d.text(638, 206, "origen 198.51.100.2:58000", "d-mono"); d.text(638, 224, "destino 198.51.100.80:80", "d-mono")
    d.text(380, 190, "masquerade (SNAT)", "d-txt"); d.text(380, 208, "cambia el origen", "d-mut")
    d.rect(16, 252, 728, 70, "d-p")
    d.text(380, 276, "DNAT: «lo que llegue a la wan por el puerto 80, a 10.10.2.10:80»", "d-mono")
    d.text(380, 300, "así se publica srv en internet: el router hace de portero y la DMZ sigue siendo privada", "d-mut")
PC, WEB, RT = "10.10.1.10:58000", "198.51.100.80:80", "198.51.100.2:58000"
d.anim(nodes={"pc1": 121, "router": 380, "web": 639},
       table=dict(x=196, y=246, w=368, title="conntrack del router", rows=[f"{PC} → {WEB}", f"  sale como {RT}"]),
       steps=[
    dict(at="pc1", src=PC, dst=WEB, cap="pc1 abre una conexión con web. Su IP, 10.10.1.10, es privada: en internet no existe."),
    dict(at="router", src=PC, dst=WEB, cap="El paquete llega al router por la LAN; va a salir por la wan."),
    dict(at="router", src=RT, dst=WEB, chg="src", rows=2, hit=1, cap="Masquerade: el router cambia el origen por su IP pública y lo apunta en conntrack."),
    dict(at="web", src=RT, dst=WEB, rows=2, cap="web recibe la petición. Solo ve al router: 198.51.100.2."),
    dict(at="web", src=WEB, dst=RT, back=1, chg="src dst", rows=2, cap="web contesta a quien ve: al router."),
    dict(at="router", src=WEB, dst=RT, back=1, rows=2, cap="La respuesta llega al router por la wan."),
    dict(at="router", src=WEB, dst=PC, back=1, chg="dst", rows=2, hit=0, cap="conntrack reconoce la conexión y deshace el cambio: el destino vuelve a ser pc1."),
    dict(at="pc1", src=WEB, dst=PC, back=1, rows=2, cap="pc1 recibe la respuesta. Ni pc1 ni web se enteran de la traducción."),
])
d.save()

# 8. dhcp (08)
d = D("dhcp", 760, 330, "DHCP: pc3, sin IP, pregunta a todos (Discover); el router ofrece una IP (Offer); pc3 la pide (Request) y el router la confirma (ACK)")
d.box(16, 16, 200, 60, "pc3", "sin IP: 0.0.0.0", "d-t", mono=True, key="pc3")
d.box(544, 16, 200, 60, "router", "dnsmasq · UDP 67", "d-a", mono=True, key="router")
with d.static():
    for x in (116, 644):
        d.el.append(f'<line x1="{x}" y1="78" x2="{x}" y2="300" class="d-arr" stroke-dasharray="4 4"/>')
    d.arrow(116, 104, 644, 124, "Discover · ¿hay algún servidor? (broadcast)", ly=104)
    d.arrow(644, 154, 116, 174, "Offer · te ofrezco la 10.10.1.109", ly=154, purple=True)
    d.arrow(116, 204, 644, 224, "Request · acepto la .109 de este servidor (broadcast)", ly=204)
    d.arrow(644, 254, 116, 274, "ACK · tuya 1 h: router .254, DNS .254", ly=254, purple=True)
    d.text(380, 318, "D-O-R-A · el servidor apunta cada préstamo (MAC → IP) en dnsmasq.leases", "d-mut")
# Animado: la captura y el log del paso 3 del 08 (sin el Discover y el Offer repetidos).
MAC, BC, NADA, RT, IP = "36:9d:49:89:e4:1d", "255.255.255.255:67", "0.0.0.0:68", "10.10.1.254:67", "10.10.1.109:68"
d.anim(nodes={"pc3": 130, "router": 628}, lane=96, pw=236, h=356,
       fields=(("origen", "src"), ("destino", "dst"), ("mensaje", "msg"), ("datos", "dat")),
       table=dict(x=170, y=206, w=420, dy=20, title="log de dnsmasq en el router", rows=[
           f"DHCPDISCOVER(lan) {MAC}", f"DHCPOFFER(lan) 10.10.1.109 {MAC}", f"DHCPREQUEST(lan) 10.10.1.109 {MAC}",
           f"DHCPACK(lan) 10.10.1.109 {MAC}", f"dnsmasq.leases: {MAC} 10.10.1.109"]),
       steps=[
    dict(at="pc3", src=NADA, dst=BC, msg="Discover", dat=f"mac {MAC}",
         cap="pc3 aún no tiene IP: sale desde 0.0.0.0 y por broadcast, a todos: «¿hay algún servidor DHCP?»."),
    dict(at="router", src=NADA, dst=BC, msg="Discover", dat=f"mac {MAC}", rows=1, hit=0,
         cap="El router lo recibe. Antes de ofrecer la .109, dnsmasq le hace ping para ver que nadie la usa."),
    dict(at="pc3", back=1, src=RT, dst=IP, msg="Offer", dat="10.10.1.109 · 1 h", chg="src dst msg dat", rows=2, hit=1,
         cap="Offer: «te ofrezco la 10.10.1.109 durante una hora». Va ya a la IP ofrecida."),
    dict(at="router", src=NADA, dst=BC, msg="Request", dat="10.10.1.109 de .254", chg="src dst msg dat", rows=3, hit=2,
         cap="Request, otra vez por broadcast: si hubiera varios servidores, así se enteran todos de cuál ganó."),
    dict(at="pc3", back=1, src=RT, dst=IP, msg="ACK", dat="router y DNS .254", chg="src dst msg dat", rows=4, hit=3,
         cap="ACK: confirmado, es suya una hora, con la puerta de enlace y el DNS como opciones."),
    dict(at="pc3", back=1, src=RT, dst=IP, msg="ACK", dat="router y DNS .254", lit="router", rows=5, hit=4,
         cap="El router apunta el préstamo (MAC → IP) en dnsmasq.leases; pc3 se pone la IP, la ruta y el DNS."),
])
d.save()

# 9. dns (09)
d = D("dns", 760, 470, "DNS: pc1 pregunta al resolvedor del router; este pregunta a srv por los nombres de oficina.lab y a web por los de internet, y guarda las respuestas en su caché")
d.box(16, 150, 170, 84, "pc1", "resolv.conf:", "d-t", "nameserver 10.10.1.254", mono=True, key="pc1")
d.box(290, 140, 180, 104, "router", "resolvedor", "d-a", "caché hasta el TTL", mono=True, key="router")
d.box(590, 24, 154, 96, "srv", "autoritativo", "d-p", "oficina.lab", mono=True, key="srv")
d.box(590, 340, 154, 96, "web", "autoritativo", "d-box", "ejemplo.org", mono=True, key="web")
with d.static():
    d.arrow(188, 180, 286, 180)
    d.text(238, 128, "① www.oficina.lab?", "d-mono")
    d.arrow(286, 206, 188, 206, purple=True)
    d.text(238, 266, "④ 10.10.2.10", "d-mono")
    d.arrow(472, 162, 586, 84)
    d.text(522, 112, "② oficina.lab", "d-mono", "end")
    d.arrow(586, 108, 472, 186, purple=True)
    d.text(548, 162, "③ CNAME + A", "d-mono", "start")
    d.arrow(472, 222, 586, 380)
    d.text(520, 322, "el resto", "d-mono", "end")
    d.text(380, 458, "Un autoritativo solo contesta de lo suyo (lo demás: REFUSED); el resolvedor sabe a quién preguntar", "d-mut")
# Animado: los dig de los pasos 4 y 5 del 09 y el log del resolvedor (sin la hora). srv y web comparten x: van con (x, y).
PC, RT, SRV, WEB = "10.10.1.10", "10.10.1.254", "10.10.2.10", "198.51.100.80"
WWW, EJ = "CNAME srv · A 10.10.2.10", "A 198.51.100.80 · TTL 3600"
d.anim(nodes={"pc1": 136, "router": 380, "srv": (460, 36), "web": (460, 352)}, lane=256, pw=240, h=480,
       fields=(("origen", "src"), ("destino", "dst"), ("dns", "q")),
       table=dict(x=16, y=344, w=310, title="log del resolvedor (router)", rows=[
           f"query[A] ejemplo.org from {PC}", f"forwarded ejemplo.org to {WEB}", f"reply ejemplo.org is {WEB}",
           f"query[A] ejemplo.org from {PC}", f"cached ejemplo.org is {WEB}"]),
       steps=[
    dict(at="pc1", src=PC, dst=f"{RT}:53", q="A? www.oficina.lab",
         cap="pc1 pregunta al nameserver de su resolv.conf, el router: ¿qué IP tiene www.oficina.lab?"),
    dict(at="router", src=PC, dst=f"{RT}:53", q="A? www.oficina.lab",
         cap="El resolvedor no sabe la respuesta, pero sabe a quién preguntar: lo de oficina.lab, a srv."),
    dict(at="srv", src=RT, dst=f"{SRV}:53", q="A? www.oficina.lab", chg="src dst",
         cap="Reenvía la pregunta a srv (server=/oficina.lab/10.10.2.10), el autoritativo de la zona."),
    dict(at="router", back=1, src=f"{SRV}:53", dst=RT, q=WWW, chg="src dst q",
         cap="srv contesta de lo suyo: www es un alias (CNAME) de srv, y srv es la 10.10.2.10. TTL: 300 s."),
    dict(at="pc1", back=1, src=f"{RT}:53", dst=PC, q=WWW, chg="src dst",
         cap="El router se la pasa a pc1: la misma respuesta de srv, pero pc1 solo habló con el router."),
    dict(at="router", src=PC, dst=f"{RT}:53", q="A? ejemplo.org", chg="src dst q", rows=1, hit=0,
         cap="Ahora un nombre de internet, ejemplo.org. El log del resolvedor apunta la pregunta: query[A]."),
    dict(at="web", src=RT, dst=f"{WEB}:53", q="A? ejemplo.org", chg="src dst", rows=2, hit=1,
         cap="No es de oficina.lab: va al DNS de internet (server=198.51.100.80). En el log, forwarded."),
    dict(at="router", back=1, src=f"{WEB}:53", dst=RT, q=EJ, chg="src dst q", rows=3, hit=2,
         cap="web contesta 198.51.100.80, válida 3600 s (el TTL). El router la guarda en su caché: reply."),
    dict(at="pc1", back=1, src=f"{RT}:53", dst=PC, q=EJ, chg="src dst", rows=3,
         cap="pc1 recibe la respuesta en 1 ms (Query time), con el TTL de 3600."),
    dict(at="router", src=PC, dst=f"{RT}:53", q="A? ejemplo.org", chg="src dst q", rows=4, hit=3,
         cap="Tres segundos después, pc1 vuelve a preguntar lo mismo."),
    dict(at="pc1", back=1, src=f"{RT}:53", dst=PC, q="A 198.51.100.80 · TTL 3597", chg="src dst q", rows=5, hit=4, lit="router",
         cap="Esta vez el router contesta de su caché (cached), sin preguntar a web, y al TTL le quedan 3597 s."),
])
d.save()

# 10. tls (10)
d = D("tls", 760, 330, "HTTP y TLS: la petición de pc1 cruza el router; por el puerto 80 se lee todo, por el 443 solo se ve el nombre del sitio y el resto va cifrado")
d.box(16, 120, 150, 84, "pc1", "curl", "d-t", mono=True)
d.box(305, 120, 150, 84, "router", "tcpdump aquí", "d-a", "¿qué ve?", mono=True)
d.box(594, 120, 150, 84, "srv", ":80 httpd", "d-t", ":443 socat → :80", mono=True)
d.arrow(168, 162, 301, 162); d.arrow(457, 162, 590, 162)
d.rect(16, 24, 728, 76, "d-r")
d.text(30, 48, "HTTP · puerto 80", "d-txt", "start")
d.text(30, 72, "POST /login  Host: www.oficina.lab  usuario=ana&clave=Secreto123", "d-mono", "start")
d.text(30, 90, "todo legible para cualquiera en el camino", "d-mut", "start")
d.rect(16, 224, 728, 84, "d-t")
d.text(30, 248, "HTTPS · puerto 443", "d-txt", "start")
d.text(30, 272, "Client Hello (SNI=www.oficina.lab)  →  Application Data ▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒▒", "d-mono", "start")
d.text(30, 292, "en claro: IPs, puertos, tamaños y el nombre del sitio · cifrado: ruta, cabeceras y contenido", "d-mut", "start")
d.save()

# 11. ipv6 (11)
d = D("ipv6", 760, 340, "IPv6 en la oficina: el router anuncia el prefijo de cada red (RA) y cada equipo construye su dirección con el prefijo y su MAC")
d.rect(16, 40, 230, 236, "d-zp"); d.text(70, 64, "RL-LAN", "d-ttl"); d.text(131, 84, "2001:db8:10:1::/64", "d-mono")
d.box(34, 100, 194, 70, "pc1", "2001:db8:10:1:6c60:…", "d-t", "SLAAC (autoconf=1)", mono=True)
d.box(34, 190, 194, 70, "pc2", "solo fe80::…", "d-t", "autoconf=0: solo la ruta", mono=True)
d.box(304, 118, 152, 100, "router", "::1 en lan y dmz", "d-a", "dnsmasq: anuncios", mono=True)
d.rect(514, 40, 230, 236, "d-zp"); d.text(568, 64, "RL-DMZ", "d-ttl"); d.text(629, 84, "2001:db8:10:2::/64", "d-mono")
d.box(532, 133, 194, 70, "srv", "2001:db8:10:2::10", "d-t", "fija, puesta a mano", mono=True)
cable(d, 246, 190, 304, 190); cable(d, 456, 168, 514, 168)
d.arrow(302, 140, 230, 135, purple=True)
d.text(275, 112, "RA", "d-mono")
d.text(380, 304, "RA: «soy el router, esta red es 2001:db8:10:1::/64» · cada equipo pone su parte con la MAC (EUI-64)", "d-mut")
d.text(380, 324, "6e:60:ed:f3:4e:bf → 6c60:edff:fef3:4ebf  (ff:fe en medio y el bit 02 invertido)", "d-mono")
d.save()

# 12. red-a-mano (12)
d = D("red-a-mano", 760, 340, "La caja: cinco namespaces (a, b, c, d y el router r) enchufados por pares veth al switch br0, dividido en la VLAN 10 y la VLAN 20; el router llega a las dos por un puerto trunk")
d.rect(16, 16, 728, 316, "d-zone"); d.text(150, 40, "RL-CAJA · sin red de Podman", "d-ttl")
for x, n, ip, cls, v in ((48, "a", "10.0.10.1", "d-t", 10), (208, "b", "10.0.10.2", "d-t", 10),
                         (412, "c", "10.0.20.3", "d-a", 20), (572, "d", "10.0.20.4", "d-a", 20)):
    d.box(x, 56, 140, 64, n, ip, cls, f"VLAN {v} · acceso", mono=True)
    cable(d, x + 70, 122, x + 70, 170)
    d.text(x + 78, 150, f"p{n}", "d-mono", "start")
d.box(48, 172, 664, 56, "br0 · el switch", "vlan_filtering 1: una tabla de MAC por VLAN", "d-p")
cable(d, 380, 230, 380, 262)
d.text(390, 250, "pr · trunk 802.1Q: VLAN 10 y 20 etiquetadas", "d-mono", "start")
d.box(305, 264, 150, 60, "r", "eth0.10 · eth0.20", "d-a", ".254 en cada VLAN", mono=True)
d.text(150, 300, "equipo = namespace de red", "d-mut"); d.text(150, 318, "cable = par veth", "d-mut")
d.text(610, 300, "a → c: VLAN 10 → r → VLAN 20", "d-mut"); d.text(610, 318, "por el mismo cable, TTL 63", "d-mut")
d.save()

# 13. ospf (13)
d = D("ospf", 760, 340, "Dos sedes unidas por dos enlaces: enlace1 con coste 10 y enlace2 con coste 100; OSPF elige el más barato y, si cae, el otro")
d.rect(16, 40, 164, 236, "d-zp"); d.text(98, 64, "SEDE 1", "d-ttl")
d.box(28, 80, 140, 64, "LAN", "10.10.1.0/24", "d-t", "pc1 · pc2", mono=True)
d.box(28, 180, 140, 64, "DMZ", "10.10.2.0/24", "d-t", "srv", mono=True)
d.box(210, 118, 110, 100, "router", "id 1.1.1.1", "d-a", "FRR · ospfd", mono=True)
d.box(440, 118, 110, 100, "router2", "id 2.2.2.2", "d-a", "FRR · ospfd", mono=True)
d.rect(580, 40, 164, 236, "d-zp"); d.text(662, 64, "SEDE 2", "d-ttl")
d.box(592, 130, 140, 64, "sede2", "10.20.1.0/24", "d-t", "pc4 · .10", mono=True)
cable(d, 168, 112, 210, 145); cable(d, 168, 212, 210, 195); cable(d, 550, 168, 592, 162)
d.arrow(322, 140, 438, 140, purple=True, both=True)
d.text(380, 128, "enlace1", "d-mono"); d.text(380, 160, "coste 10", "d-mono")
cable(d, 320, 206, 440, 206)
d.text(380, 198, "enlace2", "d-mono"); d.text(380, 226, "coste 100", "d-mono"); d.text(380, 242, "respaldo", "d-mut")
d.text(380, 304, "OSPF suma los costes y usa el camino más barato; si enlace1 cae (8 s sin saludos), la ruta pasa a enlace2", "d-mut")
d.text(380, 324, "10.20.1.0/24 via 10.99.1.2 dev enlace1 proto ospf", "d-mono")
d.save()

# 14. wan (14)
d = D("wan", 760, 330, "El enlace entre sedes como una WAN: netem añade 20 ms de retardo en cada sentido, limita a 50 Mbit/s y pierde un 2 % de los paquetes")
d.box(24, 118, 130, 90, "pc1", "iperf3 -c", "d-t", "cliente", mono=True)
d.box(194, 118, 120, 90, "router", "netem en", "d-a", "su salida", mono=False)
d.box(446, 118, 120, 90, "router2", "netem en", "d-a", "su salida", mono=False)
d.box(606, 118, 130, 90, "pc4", "iperf3 -s", "d-t", "servidor", mono=True)
cable(d, 154, 163, 194, 163); cable(d, 566, 163, 606, 163)
d.rect(318, 104, 124, 122, "d-p")
d.text(380, 128, "enlace1", "d-mono"); d.text(380, 152, "20 ms", "d-txt")
d.text(380, 172, "50 Mbit/s", "d-txt"); d.text(380, 192, "2 % pérdida", "d-txt"); d.text(380, 210, "(a la ida)", "d-mut")
d.arrow(316, 236, 444, 236, "ida: 20 ms", purple=True, ly=254)
d.arrow(444, 76, 316, 76, "vuelta: 20 ms", purple=True, ly=66)
d.text(380, 290, "ping: 40 ms de ida y vuelta · iperf3 sin pérdida: ~46 Mbit/s · con un 2 % de pérdida: ~2,5 Mbit/s", "d-mut")
d.text(380, 312, "tc qdisc add dev enlace1 root netem delay 20ms rate 50mbit loss 2%", "d-mono")
d.save()

# 15. sede2 (15)
d = D("sede2", 760, 340, "La sede 2: router2 une la red 10.20.1.0/24 con la oficina por dos enlaces OSPF y sale a internet por su propia línea con NAT")
d.rect(16, 30, 180, 186, "d-zp"); d.text(106, 52, "SEDE 1", "d-ttl")
d.box(28, 66, 156, 60, "LAN", "10.10.1.0/24", "d-t", "pc1 · pc2 · pc3", mono=True)
d.box(28, 140, 156, 60, "DMZ", "10.10.2.0/24", "d-t", "srv · oficina.lab", mono=True)
d.box(214, 90, 110, 100, "router", "wan .2", "d-a", "OSPF · NAT", mono=True)
d.box(436, 90, 110, 100, "router2", "wan .3", "d-a", "DHCP · DNS", mono=True)
d.rect(564, 30, 180, 186, "d-zp"); d.text(654, 52, "SEDE 2", "d-ttl")
d.box(576, 66, 156, 60, "pc4", "10.20.1.10", "d-t", "fija", mono=True)
d.box(576, 140, 156, 60, "pc5", "10.20.1.100–150", "d-t", "por DHCP", mono=True)
cable(d, 184, 96, 214, 124); cable(d, 184, 170, 214, 156); cable(d, 546, 124, 576, 96); cable(d, 546, 156, 576, 170)
d.arrow(326, 120, 434, 120, purple=True, both=True)
d.text(380, 108, "enlace1", "d-mono"); d.text(380, 140, "coste 10", "d-mono")
cable(d, 324, 170, 436, 170)
d.text(380, 162, "enlace2", "d-mono"); d.text(380, 188, "coste 100", "d-mono")
d.box(300, 240, 160, 64, "web", "198.51.100.80", "d-box", "internet · ejemplo.org", mono=True)
cable(d, 269, 190, 300, 272); cable(d, 491, 190, 460, 272)
d.text(498, 236, "masquerade por wan", "d-mono", "start")
d.text(380, 330, "Entre sedes las IPs viajan tal cual (OSPF); hacia internet, cada sede sale por su línea con su NAT", "d-mut")
d.save()
