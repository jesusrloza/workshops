# 07 · La cola y el tablero

> **Objetivo:** que la línea se alimente sola. Tú firmas una cola de tareas con sus criterios; un script con reglas fijas decide cuál entra, la lanza, la pasa por el check y el revisor, y la deja esperando tu firma. Un tablero enseña dónde está cada una. Antes hay que arreglar el revisor del 05, que dentro de un worktree aprueba sin revisar.

En el 06 repartiste una **tanda**: tres tareas que no chocan, lanzadas a la vez. Para la siguiente tanda había que esperar a la más lenta y pedir otro plan. Una **cola** funciona al revés: pones todas las tareas listas, choquen o no, y cada una entra cuando hay sitio y sus archivos están libres.

![La cola: tú firmas las tareas, las reglas eligen cuál entra, la línea la hace, tú firmas el resultado y al llegar a main se liberan sus archivos](../../docs/assets/diagrams/cola.svg)

La decisión de qué entra no la toma un modelo. Son cinco reglas en un script, con sus pruebas: con la misma cola, la respuesta es siempre la misma y puedes preguntar por qué.

## Antes de empezar

```console
$ bash exercises/07-cola/check.sh --pre
```

Partes de `lab/bodega` como quedó en el 06: los tres hilos unidos en `main`.

## Pasos

### Paso 1 — El revisor que aprueba sin revisar

La cola va a usar `revisar.sh` dentro de un worktree, y en el 06 el freno se rompió justo ahí. `revisar.sh` guarda la respuesta del revisor en `.git/revisor.json`, y en un worktree `.git` es un archivo.

```predice
¿Qué hará `revisar.sh` dentro de un worktree?
( ) Da un error y se detiene → Sería lo mejor que podría pasar: te enterarías. El script sigue adelante aunque no haya podido guardar nada.
( ) Revisa la rama principal en lugar de la tuya → La rama la saca de git, que en un worktree responde bien. Lo que falla es dónde guarda la respuesta.
(x) Dice «sin bloqueos» sin haber revisado → No puede guardar la respuesta, así que no hay respuesta. Y en una respuesta vacía no hay ningún «bloquea».
```

```console
$ cd lab/bodega
$ git worktree add -q ../cola/prueba -b prueba && cd ../cola/prueba
$ bash scripts/revisar.sh; echo "salida: $?"
scripts/revisar.sh: line 9: .git/revisor.json: Not a directory
jq: error: Could not open file .git/revisor.json: Not a directory
jq: error: Could not open file .git/revisor.json: Not a directory
ronda 1: revisor ; bloquean: 0
revisión: sin bloqueos en la ronda 1 (docs/pr/prueba-revision-1.md)
salida: 0
```

**«Sin bloqueos», en 0.04 segundos.** El revisor ni siquiera arrancó: no se pudo escribir su archivo. El script contó cuántas líneas dicen «bloquea» en una respuesta vacía, le salieron 0 y dio la revisión por buena.

Es peor que lo del freno. El freno roto gastaba de más y se notaba; este **falla en verde**. Con una persona delante, los errores de `jq` se ven. En una cola que corre sola, nadie los lee.

El arreglo tiene dos partes: el archivo va en la carpeta git del worktree, y si no hay respuesta no hay revisión.

```console
$ cd ../../bodega
$ git worktree remove --force ../cola/prueba && git branch -D -q prueba
$ cp ../../exercises/07-cola/solution/scripts/* scripts/
$ git diff scripts/revisar.sh | grep '^[+]' | head -n 3
+++ b/scripts/revisar.sh
+dir=$(git rev-parse --git-dir)   # en un worktree, .git es un archivo
+    --disallowedTools Edit Write NotebookEdit --permission-mode auto --output-format json > "$dir/revisor.json"
```

La segunda parte es esta línea del script nuevo: `jq -e` falla si no hay respuesta o si la sesión terminó con error, y entonces `revisar.sh` sale con 1.

```bash
jq -re 'select(.is_error | not) | .result' "$dir/revisor.json" > "$out" || { …; echo "revisión: el revisor no respondió; no cuenta como revisada"; exit 1; }
```

### Paso 2 — Las reglas, antes que los agentes

Con ese `cp` llegaron también los tres archivos de la cola y el tablero. Lee `elegir()` en `scripts/cola.ts`: es una función sin efectos, unas 25 líneas, que recibe las tareas y su estado y dice cuáles entran y por qué esperan las demás.

| Regla | Por qué |
|---|---|
| Una tarea espera a las que necesita, hasta que están en `main` | En verde no basta: su rama sale de `main` |
| No entra si otra en proceso tiene uno de sus archivos | Chocarían al unirlas (06) |
| `src/multas.ts` va solo | Mueve dinero |
| Como mucho 3 en proceso, y **cuenta lo que espera tu firma** | Si no firmas, la línea se para, en lugar de llenarte de PRs |
| Se respeta el orden de la cola, pero una tarea que puede entrar adelanta a una que no | Una tarea atascada no para a las demás |

La cuarta es la importante. Si el cupo solo contara a los agentes, la línea seguiría produciendo mientras tú te atrasas. Así, el límite es tu capacidad de revisar.

Las reglas tienen pruebas porque nadie va a estar mirando cuando se apliquen:

```console
$ bun test scripts/cola.test.ts 2>&1 | grep -E 'pass|fail'
 6 pass
 0 fail
$ git add scripts && git commit -qm "La cola: reglas con pruebas, tablero, y el revisor que falla si no hay respuesta"
```

Como viven en el repositorio, `check.sh` también las corre desde ahora. Y como `scripts/` está en las reglas deny, ningún agente puede cambiar las reglas que deciden su turno.

### Paso 3 — El triaje: listo, o con una pregunta

Primero, lo que ya sabes y los tickets no dicen: falta el enlace al CSV que el 06 dejó «para después», y el #12 necesitaba una decisión tuya (qué zona horaria es la de la bodega). Está en [`tickets-nuevos.md`](tickets-nuevos.md):

```console
$ cat ../../exercises/07-cola/tickets-nuevos.md >> datos/tickets.md
$ tail -n 2 datos/tickets.md
- #13 Enlace en la portada para descargar el inventario en CSV (la ruta ya existe: /api/herramientas.csv) — mejora, cliente
- #12, decidido: el día es el de la bodega, zona America/Mexico_City, fija en src/servidor.ts; BODEGA_HOY sigue mandando en las pruebas
$ git commit -qam "Tickets: #13 nuevo y #12 decidido"
```

Ahora una sesión que solo lee **prepara** el triaje ([`triaje.txt`](triaje.txt)). No decide qué se construye: separa lo que un agente puede hacer solo, con criterios que se miden, de lo que necesita una respuesta tuya. Es el mismo comando del 06, con otro pedido y otro esquema:

```console
$ claude -p "$(cat ../../exercises/07-cola/triaje.txt)" --allowedTools "Read Glob Grep" --disallowedTools "Edit Write NotebookEdit Bash" --json-schema "$(cat ../../exercises/07-cola/cola.schema.json)" --output-format json > ../triaje.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../triaje.json
0.95 USD · 30 turnos · 62 s
$ jq -r '.structured_output.tareas[] | "#\(.ticket): \(.archivos | join(", "))"' ../triaje.json
#12: src/servidor.ts, tests/dia-bodega.test.ts, docs/maquetas/decisiones.md
#8: public/index.html, tests/modo-oscuro.test.ts
#13: public/index.html, tests/enlace-csv.test.ts
#4: src/bodega.ts, src/servidor.ts, public/cuenta.html, tests/cuenta.test.ts, tests/cuenta-pagina.test.ts
```

Mira la diferencia entre un ticket y un criterio. El ticket #12 decía «El día cambia en UTC y no en la hora de la bodega». El primer criterio:

> Sin BODEGA_HOY y con el reloj en 2026-12-09T02:00:00Z (las 20:00 del 8 en la bodega), devolver por POST /api/devoluciones un préstamo que vence el 2026-12-08 responde {"multa":0}; con el código de hoy responde {"multa":10}.

Los otros cinco tickets vuelven con la pregunta que los desbloquea. Por ejemplo, el #7, avisar dos días antes:

> ¿Por dónde se avisa dos días antes del vencimiento, y a quién? a) En la app, a quien atiende: una lista o marca de los préstamos que vencen en dos días; b) al socio por correo; c) al socio por WhatsApp o SMS. Con b) o c) hay que decidir también qué servicio se usa y cómo se consiguen los datos de contacto, porque hoy la base solo guarda el nombre del socio.

Un agente que recibe el #7 sin esa respuesta elige una opción por ti, y te enteras en el PR.

### Paso 4 — Firmar la cola

Lee los criterios (`jq .structured_output ../triaje.json`): son lo que vas a recibir. Aquí entran tres, #8, #12 y #13, en ese orden. El #4 toca `src/bodega.ts`, que es riesgo alto, y se queda para los retos.

```console
$ jq '.structured_output | {tareas: ([.tareas[] | select(.ticket | IN(8, 12, 13))] | sort_by(.ticket))}' ../triaje.json > docs/cola.json
$ git add docs/cola.json && git commit -qm "Cola: #8, #12 y #13"
```

El commit es la firma: `cola.ts` lee `docs/cola.json` **de `main`**, no el que tengas a medias en la carpeta.

```predice
La #8 y la #13 cambian `public/index.html`; la #12, `src/servidor.ts`. El cupo es 3. ¿Cuáles entran ya?
( ) Las tres: caben en el cupo → Caben, pero el cupo no es la única regla: la #8 y la #13 cambian el mismo archivo.
(x) La #8 y la #12 → La #13 espera a que la #8 suelte `public/index.html`. La #12 no comparte nada con ninguna.
( ) Solo la #8, que va primera → El orden decide entre las que chocan. La #12 no choca con nadie, así que no tiene por qué esperar.
```

```console
$ bun scripts/cola.ts --dry-run
#8 entra: public/index.html, tests/modo-oscuro.test.ts
#12 entra: src/servidor.ts, tests/dia-bodega.test.ts, docs/maquetas/decisiones.md
#13 espera: public/index.html lo tiene #8
```

En el 06, dos tareas sobre `public/index.html` no podían ir en el mismo plan. Aquí van en la misma cola, y la segunda espera su turno.

### Paso 5 — En marcha, con el tablero al lado

Arranca el tablero y abre <http://localhost:4000>. Se actualiza cada 2 segundos:

```console
$ bun scripts/tablero.ts > ../tablero.log 2>&1 &
$ tablero=$!
```

Y ahora la cola:

```console
$ bun scripts/cola.ts
#8 entra en la línea (cola-8-modo-oscuro)
#12 entra en la línea (cola-12-zona-horaria)
#12 espera tu firma · 0.82 USD · 1 ronda(s) · riesgo medio
#8 espera tu firma · 0.82 USD · 1 ronda(s) · riesgo medio
#13 espera: public/index.html lo tiene #8
```

Con cada tarea, la cola junta lo que montaste en los módulos anteriores:

1. crea su worktree y lanza la sesión con sus **criterios** y su carril, con el freno del 04 y un tope de 3 USD (`--max-budget-usd`);
2. comprueba con git, no con lo que diga el agente: check en verde, todo en commits y nada fuera del carril;
3. pasa el revisor del 05, y **repite el paso 2**, porque el autor pudo cambiar código en una ronda;
4. calcula el riesgo y la deja en «Espera tu firma». Si algo falla, queda en «Detenida» con el motivo.

Al terminar no queda nadie trabajando, y la #13 dice por qué no entró. Así se ve cuando ya firmaste la #12 y te falta la #8:

![El tablero: la 13 en la cola porque la 8 tiene public/index.html, la 8 esperando tu firma con su costo, sus líneas y el comando para firmarla, y la 12 en main](../../docs/assets/capturas/tablero.png)

Cada tarjeta es una **tarea**, no un agente. Un tablero de agentes te dice quién está ocupado; este te dice qué te toca. Por eso «Espera tu firma» es la única columna con las tarjetas de color. Y el tablero solo mira: lee la cola de `main`, la tabla de SQLite (en `.git/cola.db`, donde ningún commit se la lleva) y git. Para firmar, la terminal.

### Paso 6 — Tu firma mueve la línea

Lee la #12 antes de firmar: el cambio, la revisión y el PR.

```console
$ rama=$(jq -r '.tareas[] | select(.ticket == 12).rama' docs/cola.json)
$ git diff --stat main...$rama -- src tests
 src/servidor.ts          |  3 ++-
 tests/dia-bodega.test.ts | 58 ++++++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 60 insertions(+), 1 deletion(-)
$ git show $rama:docs/pr/$rama-revision-1.md | head -n 5
Sin bloqueos.

Lo que comprobé:
- `scripts/check.sh` pasa entero.
- La prueba nueva, con el `src/servidor.ts` de `main`, falla en 4 de sus 5 casos: cobra 10 en vez de 0, como dice el PR. Con el cambio pasó 5 veces seguidas.
```

Dos líneas de código, 58 de prueba y un revisor que comprobó lo que más importa: que la prueba falla sin el cambio. Eso es lo que lees, en lugar de probarlo tú.

```console
$ bun scripts/cola.ts firmar 12
#12 en main, con el check en verde
$ bun scripts/cola.ts firmar 8
#8 en main, con el check en verde
```

`firmar` no une directamente. Primero mete `main` en la rama y corre el check **ahí**; solo si está en verde pasa a `main`. En el 06 unías y luego mirabas si `main` seguía bien. Aquí, si las dos cosas juntas se rompen, `main` no se entera.

Al firmar la #8 se liberó `public/index.html`, así que la #13 ya puede entrar:

```console
$ bun scripts/cola.ts
#13 entra en la línea (cola-13-enlace-csv)
#13 espera tu firma · 0.78 USD · 1 ronda(s) · riesgo medio
$ bun scripts/cola.ts firmar 13
#13 en main, con el check en verde
$ bun scripts/cola.ts --dry-run
no queda nada por lanzar
$ kill $tablero
```

No hace falta esperar a que la cola termine para firmar. Mientras corre, mira cada 2 segundos qué has firmado: con la #8 firmada a tiempo desde otra terminal, la #13 entra sin volver a lanzar nada.

En total, 2.42 USD por tres tareas revisadas, más 0.95 del triaje. La #12 tardó 84 s y la #8, 110. Lo que decidió cuándo entraba la #13 no fue ningún agente: fue cuánto tardaste en firmar la #8.

### Paso 7 — Cuando una tarea se detiene

Este paso solo se lee: pasó al preparar este módulo. En una corrida anterior, el ticket #12 decía `America/Bogota`, porque quien lo escribió no miró la spec del 02. Los criterios salieron con Bogotá, el código cumplía los criterios y el check estaba en verde. El revisor no lo dejó pasar:

> **bloquea** `src/servidor.ts:7`: la zona contradice el contrato. La decisión 4 de `specs/03-multa-negativa.md:55` dice «la bodega está en Ciudad de México», y el código usa `America/Bogota`, una hora por delante. Si la spec es correcta, a quien devuelva entre las 23:00 y las 24:00 del día que vence se le siguen cobrando 10 de más, y eso puede bloquearlo si ya debía 40.

El autor tampoco eligió por su cuenta: «Antes de fusionar, una persona responde: ¿dónde está la bodega?». A la tercera ronda, la tarea quedó detenida, y las otras dos siguieron:

![El tablero con la 12 detenida tras 3 rondas y 2.18 USD, porque lo decide una persona, y la 8 y la 13 en main](../../docs/assets/capturas/tablero-detenida.png)

El error era de la persona, no del agente. Se arregla en el origen: corriges el ticket y los criterios de `docs/cola.json`, haces el commit y devuelves la tarea a la cola con `bun scripts/cola.ts repetir 12`. La rama del primer intento no se borra, solo cambia de nombre.

Dos cosas que no conviene olvidar:

- **La red no es perfecta.** Con ese mismo error, otra corrida dio «Sin bloqueos» a la primera. Un revisor es una probabilidad, no una garantía: lo que no puede fallar va en una prueba.
- **Las rondas 2 y 3 no podían arreglar nada.** Faltaba una respuesta, no código, y la tarea costó 2.18 USD en vez de unos 0.82.

## Verifica

```console
$ cd ../..
$ bash exercises/07-cola/check.sh
```

Comprueba, en clones de `main`:

- que `revisar.sh` falla si el revisor no responde, dentro de un worktree;
- que las reglas de la cola tienen pruebas, y que con 5 tareas inventadas entran las que deben;
- que la cola está firmada en `main` y cada tarea trae su PR y su revisión;
- que todas están hechas en la tabla, con su costo y sus rondas, y unidas en `main`, que sigue en verde;
- que el tablero enseña esas mismas tareas.

## Retos

1. ⭐ **Una tarea detenida.** Escribe una tarea en `docs/cola.json` cuyo criterio no se pueda cumplir dentro de su carril. ¿Qué dice el tablero? Corrige la cola y usa `bun scripts/cola.ts repetir <ticket>`. ¿Qué pasó con la rama del primer intento?
2. ⭐⭐ **Contesta una pregunta.** Elige una de las cinco que dejó el triaje, escribe la respuesta en `datos/tickets.md` y repite el triaje. ¿Pasa el ticket a «tareas»? ¿Qué criterios saca de tu respuesta?
3. ⭐⭐⭐ **El riesgo que las rutas no ven.** La #12 cambia lo que se cobra y salió «medio», porque el día se calcula en `src/servidor.ts`. ¿Cómo lo marcarías alto sin que todo lo que toque ese archivo lo sea? Escribe la regla y su prueba.

<details>
<summary>Pista</summary>

- **1.** El primer intento sigue en `cola-<n>-…-intento-<fecha>`: `repetir` cambia el nombre de la rama, no la borra.
- **2.** Los mejores tickets para probar son el #7 (a) y el #9 (a): caben en una frase.
- **3.** Una vía: que el triaje declare en cada tarea si cambia dinero, que lo firmes tú, y que `riesgo.sh` use el mayor de los dos niveles. Así el dato puede subir el riesgo, pero nunca bajarlo.

</details>

## Limpieza

Nada: el 08 mide esta cola, con los datos que quedaron en `.git/cola.db`.

## Repaso

Sin mirar arriba. La última es del 05.

```repaso
La #8 está en verde y espera tu firma. No hay ningún agente trabajando. ¿Entra la #13?
( ) Sí: la línea está libre → Está libre, pero la #8 no está en `main`. Una rama nueva saldría de un `public/index.html` sin su cambio, y chocarían.
(x) No, hasta que firmes la #8 → Lo que espera tu firma sigue ocupando su archivo y su sitio en el cupo.
( ) Sí, si el revisor no puso bloqueos → El revisor no libera archivos. Los libera llegar a `main`.
```

```repaso
Tres tareas esperan tu firma y te vas a comer. ¿Qué hace la cola con la cuarta, que no choca con nadie?
( ) La lanza, para aprovechar el tiempo → Así acabarías con una pila de PRs. El cupo cuenta también lo que espera tu firma.
( ) La lanza, pero sin revisor → Ninguna tarea se salta estaciones.
(x) La deja esperando → El cupo de 3 está lleno. La línea va al ritmo al que tú puedes revisar.
```

```repaso
¿Quién decide cuántas personas revisan un cambio?
(x) `riesgo.sh`, según las rutas que toca → Mismas rutas, mismo nivel. Por eso la #12 salió «medio» aunque cambia lo que se cobra: es el reto 3.
( ) El revisor, según lo que encuentra → El revisor busca problemas. Si también decidiera quién mira, un cambio bien contado se libraría de la revisión.
( ) Tú, al firmar → Tú firmas, pero el nivel ya viene puesto, para que no dependa de la prisa que tengas.
```

## Lo que te llevas

- De la tanda a la cola: las tareas que chocan también caben, porque esperan su turno.
- Quién entra lo deciden reglas fijas con pruebas, no un modelo. Siempre puedes preguntar por qué espera una tarea.
- El cupo cuenta lo que espera tu firma. Si te atrasas, la línea se para en vez de acumular PRs.
- El triaje separa lo que está listo de lo que necesita una respuesta. Un ticket ambiguo no se reparte: se pregunta.
- Un paso automático sin respuesta tiene que fallar. `revisar.sh` aprobaba en 0.04 s porque una respuesta vacía no contiene la palabra «bloquea».
- Una tarea detenida no para a las demás. Antes de culpar al agente, mira si lo que falla es lo que firmaste.
- El tablero enseña tareas, no agentes, y lo que más destaca es lo que te toca a ti.
