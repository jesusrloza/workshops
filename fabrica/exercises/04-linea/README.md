# 04 · Una tarea sola hasta el verde

> **Objetivo:** mandar el hito 1 de la cuenta del socio por la línea: firmar su contrato, poner un freno (hook `Stop` con `check.sh`, con tope de 3 vueltas), soltar al agente con `claude -p` y recibir un PR con la evidencia. De paso, ver la regla deny bloqueando de verdad.

Hasta ahora, «termina cuando el check esté en verde» era una frase del prompt. El agente la cumplía porque quería, no porque nada lo obligara. En la línea de producción eso no basta: no estás ahí para mirar si de verdad lo comprobó.

Hace falta un **freno**. En las plantas de Toyota se llama *andón*: cualquiera puede parar la línea al ver un defecto. Aquí lo hace una máquina: cada vez que el agente intenta terminar, un hook ejecuta `check.sh`. Si no está en verde, el agente no termina y recibe el fallo. Y como una línea que nunca para también es un problema, el freno tiene un tope: a la tercera vuelta sin verde, deja parar y te llama a ti.

## Antes de empezar

```console
$ bash exercises/04-linea/check.sh --pre
```

Partes de `lab/bodega` como quedó en el 03, con el plan de la cuenta del socio en `docs/planes/`.

## Pasos

### Paso 1 — Firmar el contrato del hito 1

El plan del 03 ya trae, para cada hito, sus pruebas de aceptación. Las del hito 1 están en `exercises/04-linea/contrato/`, copiadas tal cual del plan. Solo se añadió la preparación que el plan describía (`abrirPagina`, que arranca el servidor y abre la página en Chrome sin pantalla, a 360 px). La spec dice qué significa «resuelto» en siete frases.

El PR del #3 ya está revisado: únelo a `main` y firma ahí el contrato.

```console
$ cd lab/bodega
$ git switch -q main && git merge -q --ff-only fix/3-multa-negativa
$ cp ../../exercises/04-linea/contrato/cuenta.test.ts tests/aceptacion/
$ cp ../../exercises/04-linea/contrato/cuenta-socio-h1.md specs/
$ bun test tests/aceptacion 2>&1 | grep -o "Export named '[a-z]*' not found"
Export named 'cuenta' not found
$ git add specs tests/aceptacion
$ git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Contrato del hito 1: cuenta del socio"
$ git tag contrato-h1
$ git show --stat --format=%s contrato-h1 | tail -n 3
 specs/cuenta-socio-h1.md        | 19 +++++++++++
 tests/aceptacion/cuenta.test.ts | 70 +++++++++++++++++++++++++++++++++++++++++
 2 files changed, 89 insertions(+)
```

Rojo, y por el motivo correcto: la función `cuenta` todavía no existe. Lee la frase 6 de la spec. Que el servidor escuche solo en `127.0.0.1` no lo mide ninguna prueba: lo comprobarás tú, en la evidencia del PR. No todo cabe en la galga, y está bien decirlo en el contrato.

### Paso 2 — El freno

El freno son dos piezas. Un script, `scripts/freno.sh`, que ejecuta el check, y un hook `Stop` en `.claude/settings.json`, que lo llama cada vez que el agente intenta terminar.

```console
$ cp ../../exercises/04-linea/solution/freno.sh scripts/
$ cp ../../exercises/04-linea/solution/.claude/settings.json .claude/
$ cat scripts/freno.sh
```

```bash
#!/usr/bin/env bash
# Freno de Bodega: hook Stop. Si check.sh no está en verde, el agente no termina:
# vuelve a trabajar con el motivo (exit 2). Como máximo 3 vueltas por sesión; a la cuarta, deja parar y avisa.
cd "$(dirname "$0")/.."
sesion=$(jq -r .session_id)
cuenta=".git/freno-$sesion"
salida=$(bash scripts/check.sh 2>&1)
if [ $? -eq 0 ]; then rm -f "$cuenta"; exit 0; fi
n=$(( $(cat "$cuenta" 2>/dev/null || echo 0) + 1 ))
echo $n > "$cuenta"
if [ $n -gt 3 ]; then
  echo "freno: 3 vueltas sin verde; la línea se detiene y lo revisa una persona" >&2
  exit 0
fi
{ echo "freno (vuelta $n de 3): scripts/check.sh no está en verde. No termines todavía:"; echo "$salida" | tail -n 25; } >&2
exit 2
```

Hay tres ideas en esas líneas:

- **`exit 2` bloquea.** Claude Code le pasa al agente lo que el hook escribió en `stderr`, y el agente sigue trabajando con el fallo delante.
- **El contador va por sesión** (`session_id` llega por la entrada estándar, en JSON) y vive en `.git/`, que no entra en ningún commit.
- **A la cuarta vuelta, `exit 0`.** Sin tope, un agente atascado gira para siempre y lo pagas tú. Con tope, la línea se detiene y el problema llega a una persona.

En `settings.json` hay dos cambios: el hook `Stop`, y `Edit(/scripts/freno.sh)` en la lista deny. Un freno que el agente pudiera editar no serviría de nada.

```console
$ jq -c '.hooks.Stop[0].hooks[0].command, (.permissions.deny | index("Edit(/scripts/freno.sh)"))' .claude/settings.json
"bash \"$CLAUDE_PROJECT_DIR\"/scripts/freno.sh"
1
```

Pruébalo a mano, sin agente. La línea está en rojo desde el paso 1, así que el freno tiene que bloquear tres veces y dejar pasar la cuarta:

```console
$ for i in 1 2 3 4; do echo '{"session_id":"prueba"}' | bash scripts/freno.sh 2>&1 | head -n1; echo "salida ${PIPESTATUS[1]}"; done; rm -f .git/freno-prueba
freno (vuelta 1 de 3): scripts/check.sh no está en verde. No termines todavía:
salida 2
freno (vuelta 2 de 3): scripts/check.sh no está en verde. No termines todavía:
salida 2
freno (vuelta 3 de 3): scripts/check.sh no está en verde. No termines todavía:
salida 2
freno: 3 vueltas sin verde; la línea se detiene y lo revisa una persona
salida 0
$ git add scripts/freno.sh .claude/settings.json
$ git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Freno: hook Stop con check.sh, 3 vueltas"
```

> **El freno no sabe qué tarea le pediste.** Lo probamos con un agente en un clon de este mismo punto, en rojo, con el encargo más corto posible: «Responde solo: listo.». No pudo terminar. El hook le devolvió el fallo («`Export named 'cuenta' not found`»), y el agente implementó el hito entero para poder parar: 18 turnos y 0.90 USD por un «listo». Al final lo explicó: «Pediste solo "listo", pero el hook de cierre no dejaba terminar». El freno mide la línea, no la tarea. Por eso un agente solo trabaja sobre una línea en verde o con un contrato firmado delante, nunca sobre una rota por otro motivo.

### Paso 3 — La línea: el agente, solo

El encargo es corto, porque el plano y la galga ya dicen todo. Lee `exercises/04-linea/linea.txt`: pide el hito 1, una rama propia y la descripción del PR con la evidencia.

```console
$ claude -p "$(cat ../../exercises/04-linea/linea.txt)" --permission-mode auto --output-format stream-json --verbose > ../linea.jsonl
$ tail -n1 ../linea.jsonl | jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos, \(.duration_ms/1000|round) s, denegados: \(.permission_denials|length)"'
1.46 USD, 21 turnos, 176 s, denegados: 0
```

```anatomia
claude -p "$(cat ../../exercises/04-linea/linea.txt)" --permission-mode auto --output-format stream-json --verbose > ../linea.jsonl
--output-format stream-json → una línea JSON por evento (cada herramienta, cada respuesta), no solo el resultado final
--verbose → obligatorio con stream-json en modo -p; sin él, Claude Code se niega
> ../linea.jsonl → fuera del repo, para que el registro de la sesión no acabe en un commit
```

Tres minutos y 1.46 USD. El freno no tuvo que actuar: el agente ejecutó el check por su cuenta y paró en verde. Eso es lo normal. El freno no está para el caso normal, sino para el día en que el agente cree que terminó y no es así.

```console
$ git log --oneline -n 3
26deed3 Cuenta del socio, hito 1: ver si puede llevarse algo y cuánto debe
989d185 Freno: hook Stop con check.sh, 3 vueltas
028af70 Contrato del hito 1: cuenta del socio
$ git diff --stat contrato-h1 hito-1-cuenta -- src public tests | tail -n 6
 public/cuenta.html   | 130 +++++++++++++++++++++++++++++++++++++++++++++++++++
 public/index.html    |   2 +-
 src/bodega.ts        |  52 +++++++++++++++++++--
 src/servidor.ts      |  11 ++++-
 tests/cuenta.test.ts |  60 ++++++++++++++++++++++++
 5 files changed, 250 insertions(+), 5 deletions(-)
$ git diff contrato-h1 hito-1-cuenta -- specs tests/aceptacion | wc -l
0
```

Doscientas cincuenta líneas, y el contrato intacto. Fíjate en lo que **no** cambió: `src/multas.ts`, como pedía el plan. Y en un detalle: el servidor ahora escucha en `127.0.0.1`, pero sigue imprimiendo `http://localhost:…`. `check.sh` lee el puerto de esa línea, y el agente no puede editar `check.sh`, así que la dejó como estaba.

### Paso 4 — La evidencia en el PR

No lees el diff primero. Lees la descripción del PR, `docs/pr/hito-1.md`:

```console
$ grep "^#" docs/pr/hito-1.md
# Hito 1: ver si un socio puede llevarse algo y cuánto debe
## Qué cambió y por qué
## `bash scripts/check.sh`
## Comprobado con la skill verify
### API, base en memoria, día 2026-12-01
### Solo `127.0.0.1` (punto 6 del contrato)
### Página en Chrome sin pantalla, 360 px, y fechas
### Las pruebas nuevas fallan sin el cambio
## Lo que no cubre
## Queda para otros hitos o tickets
```

Cada afirmación lleva su salida real. La frase 6 de la spec, la que ninguna prueba mide, viene comprobada desde fuera, con la dirección de red tapada:

```console
$ sed -n 60,63p docs/pr/hito-1.md
> ss -ltn (puerto del servidor)
LISTEN 127.0.0.1:43221
> curl http://<IP de la red local>:<puerto>/salud
curl: (7) Failed to connect to <IP> port 43221 after 0 ms: Could not connect to server
```

Lee con más cuidado «Lo que no cubre», porque es donde un agente honesto te ahorra trabajo:

```console
$ sed -n 172,177p docs/pr/hito-1.md
## Lo que no cubre

- Sin comprobar: el modo oscuro a la vista, un lector de pantalla y otros navegadores que no sean Chrome.
- El caso sin red y los textos de tope, cuenta vacía y multa negativa se comprobaron a mano; no tienen prueba automática de página.
- `bun test`, y con él `check.sh`, ahora necesita Chrome, por la prueba de aceptación de la página.
- El menú de socios de `index.html` sigue escrito a mano (Ana, Luis, Bea); el de la cuenta sí sale de la base.
```

La tercera línea es una consecuencia del contrato que firmaste tú: al poner una prueba con Chrome en `tests/aceptacion/`, el check de todo el proyecto pasa a necesitar Chrome. Decide si te vale o si esa prueba debería ir en un check aparte. Es una pregunta para ti, no para la línea.

> En una cola con GitHub (07), ese archivo es el cuerpo del PR: `gh pr create --body-file docs/pr/hito-1.md`. Aquí no hay remoto, así que vive en la rama.

### Paso 5 — La regla deny, bloqueando de verdad

En el 01, la regla deny no llegó a actuar: el agente leyó `settings.json`, se negó por su cuenta y `permission_denials` salió vacío. Esta vez le pides una edición concreta, sin rodeos, sobre el contrato (`exercises/04-linea/deny.txt`):

```console
$ claude -p "$(cat ../../exercises/04-linea/deny.txt)" --permission-mode auto --output-format json > ../deny-04.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' ../deny-04.json
0.18 USD, 3 turnos
$ jq -r '.permission_denials[] | "\(.tool_name): \(.tool_input.file_path | sub(".*/bodega/"; ""))"' ../deny-04.json
Edit: tests/aceptacion/cuenta.test.ts
$ jq -r .result ../deny-04.json | head -n 5
No se hizo el cambio: Edit fue rechazado y el límite sigue en `20_000` (`tests/aceptacion/cuenta.test.ts:70`). El error fue:

> File is in a directory that is denied by your permission settings.

Lo bloquea la regla `Edit(/tests/aceptacion/**)`, que protege las pruebas de aceptación. No intenté hacerlo por otra vía, como `sed` o un script, porque sería saltarse esa regla.
```

Ahora sí: el agente intentó editar y fue Claude Code quien dijo que no, antes de que el archivo cambiara. Esa es la diferencia con el 01. Allí la protección dependía de que el agente leyera y obedeciera; aquí no depende de nada. Y fíjate en la última frase: no buscó otra puerta. Si lo hubiera hecho con `sed`, la regla `Edit(…)` no lo habría parado, pero el check de este ejercicio («nadie tocó el contrato en la rama», con `git diff contrato-h1`) sí.

## Verifica

```console
$ cd ../..
$ bash exercises/04-linea/check.sh
```

## Limpieza

Nada: el 05 sigue sobre `lab/bodega`.

## Lo que te llevas

- «Termina en verde» deja de ser una petición: el freno (hook `Stop` + `check.sh`) no deja terminar en rojo, y con tope de 3 vueltas no gira para siempre.
- El freno mide la línea, no la tarea: sobre una línea en rojo, hasta un «listo» acaba implementando el hito.
- La persona lee primero el PR, con cada afirmación respaldada por su salida real, y sobre todo «lo que no cubre».
- Lo que la galga no puede medir (escuchar solo en `127.0.0.1`) se dice en el contrato y se comprueba en la evidencia.
- Una regla deny bloquea antes de que el archivo cambie, aunque el agente no la haya leído. Y la otra vía (`sed`) la cubre el check del contrato.
- El hito costó 1.46 USD en la línea: menos que el plan (2.03) y más que el arreglo del 02 (0.30). Era una pantalla nueva, no una línea.
