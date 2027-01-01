"""Genera los diagramas SVG de docs/assets/diagrams. Uso: python3 scripts/gen-diagrams.py docs/assets/diagrams"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "_shared"))
from diagrams import *  # noqa: E402,F401,F403  (D, esc…)

# 1. pull-run
d = D("pull-run", 760, 250, "Flujo: el registry guarda imágenes, pull las descarga a tu almacenamiento local y run crea un contenedor")
d.text(100, 34, "REGISTRY (internet)", "d-ttl"); d.text(380, 34, "TU MÁQUINA", "d-ttl"); d.text(660, 34, "EN EJECUCIÓN", "d-ttl")
d.box(20, 60, 160, 130, "docker.io", "alpine:3.22", "d-a", "nginx, redis, …", mono=True)
d.rect(285, 50, 200, 160, "d-zone")
d.box(300, 80, 170, 100, "Imagen", "solo lectura", "d-p", "~/.local/share/containers")
d.box(580, 60, 160, 130, "Contenedor", "imagen + capa", "d-t", "escribible + proceso")
d.arrow(182, 125, 296, 125, "podman pull")
d.arrow(472, 125, 576, 125, "podman run")
d.text(380, 236, "Si la imagen no está local, podman run hace el pull automáticamente.", "d-mut")
d.save()

# 2. layers
d = D("layers", 760, 330, "Capas: una imagen de solo lectura compartida por dos contenedores, cada uno con su capa escribible")
d.text(190, 32, "IMAGEN (solo lectura, compartida)", "d-ttl")
layers = [("CMD [\"gunicorn\", …]", "metadatos · 0 B", "d-box"), ("COPY app.py .", "capa · 4 KB", "d-p"),
          ("RUN pip install …", "capa · 25 MB", "d-p"), ("FROM python:3.13-alpine", "capas base · 45 MB", "d-p")]
for i, (t, s_, c) in enumerate(layers):
    y = 50 + i*58
    d.rect(40, y, 300, 48, c); d.text(56, y+22, t, "d-mono", "start"); d.text(56, y+39, s_, "d-mut", "start")
d.text(560, 32, "CONTENEDORES", "d-ttl")
for i, n in enumerate(("lab-app-1", "lab-app-2")):
    x = 420 + i*170
    d.box(x, 60, 150, 70, n, "capa escribible", "d-t", "(se borra con rm)")
    d.arrow(x+75, 210, x+75, 136, path=f"M{x+75},215 L{x+75},136")
d.rect(400, 200, 340, 64, "d-zone")
d.text(570, 228, "misma imagen, en disco una sola vez", "d-sm")
d.text(570, 248, "copy-on-write: modificar = copiar a la capa de arriba", "d-mut")
d.arrow(345, 232, 396, 232)
d.text(380, 310, "Las capas se apilan con overlayfs: la de arriba tapa a la de abajo.", "d-mut")
d.save()

# 3. lifecycle
d = D("lifecycle", 760, 310, "Estados de un contenedor y los comandos que lo mueven entre ellos")
d.box(20, 110, 140, 56, "Created")
d.box(250, 110, 140, 56, "Running", cls="d-t")
d.box(250, 225, 140, 56, "Paused", cls="d-a")
d.box(560, 110, 140, 56, "Exited", cls="d-r")
d.box(560, 225, 140, 56, "(borrado)", "podman rm", "d-box", mono=True)
d.arrow(162, 138, 246, 138, "start")
d.arrow(392, 126, 556, 126, "stop · kill · termina", ly=116)
d.arrow(556, 152, 394, 152, "start · restart", ly=174)
d.arrow(300, 168, 300, 221, "pause", lx=268, ly=200)
d.arrow(340, 221, 340, 170, "unpause", lx=382, ly=200)
d.arrow(630, 168, 630, 221)
d.text(90, 44, "podman create", "d-mono")
d.arrow(90, 52, 90, 106)
d.text(320, 44, "podman run = create + start", "d-mono")
d.arrow(320, 52, 320, 106)
d.text(380, 300, "start -ai: arrancar y conectarse · rm -f: borrar aunque esté corriendo", "d-mut")
d.save()

# 4. ports
d = D("ports", 760, 290, "Publicación de puertos: el 8080 del host se reenvía al 80 del contenedor; sin -p no hay acceso")
d.rect(20, 40, 720, 210, "d-zone"); d.text(90, 64, "TU MÁQUINA", "d-ttl")
d.box(40, 90, 160, 70, "Navegador / curl", "localhost:8080", mono=True, key="curl")
d.box(270, 90, 140, 70, "pasta", "red sin root", "d-a", key="pasta")
d.rect(470, 80, 250, 90, "d-t n-web"); d.text(595, 112, "lab-web (nginx)", "d-txt"); d.text(595, 134, ":80 · su propia red", "d-mono"); d.text(595, 154, "-p 8080:80", "d-mono")
d.arrow(202, 125, 266, 125, ":8080")
d.arrow(412, 125, 466, 125, ":80")
d.rect(470, 190, 250, 46, "d-box n-oculto"); d.text(595, 218, "lab-web-oculto (sin -p): inaccesible", "d-sm")
with d.static():
    d.text(380, 276, "-p HOST:CONTENEDOR · puertos < 1024 requieren root · -p 127.0.0.1:8080:80 = solo local", "d-mut")
# Animado: el curl, podman port y el log de nginx del 04. El paquete va bajo la zona; la tabla, debajo.
LH, FE = "localhost (curl)", "fe80::6019:e3ff:fee8:b40f"
d.anim(nodes={"curl": 156, "pasta": 340, "web": 595}, lane=262, pw=268, h=440,
       fields=(("origen", "src"), ("destino", "dst"), ("http", "http")),
       table=dict(x=160, y=350, w=440, title="podman port y podman logs lab-web", rows=[
           "80/tcp -> 0.0.0.0:8080", f'{FE} … "GET / HTTP/1.1" 200 580']),
       steps=[
    dict(at="curl", src=LH, dst="localhost:8080", http="GET /",
         cap="curl pide la página a localhost:8080: al puerto 8080 de tu máquina, no al contenedor."),
    dict(at="pasta", src=LH, dst="localhost:8080", http="GET /", rows=1, hit=0,
         cap="En el 8080 escucha pasta, la red sin root de Podman: lo abrió -p 8080:80, y podman port lo muestra."),
    dict(at="web", src=FE, dst="lab-web:80", http="GET /", chg="src dst", rows=1,
         cap="pasta lo reenvía al 80 de lab-web. El origen ya no es localhost: es una IPv6 fe80:: que pone pasta."),
    dict(at="pasta", back=1, src="lab-web:80", dst=FE, http="200 OK", chg="src dst http", rows=2, hit=1,
         cap="nginx contesta 200 y apunta la visita en su log con el origen que vio: fe80::…, no localhost."),
    dict(at="curl", back=1, src="localhost:8080", dst=LH, http="200 OK", chg="src dst", rows=2,
         cap="pasta se la devuelve a curl desde el 8080. curl nunca habló con el contenedor, solo con pasta."),
    dict(at="curl", drop=1, src=LH, dst="localhost:80", http="GET /", chg="dst http", lit="oculto",
         cap="lab-web-oculto, sin -p: nada escucha por él en tu máquina. curl a localhost:80 falla: «nada escucha»."),
])
d.save()

# 5. volumes
d = D("volumes", 760, 300, "Bind mount: una carpeta tuya; named volume: una carpeta que gestiona Podman")
d.text(150, 32, "TU MÁQUINA (host)", "d-ttl"); d.text(605, 32, "CONTENEDOR", "d-ttl")
d.box(20, 50, 260, 80, "Bind mount", "./site  (tú eliges la ruta)", "d-a", mono=True)
d.box(20, 160, 260, 90, "Named volume  lab-datos", "~/.local/share/containers/", "d-p", "storage/volumes/lab-datos/_data")
d.rect(470, 45, 270, 215, "d-t")
d.rect(485, 70, 240, 50, "d-box"); d.text(605, 100, "/usr/share/nginx/html", "d-mono")
d.rect(485, 180, 240, 50, "d-box"); d.text(605, 210, "/data", "d-mono")
d.arrow(284, 92, 481, 95, "-v ./site:…/html:ro,Z", ly=80)
d.arrow(284, 205, 481, 205, "-v lab-datos:/data", ly=193)
d.text(380, 286, "Ambos sobreviven a podman rm. La capa escribible del contenedor, no.", "d-mut")
d.save()

# 6. userns
d = D("userns", 760, 300, "User namespace rootless: el UID 0 del contenedor es tu usuario; los demás UIDs son tus subuids")
d.text(170, 32, "DENTRO DEL CONTENEDOR", "d-ttl"); d.text(590, 32, "EN TU MÁQUINA", "d-ttl")
rows = [("UID 0  (root)", "UID 1000  (tú)", "d-t"), ("UID 1", "UID 100000", "d-p"), ("UID 1000", "UID 100999", "d-p"), ("UID 65536", "UID 165535", "d-p")]
for i, (a, b, c) in enumerate(rows):
    y = 52 + i*52
    d.rect(60, y, 220, 40, c); d.text(170, y+25, a, "d-mono")
    d.rect(480, y, 220, 40, c); d.text(590, y+25, b, "d-mono")
    d.arrow(284, y+20, 476, y+20)
d.text(380, 46+52*2-4, "⋮", "d-sm")
d.text(380, 270, "Rango definido en /etc/subuid →  tu_usuario:100000:65536", "d-mono")
d.text(380, 290, "Si algo escapa del contenedor, solo tiene los permisos de tu usuario (o de un UID sin dueño).", "d-mut")
d.save()

# 7. build
d = D("build", 760, 300, "Build: cada instrucción del Containerfile produce una capa; las que no cambian salen de la caché")
d.text(170, 32, "CONTAINERFILE", "d-ttl"); d.text(560, 32, "CAPAS RESULTANTES", "d-ttl")
lines = [("FROM python:3.13-alpine", "base", "d-box"), ("COPY requirements.txt .", "Using cache ✓", "d-t"),
         ("RUN pip install …", "Using cache ✓", "d-t"), ("COPY app.py .", "rehecha ✎", "d-a"), ("CMD [\"gunicorn\", …]", "metadatos", "d-a")]
for i, (l, st_, c) in enumerate(lines):
    y = 48 + i*46
    d.rect(30, y, 290, 36, "d-box"); d.text(44, y+23, l, "d-mono", "start")
    d.rect(440, y, 290, 36, c); d.text(585, y+23, st_, "d-sm")
    d.arrow(324, y+18, 436, y+18)
d.text(380, 286, "Cambiaste app.py → solo se rehacen las capas desde COPY app.py. Lo que cambia seguido, al final.", "d-mut")
d.save()

# 8. network
d = D("network", 760, 310, "Red propia lab-net con DNS: lab-app encuentra a lab-redis por nombre; lab-net2 está aislada")
d.rect(20, 30, 500, 220, "d-zp"); d.text(90, 54, "RED lab-net", "d-ttl"); d.text(420, 54, "10.89.0.0/24", "d-mono")
d.box(40, 80, 170, 80, "lab-redis", "10.89.0.2 :6379", "d-p", mono=True)
d.box(320, 80, 180, 80, "lab-app", "10.89.0.3", "d-t", "REDIS_HOST=lab-redis", mono=True)
d.box(300, 185, 200, 50, "aardvark-dns", "10.89.0.1", "d-a", mono=True)
d.arrow(316, 120, 214, 120, "lab-redis:6379", ly=108)
d.arrow(400, 162, 400, 181)
d.text(330, 176, "¿lab-redis?", "d-mut")
d.box(570, 92, 170, 56, "Host :5000", "-p 5000:5000", "d-box", mono=True)
d.arrow(566, 120, 504, 120)
d.rect(550, 175, 200, 75, "d-zone"); d.text(650, 194, "RED lab-net2", "d-ttl")
d.text(650, 218, "otro contenedor", "d-txt"); d.text(650, 238, "ping lab-redis ✗", "d-mono")
d.text(380, 290, "La red por defecto 'podman' NO tiene DNS. Redis no publica puertos: solo lo ve lab-net.", "d-mut")
d.save()

# 9. pod
d = D("pod", 760, 310, "Pod: infra, redis y app comparten la red; se hablan por 127.0.0.1 y el puerto se publica en el pod")
d.rect(110, 30, 580, 230, "d-zp"); d.text(200, 56, "POD lab-pod", "d-ttl")
d.text(530, 56, "hostname: lab-pod", "d-mono")
d.rect(130, 72, 540, 40, "d-a", 8); d.text(400, 98, "red compartida (net, uts, ipc) · 127.0.0.1 · :5000 :6379", "d-sm")
d.box(130, 130, 165, 100, "infra", "catatonit", "d-box", "sostiene los namespaces", mono=True)
d.box(317, 130, 165, 100, "lab-pod-redis", "redis-server", "d-p", ":6379", mono=True)
d.box(505, 130, 165, 100, "lab-pod-app", "gunicorn", "d-t", "REDIS_HOST=127.0.0.1", mono=True)
d.arrow(503, 205, 486, 205)
d.box(10, 120, 80, 56, "Host", ":5000", mono=True)
d.arrow(92, 148, 126, 100, path="M92,148 L126,100")
d.text(380, 290, "Los puertos (-p) se definen al crear el pod. Cada contenedor sigue teniendo sus propios procesos.", "d-mut")
d.save()

# 10. kube
d = D("kube", 760, 240, "Podman y Kubernetes: kube generate convierte un pod en YAML; kube play y kubectl lo ejecutan")
d.box(20, 70, 170, 90, "Pod en Podman", "lab-pod", "d-t", "(creado con comandos)", mono=True)
d.box(300, 70, 160, 90, "lab-pod.yaml", "kind: Pod", "d-a", "ConfigMap · PVC", mono=True)
d.box(570, 70, 170, 90, "Kubernetes", "kind · k3s · OpenShift", "d-p")
d.arrow(194, 100, 296, 100, "kube generate", ly=90)
d.arrow(296, 135, 194, 135, "kube play", ly=156)
d.arrow(464, 115, 566, 115, "kubectl apply", ly=105)
d.text(380, 210, "Mismo archivo en tu laptop (podman kube play) y en producción (kubectl apply -f).", "d-mut")
d.save()

# 11. compose
d = D("compose", 760, 270, "podman-compose lee compose.yaml y crea red, volumen, pod y contenedores")
d.box(30, 90, 170, 90, "compose.yaml", "services: app, redis", "d-a", "volumes: redis-data", mono=True)
d.box(260, 100, 150, 70, "podman-compose", "up -d", "d-p", mono=True)
d.arrow(202, 135, 256, 135)
items = [("Red", "lab-compose_default"), ("Volumen", "lab-compose_redis-data"), ("Pod", "pod_lab-compose"), ("Contenedores", "…_redis_1 · …_app_1")]
for i, (a, b) in enumerate(items):
    y = 30 + i*56
    d.rect(480, y, 250, 46, "d-t"); d.text(495, y+20, a, "d-txt", "start"); d.text(495, y+37, b, "d-mono", "start")
    d.arrow(412, 135, 476, y+23)
d.text(380, 260, "down borra contenedores, pod y red · down -v también el volumen", "d-mut")
d.save()

# 12. quadlet
d = D("quadlet", 760, 270, "Quadlet: un archivo .container se convierte en un servicio de systemd que ejecuta podman run y lo reinicia si falla")
d.box(20, 80, 170, 80, "lab-web.container", "~/.config/containers/", "d-a", "systemd/", mono=True)
d.box(240, 80, 140, 80, "Quadlet", "generador", "d-p")
d.box(430, 80, 140, 80, "lab-web.service", "systemd --user", "d-t", mono=True)
d.box(610, 80, 130, 80, "Contenedor", "lab-web", mono=True)
d.arrow(192, 120, 236, 120, "daemon-reload", ly=70)
d.arrow(382, 120, 426, 120)
d.arrow(572, 120, 606, 120, "podman run", ly=70)
d.arrow(675, 164, 500, 164, path="M675,164 C675,215 500,215 500,166")
d.text(588, 222, "Restart=always: si muere, lo relanza", "d-mut")
d.text(380, 255, "Arranque al iniciar sesión: [Install] WantedBy=default.target · sin sesión: loginctl enable-linger", "d-mut")
d.save()

# 13. daemonless
d = D("daemonless", 760, 300, "Docker usa un daemon root intermediario; Podman lanza cada contenedor directamente como tu usuario")
d.text(190, 32, "DOCKER", "d-ttl"); d.text(570, 32, "PODMAN", "d-ttl")
d.box(100, 46, 180, 44, "docker (CLI)", cls="d-box")
d.box(100, 116, 180, 50, "dockerd", "daemon · root", "d-r")
d.box(100, 192, 180, 44, "containerd + runc", cls="d-box")
d.arrow(190, 92, 190, 112, path="M190,92 L190,112"); d.arrow(190, 168, 190, 188, path="M190,168 L190,188")
d.text(190, 262, "contenedores hijos del daemon (root)", "d-mut")
d.box(480, 46, 180, 44, "podman (CLI)", cls="d-box")
d.box(480, 116, 180, 50, "conmon + crun", "proceso por contenedor", "d-t")
d.box(480, 192, 180, 44, "contenedor", "como TU usuario", "d-p")
d.arrow(570, 92, 570, 112, path="M570,92 L570,112"); d.arrow(570, 168, 570, 188, path="M570,168 L570,188")
d.text(570, 262, "sin daemon · rootless · fork/exec directo", "d-mut")
d.text(380, 288, "Si dockerd cae, caen todos. En Podman cada contenedor es independiente.", "d-mut")
d.save()
print("ok")
