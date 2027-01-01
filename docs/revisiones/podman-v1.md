# Revisión del taller de Podman · v1

> Revisión de la primera edición del [taller de Podman](../../podman/README.md), tras impartirlo. El objetivo es encontrar **dónde asumimos conocimientos que no explicamos**, qué pasos dan fricción y qué mecanismos de ayuda conviene añadir para la v2.

## Qué funciona bien (y hay que conservar)

- Cada paso muestra **comando + salida esperada + porqué**. Es el corazón del taller.
- Los `check.sh` con **pistas** al fallar convierten el ejercicio en un juego con feedback inmediato.
- La app hilo conductor (`lab-app` + Redis) hace que los ejercicios 06–12 se sientan como un proyecto que crece.
- Los callouts 🐳 *"En Docker era…"* conectan con lo que el público ya sabe.
- El HTML generado funciona offline, guarda progreso y copia solo los comandos (sin prompt ni salida).

## Resumen de hallazgos

| Prioridad | Tipo | Cantidad | Ejemplo |
|---|---|---|---|
| 🔴 P1 | Errores y fricción real (se rompe algo) | 7 | Tras `cd exercises/04-…`, el comando de *Verifica* ya no encuentra el `check.sh` |
| 🟠 P2 | Conocimiento de shell/Linux asumido | ~20 puntos | `$?`, `sh -c '…'`, comillas simples vs dobles, `$(…)`, `\|`, `>>`, `\` al final de línea |
| 🟡 P3 | Retos que piden algo no enseñado | 9 de 48 | Reto 01.2 exige `sh -c "… && exec bash"` sin haber visto `sh -c`, `&&` ni `exec` |
| 🔵 P4 | Mejoras de formato y del taller en vivo | — | Pistas escalonadas, guía del facilitador, soporte macOS/Windows |

---

## 🔴 P1 · Errores y fricción real

### 1. El directorio de trabajo se "pierde" entre pasos

Tres ejercicios hacen `cd` dentro de su carpeta y nunca vuelven, pero el resto del taller asume que estás en la raíz (`podman/`):

| Ejercicio | Paso que hace `cd` | Lo que se rompe después |
|---|---|---|
| 04 | Paso 6: `cd exercises/04-puertos-web` | *Verifica*: `bash exercises/04-puertos-web/check.sh` → *No such file or directory* |
| 06 | Paso 2: `cd exercises/06-containerfile` | *Verifica* del 06, y **todo** 07–09 (`podman kube play exercises/09-kube-yaml/…` falla) |
| 10 | Paso 2: `cd exercises/10-compose` | *Verifica* del 10, y en 11 el `cp exercises/11-quadlet-systemd/…` falla |

**Propuesta:** fijar una convención explícita y visible: *"todos los comandos se ejecutan desde `podman/` salvo que el bloque diga lo contrario"*. Dos opciones:

- **A (recomendada):** no hacer `cd`; usar rutas desde la raíz (`-v ./exercises/04-puertos-web/site:…`, `podman build … exercises/06-containerfile/app`, `podman-compose -f exercises/10-compose/compose.yaml up -d`).
- **B:** si el `cd` aporta, cerrar siempre con `cd -` y mostrar el directorio actual en el prompt de los bloques (`podman/exercises/04-puertos-web $`).

Y como red de seguridad: que `check.sh` funcione desde cualquier carpeta (ya resuelve `lib.sh` con `dirname "$0"`; el problema es solo la ruta que tecleamos), y que *Verifica* muestre una ruta que funcione desde ambos sitios o un alias (`./check.sh` si estás dentro).

### 2. `doctor.sh` dice "ejercicio 09" para `podman-compose`

`scripts/doctor.sh`: `"podman-compose instalado (ejercicio 09)"` → es el **10**.

### 3. UIDs y rangos `subuid` dados por hecho

El 05 (pasos 6–8) y `00-conceptos` usan `1000` como tu UID y `100000` como inicio de tu rango, y calculan `100999`. En máquinas con otro UID (segundo usuario, macOS + `podman machine`, empresas con LDAP) los números no cuadran y el alumno cree que hizo algo mal.

**Propuesta:** un paso previo *"Averigua tus números"* (`id -u`, `grep "^$USER:" /etc/subuid`) y explicar la cuenta: *UID 1 del contenedor → primer subuid; por eso el UID 1000 → 100000 + 1000 − 1 = 100999*.

### 4. `sleep 5` como sincronización (05, paso 4)

En máquinas lentas o con la imagen recién descargada, Postgres aún no está listo y el `psql` falla. Es una condición de carrera que confunde.

**Propuesta:** convertirlo en contenido: `--health-cmd 'pg_isready -U postgres'` + `podman wait --condition healthy lab-pg`. Enseña healthchecks y elimina la carrera.

### 5. El `compose.yaml` mostrado no coincide con el real (10)

El bloque del paso 1 omite `APP_COLOR`, `labels` y `restart`, pero el paso 7 pide *"cambia `APP_COLOR: "#b45309"`"*: el alumno busca en lo que leyó y no lo encuentra. Mostrar el archivo completo (o marcar *"fragmento"*).

### 6. El reto 09.2 pide algo imposible

*"Añade un Secret con una contraseña para Redis y pásala a la app"*, pero `app.py` no lee ninguna variable de contraseña. La solución lo admite al final. Opciones: añadir `REDIS_PASSWORD` a `app.py` (3 líneas) o reformular el reto.

### 7. El reto 03.3 rompe el resto del taller sin avisar

Hacer `pull --arch arm64` de `alpine:3.22` **reemplaza** la imagen local: en una máquina amd64 los ejercicios siguientes fallan con *exec format error*. El aviso está solo en la solución; debe estar en el enunciado (o usar otro tag: `localhost/lab-alpine:arm64`).

### Menores

- `/usr/libexec/podman/quadlet` (11, paso 3) cambia según la distro (Arch: `/usr/lib/podman/quadlet`). Alternativa portable: `systemd-analyze --user --generators=true verify lab-web.service`.
- 11, paso 2: *"asegúrate de que nada use el 8080"* sin decir cómo → `podman ps --filter publish=8080` o `ss -ltn 'sport = :8080'`.
- Las salidas reales cambian (IDs, fechas, versiones, tamaños). Un aviso único en el README —*"tus IDs y fechas serán distintos; fíjate en la forma, no en los valores"*— evita preguntas.

---

## 🟠 P2 · Conocimiento asumido

### Shell (Bash/POSIX): el gran ausente

El taller usa constantemente construcciones de shell que **nunca explica**. Mapa de dónde aparece cada una por primera vez:

| Construcción | Primera vez | Cómo se usa | Qué falta explicar |
|---|---|---|---|
| `\|` (tubería) | 01 | `curl … \| head -1`, `\| grep title` | Que la salida de un comando es la entrada del siguiente |
| `$?` | 01, paso 10 | `echo $?` → `1` | Qué es un código de salida (se explica recién en **02, paso 9**) |
| Segunda terminal | 01, paso 5 | *"compruébalo en otra terminal con `ps -o user,pid,cmd -C sh`"* | Por qué otra terminal, y qué significan las opciones de `ps` |
| `sh -c '…'` | 02, paso 1 | Bucle del reloj | Que el contenedor ejecuta **un** programa; `sh -c` permite pasarle un script |
| `while …; do …; done` | 02, paso 1 | Bucle infinito | Sintaxis mínima |
| `$(…)` | 02, paso 1 | `"tic $(date +%T)"` | Sustitución de comandos |
| **Comillas simples vs dobles** | 02, paso 1 | `sh -c '… $(date) …'` | **Crítico y sutil:** con comillas simples `$(date)` se evalúa *dentro del contenedor* en cada vuelta; con dobles se evalúa *una sola vez en tu máquina* y el reloj se congela. Nadie lo explica y es un error muy probable al teclear |
| `\` al final de línea | 02, paso 1 | Comandos largos | Que es continuación de línea (y que un espacio después la rompe) |
| `time` | 02, paso 6 | `time podman stop` | Qué mide y cómo leer `real` |
| `trap` | 02, paso 6 | `trap 'exit 0' TERM` | Se menciona como solución, sin ejemplo |
| `>` y `>>` | 03, 05 | `sh -c 'echo … >> /data/log.txt'` | Redirección, y que **dentro** de las comillas ocurre en el contenedor, **fuera** en tu máquina |
| `&&`, `\|\|` | 03, 04 | `\|\| echo "nada escucha"` | Encadenar según éxito/fallo |
| `$USER`, `$VAR` | 05, 11 | `loginctl enable-linger $USER` | Variables de entorno del host vs `-e` del contenedor |
| `${VAR:-defecto}` | 10, paso 7 | `.env` de Compose | Expansión con valor por defecto |
| Editar un archivo | 04, 06, 09, 11 | *"Cambia el texto…"*, *"Edita lab-kube.yaml…"* | Qué editor usar en terminal (`nano`), o decir que vale el editor gráfico |
| `/tmp` | 03, 05, 09 | Archivos temporales | Que se borra al reiniciar (alguien vuelve al día siguiente y su `.tar` ya no está) |

### Plantillas Go en `--format`

Se usan desde el 02 y crecen en complejidad sin explicación: `{{.State.Status}}` → `table …\t…` (02) → `{{len .RootFS.Layers}}` (solución 03) → `{{range $k, $v := .NetworkSettings.Networks}}` (07) → `{{index .Config.Labels "lab"}}` (06/`check.sh`). Los retos 02.2, 03.1, 03.2 y 08.3 dependen de esto.

**Falta:** cómo **descubrir** los nombres de los campos (`podman inspect X | less`, o `--format '{{json .State}}'` para ver una rama), y una mini-tabla con `.Campo`, `json`, `range`, `index`, `len`, `table`.

### Linux y redes

| Concepto | Dónde | Qué falta |
|---|---|---|
| Permisos y dueños (`ls -ln`, UID/GID, `rwx`) | 05 | 3 líneas de repaso antes del "misterio de los permisos" |
| Señales (SIGTERM, SIGKILL) y PID 1 | 02 | Está bien explicado; añadir *por qué* PID 1 es especial con un ejemplo |
| CIDR (`10.89.0.0/24`), gateway, DNS, `/etc/resolv.conf` | 07 | Un recuadro: *"/24 = 256 direcciones; el gateway es la puerta de salida; el DNS traduce nombres"* |
| Interfaces `0.0.0.0` vs `127.0.0.1`, IPv4 vs IPv6 | 04, troubleshooting | Bien cubierto; enlazar el troubleshooting desde el paso |
| systemd: unidades, `--user`, targets, journal | 11 | Qué es una unidad, sistema vs usuario, qué es `default.target`. Es el ejercicio más denso en conceptos nuevos |

### Herramientas de terceros

- **Redis** (`redis-cli`, `get`/`set`) en 07: una línea de *qué es* Redis y por qué lo usamos para contar visitas.
- **Python / virtualenv / gunicorn** en 06: qué es un *virtualenv* y por qué se copia `/venv` entre etapas. Hoy se asume.
- **YAML** (indentación, listas, `---`) en 09–10: 5 líneas de sintaxis evitan la mayoría de errores del reto final.
- **nginx** (reto 04.3) y **netcat** (solución 04.4): se usan sin presentarlos.

### Metahabilidad que no enseñamos: buscar opciones uno mismo

Varios retos esperan descubrir opciones nuevas (`--since`, `prune`, `--tmpfs`, `--arch`, `--ip`, `--internal`…), pero nunca se enseña **cómo**: `podman run --help | grep -i tmp`, `man podman-run`, la doc en `docs.podman.io`. Un paso en el 01 (*"cómo encontrar una opción que no conoces"*) desbloquea todos los retos.

---

## 🟡 P3 · Retos que piden lo que no se enseñó

| Reto | Qué hace falta y no se vio | Propuesta |
|---|---|---|
| 01.2 bash en Alpine | `sh -c`, `&&`, `exec`, y la idea de "instalar y lanzar en un comando" | Pista escalonada + mover `sh -c` al 01 |
| 02.5 borrar detenidos | `container prune` | Pista: *"busca en `podman container --help`"* |
| 03.2 contar capas | `len` en plantillas | Mini-guía de `--format` |
| 03.3 otra arquitectura | `--arch` + **efecto secundario** (ver P1.7) | Aviso en el enunciado |
| 04.3 404 propio | Configuración de nginx | Dar el `server {}` base y pedir solo el montaje |
| 04.4 UDP | Un servidor UDP (`nc -lu`) | Dar el comando del servidor; el reto es el `-p …/udp` |
| 05.4 tmpfs | `--tmpfs` | Pista |
| 06.1 `ARG` | Alcance de `ARG` por etapa en multi-stage | Pista: *"el `ARG` debe declararse en la etapa donde lo usas"* |
| 09.2 Secret | La app no soporta contraseña (P1.6) | Arreglar la app o el enunciado |

---

## Propuesta: ayudas para lo que no explicamos

La idea del *hover* con tips es buena, pero con un matiz: **la fuente de verdad es Markdown**, y en GitHub/terminal no hay hover. Además, *hover* no funciona en móvil ni con teclado. Propongo tres capas que se complementan:

### Capa 1 · Módulo "00b · Shell mínima para este taller" (15 min)

Un módulo nuevo entre Conceptos y 01 con **exactamente** las construcciones de la tabla de P2, cada una con un mini-ejercicio de 30 s en tu propia terminal (sin Podman). Mismo formato que el resto (pasos + `check.sh`). Quien ya sabe bash lo salta; quien no, llega al 02 sabiendo por qué las comillas importan.

Esqueleto:

1. Tuberías y `grep` · 2. Códigos de salida, `$?`, `&&`, `||` · 3. Variables y `$(…)` · 4. **Comillas simples vs dobles** (con el ejemplo del reloj congelado) · 5. Redirección `>` / `>>` · 6. `sh -c` y `\` de continuación · 7. Encontrar opciones: `--help`, `man`, `grep`.

### Capa 2 · Callout "🐚 Shell" justo antes del primer uso

Un nuevo tipo de callout en Markdown (se ve bien en GitHub y en el HTML), colocado **antes** del bloque que lo usa:

```markdown
> 🐚 **Shell:** `sh -c '…'` le pasa un mini-script a la shell del contenedor.
> Las comillas **simples** hacen que `$(date)` se evalúe *dentro* del contenedor en cada vuelta;
> con dobles se evaluaría una sola vez en tu máquina. [Más en 00b](…)
```

Coste: una entrada en `CALLOUTS` de `build-docs.py` + 5 líneas de CSS. En el HTML puede renderizarse plegable (`<details>`) para no molestar a quien ya sabe.

### Capa 3 · Glosario con tooltips (solo HTML, opcional)

- Un `docs/md/glosario.md` (término → definición corta → enlace) que también se lee como página.
- `build-docs.py` marca la **primera** aparición de cada término por página (`subuid`, `CIDR`, `PID 1`, `OCI`, `virtualenv`, `$?`…) como término con definición.
- Tooltip **accesible**: se abre con hover **y** con foco/tap (botón + `popover`), no solo `:hover`. En Markdown queda como texto normal; el glosario cubre ese caso.

### Extra · "Anatomía del comando" para los comandos largos

Para 4–5 comandos clave (reloj del 02, nginx con bind mount del 04, Postgres del 05, app en red del 07), un desglose visual pieza a pieza:

```text
podman run -d --name lab-reloj  docker.io/library/alpine:3.22  sh -c '…'
           │  │                 │                              └ comando: script de shell
           │  │                 └ imagen
           │  └ nombre para referirte a él
           └ segundo plano
```

### Extra · Pistas escalonadas en los retos

El reto final ya usa `<details>` para pistas y `build-docs.py` lo soporta. Extenderlo a todos los retos: **Pista 1** (qué buscar) → **Pista 2** (qué opción/comando) → **Solución**. Y etiquetar dificultad (⭐ / ⭐⭐ / ⭐⭐⭐) para que nadie se frustre con un ⭐⭐⭐ creyendo que es básico.

---

## 🔵 P4 · Otras mejoras

- **"Antes de empezar" por ejercicio:** estado esperado (qué debe existir, qué puertos libres) y un `check.sh --pre` que detecte conflictos (*"el puerto 5000 lo usa `lab-app` del 06: `podman rm -f lab-app`"*). Hoy solo hay una nota general en el README.
- **macOS / Windows:** el taller asume Linux + `apt`. Si en la sesión hubo gente con Mac/Windows, añadir una página `podman machine` (y advertir de lo que cambia: UIDs, `localhost`, systemd/Quadlet no aplica igual).
- **Autoevaluación:** 3 preguntas al final de cada módulo con respuesta en `<details>` (*"¿por qué el contador volvió a 1 en el 09, paso 3?"*).
- **Duración real:** sumado da ~5–6 h. Proponer explícitamente 3 sesiones (00–05 · 06–09 · 10–12) y marcar qué es opcional si falta tiempo (03 pasos 7–9, 10).
- **Guía del facilitador:** tiempos reales observados, dónde se atascó la gente, preguntas que salieron. Es lo más valioso que se puede capturar **ahora**, con la sesión fresca.
- **Probar el taller automáticamente:** un script que ejecute los bloques `console` de cada ejercicio (ya están marcados con `$ `) y luego su `check.sh`, en una VM limpia. Detecta cuándo Podman 5.8/6 cambia una salida o rompe un paso.
- **`.gitignore`** para lo que generan los alumnos dentro del repo (`exercises/10-compose/.env`, `exercises/12-reto-final/{Containerfile,lab-final.yaml}`, `app/.venv/`).

---

## Plan sugerido para la v2

Notas de la fase 1:
- **Directorio de trabajo:** el 04 ya no hace `cd` (rutas desde `podman/`). El 06 y el 10 sí trabajan dentro de su carpeta, porque ahí tiene sentido (contexto de build, `compose.yaml`/`.env`): lo avisan al inicio, verifican con `bash check.sh` y la limpieza vuelve con `cd ../..`. La convención está en el README del taller.
- **Reto 09.2:** se resolvió añadiendo `REDIS_PASSWORD` (opcional) a `app.py`.
- **Reto 03.3:** usa `alpine:3.21` para no pisar la `3.22` del resto del taller.
- **00b · Shell mínima** (`podman/exercises/00b-shell/`): 10 pasos, `check.sh` (detecta el reloj congelado por comillas dobles) y 5 retos con pistas escalonadas, que sirven de modelo para la fase 3. El generador ahora admite `\|` en tablas y muestra `00b` en la navegación.
- **Callouts 🐚:** 18 en los ejercicios 01–11 (más un 💡 de YAML en el 09), cada uno antes del primer uso de la construcción y enlazado al paso del 00b. Formato en Markdown: `> 🐚 **Shell · X:** texto`; en el HTML se muestran **plegados** (`<details>`), con la construcción en el título. Probados contra Podman: el `trap` del 02 y el error de la plantilla con comillas dobles del 07.
- **11:** `systemd-analyze --user --generators=true verify` como alternativa portable a la ruta de `quadlet`. (`podman ps --filter publish=` **no existe**: se usa `grep` sobre `.Ports`.)

Notas de las fases 3–5:
- **Retos (01–11):** cada uno con dificultad ⭐/⭐⭐/⭐⭐⭐ y dos pistas plegables (*qué buscar* → *casi la respuesta*), con el formato del 00b. El 04.3 trae una config de nginx propia (`nginx-404.conf`) y el 04.4 da el servidor UDP (`nc -lu -p 53`); ambos probados. El 12 indica su dificultad.
- **`--format`:** la chuleta tiene una guía de plantillas de Go: cómo descubrir campos (`{{json .State}}`, `{{json .}}`), mayúsculas, tabla con `json`/`len`/`index`/`range`/`println`/`table`, comillas simples. El 02 la enlaza.
- **Glosario** (`podman/docs/md/glosario.md`, ~50 términos): `build-docs.py` convierte la primera aparición de cada término por página en un *toggletip* (botón + `popover`): se abre al tocarlo, con Enter o al pasar el ratón; Esc o clic fuera lo cierran. Probado en Chrome headless. Sustituye al "glosario rápido" de 00-conceptos.
- **Anatomía de comandos:** bloque ```` ```anatomia ```` (en GitHub se lee como texto) en 02 (reloj), 04 (nginx con bind mount), 05 (Postgres) y 07 (app en red).
- **`check.sh --pre`** en todos los ejercicios (sección *Antes de empezar*): puertos libres —y quién los ocupa: contenedor, pod o servicio de systemd—, nombres, redes y volúmenes de antes, imágenes previas (`lab-app:1.0`), arquitectura de `alpine:3.22`, `systemctl --user`, internet para PyPI.
- **Guía del facilitador** (`podman/docs/md/facilitador.md`): preparación, agenda en 3 sesiones, tabla por módulo con estimado / **real (por rellenar)** / fricción / qué hacer, FAQ, macOS/Windows y notas por edición. Los tiempos reales de la v1 **faltan**: solo los puede aportar quien la impartió.
- **Prueba automática** (`podman/scripts/test-workshop.py`): ejecuta los bloques `console` en una shell persistente, traduce las sesiones interactivas a `podman exec`, distingue fallos intencionados, repite `curl` si el servidor aún arranca, corre `check.sh` y la limpieza, y genera un informe. Ejecutada sobre 00b–10 en Podman 5.7.0: **todos los `check.sh` pasan**. Lo que encontró y se corrigió: `image prune` pide confirmación (03, no se mostraba), y el `curl` que va justo después de arrancar un servidor puede llegar antes de tiempo si se copia el bloque entero (aviso en el 04 y en troubleshooting). Avisos conocidos: `rootless netns … permission denied` al borrar (inofensivo) y el puerto 8090 del 08 puede estar ocupado por otro programa (lo detecta `--pre`). El 11 no se ha ejecutado con el script fuera de una VM (toca systemd de usuario y *linger*).

| Fase | Contenido | Esfuerzo | Estado |
|---|---|---|---|
| 1 · Arreglos | Todo P1 (directorio de trabajo, doctor, UIDs, `sleep`, compose, retos 03.3 y 09.2) + `.gitignore` | Bajo | ✅ Hecho |
| 2 · Shell | Módulo 00b + callouts 🐚 en los ~15 puntos de P2 | Medio | ✅ Hecho |
| 3 · Retos | Pistas escalonadas + dificultad + mini-guía de `--format` en la chuleta | Medio | ✅ Hecho |
| 4 · HTML | Glosario con tooltips accesibles + anatomía de comandos | Medio | ✅ Hecho |
| 5 · Operación | Guía del facilitador, `check.sh --pre`, prueba automática del taller | Alto | ✅ Hecho (faltan los tiempos reales de la v1) |

### Pendiente fuera del plan v2

- Tiempos reales y notas de la v1 en la guía del facilitador.
- Probar el 11 (y el 12 con su solución) con `test-workshop.py` en una VM limpia.
- De P2/P4, sin fase asignada: recuadros de conceptos de Linux y redes (permisos en 05, CIDR/gateway en 07, unidades de systemd en 11), autoevaluación al final de cada módulo y probar de verdad la ruta macOS/Windows.
- Del [ROADMAP](../ROADMAP.md): sacar el generador de docs (`build-docs.py`, glosario, `lib.sh`, `test-workshop.py`) a una carpeta compartida entre talleres.
