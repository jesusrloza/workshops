# Soluciones · 05

**El workflow de la guía** está en [`calcular-vencimientos.json`](calcular-vencimientos.json), y el código del nodo, en [`calcular-vencimiento.js`](calcular-vencimiento.js). Para importarlo:

```console
$ bash scripts/importa-solucion.sh 05
```

**1. Días naturales.** Dentro del `map`, después de calcular `vence`:

```js
dias_naturales: Math.round((new Date(vence) - new Date(s.fecha)) / 86400000),
```

Restar dos `Date` da milisegundos; `86400000` son los de un día. Para OP-2026-0002 da 7 (5 hábiles más un fin de semana) y para OP-2026-0012, 34.

**2. Por item.** [`retos/2-por-item.js`](retos/2-por-item.js), en [`retos/2-por-item.json`](retos/2-por-item.json), con **Mode** *Run Once for Each Item*. Cambia:

- en vez de `$input.all()`, el *item* actual es `$json`;
- se devuelve **un** objeto `{ json: … }`, no una lista;
- la tabla de plazos ya no se prepara una vez: el código busca el área de **cada** solicitud (`find`) y vuelve a construir el `Set` de días inhábiles 12 veces.

Con 12 solicitudes da igual; con 50 000, preparar una vez lo que es común a todos (modo *All Items*) es lo que hace que el nodo tarde segundos en vez de minutos. El modo *Each Item* es más cómodo cuando cada *item* se trata por separado y no hay nada que compartir.

**3. Sin Code.** Un **Edit Fields** con dos campos, sin **Include Other Input Fields**:

| Nombre | Valor |
|---|---|
| `folio` | `{{ $json.folio }}` |
| `ciudadano` | `{{ $json.ciudadano.nombre }}` |

Hace lo mismo y cualquiera lo entiende al abrir el nodo, sin leer JavaScript.

**4. Python.** En [`retos/4-python.json`](retos/4-python.json), con el código en [`retos/4-python.py`](retos/4-python.py). Hay tres cosas que no se ven venir.

*Primero, los corredores externos.* n8n se crea de nuevo en modo externo, con un *token* que comparte con un segundo contenedor, el de los corredores (`n8nio/runners`, 648 MB). Ese contenedor se conecta al *task broker* de n8n por la red del laboratorio:

```console
$ podman rm -f n8n-lab
$ podman run -d --name n8n-lab --network n8n-lab-red -p 127.0.0.1:5678:5678 -v n8n-lab-datos:/home/node/.n8n -e GENERIC_TIMEZONE=America/Mexico_City -e TZ=America/Mexico_City -e N8N_DIAGNOSTICS_ENABLED=false -e N8N_RUNNERS_MODE=external -e N8N_RUNNERS_AUTH_TOKEN=villa-runners-2026 -e N8N_RUNNERS_BROKER_LISTEN_ADDRESS=0.0.0.0 docker.io/n8nio/n8n:3.5.6
$ podman run -d --name n8n-lab-runners --network n8n-lab-red -e N8N_RUNNERS_TASK_BROKER_URI=http://n8n-lab:5679 -e N8N_RUNNERS_AUTH_TOKEN=villa-runners-2026 docker.io/n8nio/runners:3.5.6
$ podman logs n8n-lab | grep Registered
Registered runner "launcher-javascript" (f97fcf207301cb33)
Registered runner "launcher-python" (98a7dfeda3240945)
```

*Segundo, Python solo ve sus items.* En Python no existen `$('Pedir áreas')` ni `$input`: solo `_items` (en *All Items*) o `_item` (en *Each Item*). Por eso un **Edit Fields** antes del Code, con **Include Other Input Fields**, añade a cada solicitud lo que antes se leía de otros nodos:

| Nombre | Tipo | Valor |
|---|---|---|
| `plazo_dias` | Number | `{{ $('Pedir áreas').all().find(a => a.json.clave === $json.area).json.plazo_dias }}` |
| `inhabiles` | Array | `{{ $('Pedir días inhábiles').all().map(d => d.json.fecha) }}` |

*Tercero, nada de `import`.* El corredor bloquea toda la biblioteca estándar. Así sale el primer intento:

```text
Security violations detected
Line 3: Import of standard library module 'datetime' is disallowed. Allowed stdlib modules: none
```

La variable `N8N_RUNNERS_STDLIB_ALLOW=datetime` en el contenedor de los corredores **no basta**, porque el lanzador la pisa con su `/etc/n8n-task-runners.json` (`env-overrides`). Lo que sí funciona es montar una copia de ese archivo con `datetime` en la lista: [`retos/n8n-task-runners.json`](retos/n8n-task-runners.json).

```console
$ podman rm -f n8n-lab-runners
$ podman run -d --name n8n-lab-runners --network n8n-lab-red -v ./exercises/05-nodo-code/solution/retos/n8n-task-runners.json:/etc/n8n-task-runners.json:ro,Z -e N8N_RUNNERS_TASK_BROKER_URI=http://n8n-lab:5679 -e N8N_RUNNERS_AUTH_TOKEN=villa-runners-2026 docker.io/n8nio/runners:3.5.6
```

Con eso, las 12 fechas de vencimiento salen **idénticas** a las de la versión en JavaScript.

**Al terminar, vuelve a crear `n8n-lab` como en el 03** y borra `n8n-lab-runners`. En modo externo, `n8n execute` arranca su propio *broker* (en el 5690) y ningún corredor se conecta a él: cualquier nodo Code, también en JavaScript, acaba en `Task request timed out`, y los `check.sh` dependen de esa orden. En producción el modo externo es lo recomendable, porque el código del usuario no corre dentro del proceso de n8n. El 13 vuelve a ello.
