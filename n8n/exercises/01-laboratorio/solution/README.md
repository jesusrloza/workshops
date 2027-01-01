# Soluciones · 01

**1. Un campo nuevo.** En **Datos del aviso**, *Add Field* → nombre `folio`, tipo *String*, valor `OP-2026-0001`. Guarda con Ctrl+S y exporta de nuevo:

```console
$ podman exec n8n-lab n8n export:workflow --id=HolaOficialia001 --pretty > exercises/01-laboratorio/hola-exportado.json
$ jq '.[0].nodes[1].parameters.assignments.assignments[] | {name, value}' exercises/01-laboratorio/hola-exportado.json
```

Si guardas y el editor dice que el workflow cambió en otra parte, es que lo volviste a importar desde la terminal mientras lo tenías abierto: recarga la página.

**2. Una segunda instancia.**

```console
$ podman run -d --name n8n-lab-2 -p 127.0.0.1:5679:5678 -v n8n-lab-datos-2:/home/node/.n8n docker.io/n8nio/n8n:3.5.6
$ until curl -fsS localhost:5679/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ podman cp exercises/01-laboratorio/hola-exportado.json n8n-lab-2:/tmp/
$ podman exec n8n-lab-2 n8n import:workflow --input=/tmp/hola-exportado.json
Importing 1 workflows...
Successfully imported 1 workflow.
$ podman exec n8n-lab-2 n8n list:workflow
HolaOficialia001|Hola, oficialía
$ podman rm -f n8n-lab-2 && podman volume rm n8n-lab-datos-2
```

El 5679 de tu máquina no choca con el 5679 del *task broker*: ese está dentro de cada contenedor, en su propia red. El export conserva el `id`; si importas en una instancia donde ese id ya existe, lo sobrescribe.

**3. Respaldo del volumen.**

```console
$ podman stop n8n-lab
$ podman volume export n8n-lab-datos -o n8n-lab-datos.tar
$ tar tf n8n-lab-datos.tar | head -4
config
crash.journal.workflows
database.sqlite
database.sqlite-shm
$ podman start n8n-lab
```

Con n8n corriendo, SQLite tiene cambios a medio escribir en `database.sqlite-wal`: copiar los archivos en caliente puede dar una base inconsistente. Parado, el respaldo es coherente. El `.tar` lleva también `config`, con la clave de cifrado: trátalo como un secreto. En el 14 verás respaldos sin parar el servicio, con Postgres y la CLI.

**4. Otra clave de cifrado.**

```console
$ podman stop n8n-lab
$ podman run --rm --name n8n-lab-clave -v n8n-lab-datos:/home/node/.n8n -e N8N_ENCRYPTION_KEY=otra-clave docker.io/n8nio/n8n:3.5.6
Error: Failed to load command "start"
UserError: Mismatching encryption keys. The encryption key in the settings file /home/node/.n8n/config does not match the N8N_ENCRYPTION_KEY env var. Please make sure both keys match. …
$ podman start n8n-lab
```

n8n se niega a arrancar antes que arriesgarse a no poder leer las credenciales. Al instalarle n8n a un cliente: genera la clave tú (`openssl rand -hex 32`), pásala con `N8N_ENCRYPTION_KEY` desde un secreto (no a la vista en el `run`) y guarda una copia **fuera** del servidor, junto con los respaldos. Sin ella, un respaldo de la base no sirve para recuperar las credenciales.
