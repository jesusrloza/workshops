# 01 · El laboratorio: n8n en un contenedor

> **Objetivo:** levantar n8n con Podman de forma que sobreviva a un `podman rm`, crear la cuenta de propietario, importar tu primer workflow, ejecutarlo desde el editor y desde la terminal, y exportarlo como JSON.

**Tiempo:** 40 min · **Conceptos:** imagen fijada por etiqueta, volumen de datos, `/healthz` y `/healthz/readiness`, cuenta de propietario, `n8n import:workflow`, `execute`, `export:workflow`, clave de cifrado

En todo el taller trabajas para la **Dirección de Trámites de Villa Ejemplo**, un municipio ficticio. Hoy le instalas la herramienta; a partir del 02 empiezas a automatizarle cosas.

## Antes de empezar

```console
$ bash exercises/01-laboratorio/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — La imagen, con versión fija

```console
$ podman pull docker.io/n8nio/n8n:3.5.6
$ podman images docker.io/n8nio/n8n
REPOSITORY           TAG         IMAGE ID      CREATED       SIZE
docker.io/n8nio/n8n  3.5.6       2a3d82aa9f8d  34 hours ago  1.45 GB
```

Son 1,45 GB: si vas a dar el taller, que la descarguen antes. Después todo funciona sin internet.

Fíjate en que se pide `3.5.6` y no `latest`. n8n publica versiones cada semana y a veces cambian nodos o migran la base de datos. Con un cliente vas a querer decidir **tú** cuándo se actualiza (lo verás en el 14), así que desde el primer día se fija la versión.

### Paso 2 — Un volumen para los datos y el contenedor

```console
$ podman volume create n8n-lab-datos
n8n-lab-datos
$ podman run -d --name n8n-lab -p 127.0.0.1:5678:5678 -v n8n-lab-datos:/home/node/.n8n -e GENERIC_TIMEZONE=America/Mexico_City -e TZ=America/Mexico_City -e N8N_DIAGNOSTICS_ENABLED=false docker.io/n8nio/n8n:3.5.6
94b9c72eae003defb3f4a2ec3d7d8393642954b75cf99ebd52b58d1755184599
```

```anatomia
podman run -d --name n8n-lab -p 127.0.0.1:5678:5678 -v n8n-lab-datos:/home/node/.n8n -e GENERIC_TIMEZONE=America/Mexico_City -e TZ=America/Mexico_City -e N8N_DIAGNOSTICS_ENABLED=false docker.io/n8nio/n8n:3.5.6
-d → en segundo plano (*detached*): la terminal queda libre
--name n8n-lab → el nombre con el que lo manejas después (`podman logs n8n-lab`)
-p 127.0.0.1:5678:5678 → publica el puerto 5678 del contenedor en el 5678 de **tu** máquina, y solo en `127.0.0.1`: nadie más de la red llega al editor
-v n8n-lab-datos:/home/node/.n8n → monta el volumen `n8n-lab-datos` en la carpeta donde n8n guarda su base, sus credenciales y su clave de cifrado
-e GENERIC_TIMEZONE=America/Mexico_City → variable de entorno: la zona horaria que usan los disparadores de horario de n8n
-e N8N_DIAGNOSTICS_ENABLED=false → apaga la telemetría de n8n
docker.io/n8nio/n8n:3.5.6 → la imagen, fijada por *tag*
```

| Opción | Para qué |
|---|---|
| `-p 127.0.0.1:5678:5678` | El editor solo se ve desde tu máquina. La primera persona que entra crea la cuenta de propietario: no quieres que sea otra persona de la red |
| `-v n8n-lab-datos:/home/node/.n8n` | Ahí guarda n8n todo: la base de datos (workflows, ejecuciones, credenciales) y la clave de cifrado |
| `GENERIC_TIMEZONE`, `TZ` | La zona horaria de los nodos de horario (el 04) y de los registros. Sin ella, n8n usa la de Nueva York |
| `N8N_DIAGNOSTICS_ENABLED=false` | No envía telemetría a n8n. Con una dependencia de gobierno, es lo primero que te van a preguntar |

### Paso 3 — Vivo no es lo mismo que listo

n8n tarda unos segundos en arrancar: migra la base de datos y carga los nodos. Tiene dos comprobaciones de salud:

- `/healthz` responde en cuanto el proceso escucha (está **vivo**);
- `/healthz/readiness` responde cuando ya puede atender (está **listo**). Mientras tanto devuelve un 503.

Si haces algo nada más ver el primero, falla: espera al segundo.

```console
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ podman logs n8n-lab 2>&1 | grep -A1 'Editor is now'
Editor is now accessible via:
http://localhost:5678
```

```anatomia
until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
until → repite el bloque `do … done` mientras el comando que sigue **falle**; sale en cuanto tiene éxito
-fsS → tres opciones juntas: `-f` falla (código de salida distinto de 0) si la respuesta es un error HTTP como el 503, `-s` calla la barra de progreso y `-S` deja mostrar los errores a pesar de `-s`
localhost:5678/healthz/readiness → el *endpoint* que responde 200 cuando n8n ya puede atender
2>/dev/null → descarta los mensajes de error (el canal 2) para que no ensucien la espera
do sleep 2; done → cada intento fallido espera 2 segundos
echo → imprime un salto de línea, porque la respuesta del *endpoint* no lo trae
```

Esta distinción vuelve en el 13: un proxy inverso o un orquestador solo debe mandar tráfico a una instancia **lista**.

### Paso 4 — La cuenta de propietario

Mientras no haya propietario, n8n muestra un formulario de alta a cualquiera que abra el editor. Lo puedes rellenar en el navegador (`http://localhost:5678`) o con su API, que es lo que hace el propio formulario:

```console
$ curl -s localhost:5678/rest/settings | jq .data.userManagement.showSetupOnFirstLoad
true
$ curl -s -X POST localhost:5678/rest/owner/setup -H 'Content-Type: application/json' -d '{"email":"admin@villa-ejemplo.example","firstName":"Ada","lastName":"Admin","password":"Oficialia-2026"}' | jq '.data | {email, role}'
{
  "email": "admin@villa-ejemplo.example",
  "role": "global:owner"
}
$ curl -s localhost:5678/rest/settings | jq .data.userManagement.showSetupOnFirstLoad
false
```

```anatomia
curl -s -X POST localhost:5678/rest/owner/setup -H 'Content-Type: application/json' -d '{"email":"admin@villa-ejemplo.example","firstName":"Ada","lastName":"Admin","password":"Oficialia-2026"}' | jq '.data | {email, role}'
-X POST → cambia el método HTTP (por omisión, `curl` hace GET)
localhost:5678/rest/owner/setup → la ruta con la que el editor crea la cuenta de propietario
-H 'Content-Type: application/json' → una cabecera: avisa que el cuerpo es JSON
-d '{"email":"admin@villa-ejemplo.example","firstName":"Ada","lastName":"Admin","password":"Oficialia-2026"}' → el cuerpo de la petición (`-d` también hace que se envíe)
jq '.data | {email, role}' → de la respuesta, entra a `data` y deja solo `email` y `role`; así no se imprime nada de más
```

La contraseña necesita al menos 8 caracteres, una mayúscula y un número. `/rest/` es la API **interna** del editor: aquí te sirve para no depender del navegador, pero puede cambiar entre versiones. La API pública, con claves y documentada, es `/api/v1/` (el 14).

### Paso 5 — Importa tu primer workflow

Un workflow de n8n es un archivo JSON: una lista de **nodos** y las **conexiones** entre ellos. Mira el que trae el ejercicio:

```console
$ jq '{name, nodos: [.nodes[] | {name, type}], conexiones: .connections}' exercises/01-laboratorio/hola-oficialia.json
{
  "name": "Hola, oficialía",
  "nodos": [
    {
      "name": "Al pulsar Ejecutar",
      "type": "n8n-nodes-base.manualTrigger"
    },
    {
      "name": "Datos del aviso",
      "type": "n8n-nodes-base.set"
    }
  ],
  "conexiones": {
    "Al pulsar Ejecutar": {
      "main": [
        [
          {
            "node": "Datos del aviso",
            "type": "main",
            "index": 0
          }
        ]
      ]
    }
  }
}
```

```anatomia
jq '{name, nodos: [.nodes[] | {name, type}], conexiones: .connections}' exercises/01-laboratorio/hola-oficialia.json
{name, nodos: → construye un objeto nuevo; `name` copia ese campo tal cual y `nodos:` es una clave nueva
[.nodes[] | {name, type}] → recorre cada elemento de `nodes` y deja solo su `name` y su `type`; los corchetes los juntan en una lista
conexiones: .connections → otra clave nueva, con el contenido de `connections`
exercises/01-laboratorio/hola-oficialia.json → el archivo que `jq` lee
```

Las conexiones se leen así: la salida principal (`main`) de «Al pulsar Ejecutar» va a la entrada 0 de «Datos del aviso».

Tiene dos nodos: un disparador manual (*Manual Trigger*), que arranca el flujo cuando pulsas un botón, y un *Edit Fields* que crea tres campos. El tercero, `fecha`, es una **expresión**: empieza por `=` y lo que va entre `{{ }}` se calcula al ejecutarse. Lo verás a fondo en el 02.

Cópialo al contenedor e impórtalo con la CLI de n8n:

```console
$ podman cp exercises/01-laboratorio/hola-oficialia.json n8n-lab:/tmp/
$ podman exec n8n-lab n8n import:workflow --input=/tmp/hola-oficialia.json
[license SDK] Skipping renewal on init: renewOnInit is disabled in config
[license SDK] Skipping renewal on init: license cert is not initialized
Importing 1 workflows...
Successfully imported 1 workflow.
$ podman exec n8n-lab n8n list:workflow
HolaOficialia001|Hola, oficialía
```

```anatomia
podman exec n8n-lab n8n import:workflow --input=/tmp/hola-oficialia.json
podman exec → ejecuta un comando dentro de un contenedor que ya corre
n8n-lab → el contenedor
n8n import:workflow → la CLI de n8n, subcomando que carga un workflow a su base de datos
--input=/tmp/hola-oficialia.json → el JSON a importar, con la ruta **dentro** del contenedor (por eso antes el `podman cp`)
```

Los avisos de `[license SDK]` son normales en la edición Community: no hay licencia que renovar.

### Paso 6 — Míralo y ejecútalo en el editor

Abre `http://localhost:5678` y entra con la cuenta del paso 4. El editor está en inglés: el taller da los nombres tal como salen. En **Overview** está «Hola, oficialía». Ábrelo:

1. Pulsa **Execute workflow**. Los dos nodos se ponen en verde y cada uno muestra cuántos *items* sacó: uno.
2. Haz doble clic en **Datos del aviso**. A la izquierda está lo que **entra** al nodo (*input*); a la derecha, lo que **sale** (*output*). Cambia entre las vistas *Table*, *JSON* y *Schema*: son los mismos datos.
3. Mira el campo `fecha`: en el parámetro se ve la expresión; en la salida, el valor ya calculado.

Esa forma de trabajar (ejecutar, abrir el nodo, mirar entrada y salida) es la que vas a usar todo el taller para entender qué pasa.

### Paso 7 — Ejecútalo desde la terminal

La CLI también ejecuta workflows. El primer intento falla:

```console
$ podman exec n8n-lab n8n execute --id HolaOficialia001
n8n Task Broker's port 5679 is already in use. Do you have another instance of n8n running already?
```

Cada proceso de n8n arranca un *task broker*: el componente que reparte el código de los nodos Code a sus «corredores» (*task runners*). El n8n del contenedor ya ocupa el 5679, así que la CLI necesita otro puerto:

```console
$ podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id HolaOficialia001 | grep -E 'Execution was|"dependencia"|"mensaje"|"fecha"'
Execution was successful:
                      "dependencia": "Dirección de Trámites de Villa Ejemplo",
                      "mensaje": "La oficialía de partes está abierta",
                      "fecha": "2026-12-11"
```

```anatomia
podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id HolaOficialia001 | grep -E 'Execution was|"dependencia"|"mensaje"|"fecha"'
-e N8N_RUNNERS_BROKER_PORT=5690 → variable de entorno solo para este comando: el puerto del *task broker* de la CLI, distinto del 5679 que ya ocupa n8n
n8n execute --id HolaOficialia001 → ejecuta el workflow con ese id y espera el resultado
grep -E 'Execution was|"dependencia"|"mensaje"|"fecha"' → con `-E` (expresión regular extendida), `|` significa «o»: deja solo las líneas que contengan alguno de esos textos
```

Sin el `grep` verás todo el resultado de la ejecución en JSON y un aviso de que falta Python para el corredor de Python: lo dejamos para el 05. Así es como los `check.sh` del taller prueban tus workflows.

### Paso 8 — Exporta: los workflows son código

```console
$ podman exec n8n-lab n8n export:workflow --id=HolaOficialia001 --pretty > exercises/01-laboratorio/hola-exportado.json
$ jq '.[0] | {name, active, nodos: [.nodes[].name]}' exercises/01-laboratorio/hola-exportado.json
{
  "name": "Hola, oficialía",
  "active": false,
  "nodos": [
    "Al pulsar Ejecutar",
    "Datos del aviso"
  ]
}
```

```anatomia
podman exec n8n-lab n8n export:workflow --id=HolaOficialia001 --pretty > exercises/01-laboratorio/hola-exportado.json
n8n export:workflow → subcomando que escribe un workflow como JSON en la salida estándar
--id=HolaOficialia001 → cuál exportar
--pretty → con sangría, legible y fácil de comparar en git
> exercises/01-laboratorio/hola-exportado.json → la redirección corre en **tu** máquina: guarda esa salida en un archivo del repo
```

Un JSON se puede guardar en git, revisar en un *pull request*, copiar a la instancia del cliente y restaurar. Es lo que vas a entregar en un proyecto real. `active: false` quiere decir que el workflow no tiene un disparador automático encendido: con el manual no hace falta.

### Paso 9 — Los datos sobreviven al contenedor

```console
$ podman rm -f n8n-lab
n8n-lab
$ podman run -d --name n8n-lab -p 127.0.0.1:5678:5678 -v n8n-lab-datos:/home/node/.n8n -e GENERIC_TIMEZONE=America/Mexico_City -e TZ=America/Mexico_City -e N8N_DIAGNOSTICS_ENABLED=false docker.io/n8nio/n8n:3.5.6
5b92b2fcb2a0d7964ed3edfba71f0f4f5d172a14c19c49db390d50b4c634a82f
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ podman exec n8n-lab n8n list:workflow
HolaOficialia001|Hola, oficialía
```

El workflow y la cuenta siguen ahí: viven en el volumen. Dentro está también `config`, con la **clave de cifrado** de las credenciales (contraseñas, tokens) que guardes a partir del 06:

```console
$ podman exec n8n-lab ls /home/node/.n8n
config
crash.journal
database.sqlite
database.sqlite-shm
database.sqlite-wal
```

Si pierdes esa clave, las credenciales guardadas no se pueden descifrar. En producción se fija con `N8N_ENCRYPTION_KEY` y se guarda aparte (el 13). Por defecto, n8n usa SQLite; en el bloque 2 pasarás a Postgres.

## Verifica

```console
$ bash exercises/01-laboratorio/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ En el editor, añade al nodo **Datos del aviso** un campo `folio` con el valor `OP-2026-0001`. Guarda (Ctrl+S), vuelve a exportar a `hola-exportado.json` y localiza el campo nuevo con `jq`.
2. ⭐⭐ Levanta una segunda instancia, `n8n-lab-2`, en el puerto 5679 de tu máquina y con su propio volumen. Importa en ella tu `hola-exportado.json`: así se lleva un workflow de tu laboratorio a la instancia de un cliente.
3. ⭐⭐ Haz un respaldo del volumen `n8n-lab-datos` en un archivo `.tar`. ¿Por qué conviene parar n8n antes?
4. ⭐⭐⭐ Arranca n8n sobre el mismo volumen pero con `-e N8N_ENCRYPTION_KEY=otra-clave`. ¿Qué pasa? ¿Qué te dice eso sobre cómo guardar la clave cuando instales n8n a un cliente?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `jq '.[0].nodes[1].parameters.assignments.assignments[] | {name, value}'`.
- **2.** El mismo `podman run`, cambiando el nombre, el volumen y `-p 127.0.0.1:5679:5678`. Dentro del contenedor sigue siendo el 5678.
- **3.** `podman volume export --help`. Piensa en los archivos `-wal` y `-shm`.
- **4.** Con `podman run --rm` y sin `-d` verás el error en la terminal. Para n8n-lab antes: dos procesos no deben abrir la misma base de SQLite.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Los siguientes ejercicios **parten de esta instancia**: no borres el volumen. Si quieres pararla hasta la próxima sesión:

```console
$ podman stop n8n-lab
```

Para volver a arrancarla: `podman start n8n-lab`. Para borrarlo todo, `bash scripts/cleanup.sh`.

## Resumen de comandos

| Comando | Para qué |
|---|---|
| `curl localhost:5678/healthz/readiness` | ¿Está n8n listo para atender? |
| `podman exec n8n-lab n8n import:workflow --input=ARCHIVO` | Importar un workflow (o `--separate --input=CARPETA`) |
| `podman exec n8n-lab n8n list:workflow` | Ver los workflows: `id\|nombre` |
| `podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id ID` | Ejecutar un workflow desde la terminal |
| `podman exec n8n-lab n8n export:workflow --id=ID --pretty` | Exportarlo como JSON (o `--all`) |
