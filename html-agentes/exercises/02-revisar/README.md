# 02 · Revisar

> **Objetivo:** que el agente revise un PR y te entregue el diff con notas al margen, cada una con severidad y en la línea exacta. Después, la otra cara: la explicación del PR para quien lo va a revisar. Un script comprueba que cada nota apunta a una línea que el PR cambia.

Una revisión en texto dice «en `index.html`, cerca del marcador, hay un problema». Tú abres el archivo, buscas la línea y vuelves al texto. En una página, la nota está **junto a la línea**, con su severidad en color, y un mapa arriba te dice qué archivo mirar primero.

Hay dos documentos distintos alrededor de un PR, y los dos se piden aquí:

| | Lo escribe | Lo lee | Pregunta que responde |
|---|---|---|---|
| **Revisión** | quien revisa (o un agente nuevo) | el autor | ¿qué está mal y qué tan grave es? |
| **Explicación** | el autor (o su agente) | quien revisa | ¿qué cambia, por qué y dónde me fijo? |

## Antes de empezar

```console
$ bash exercises/02-revisar/check.sh --pre
```

Necesitas el repo del 01 en `lab/luciernagas`, con la rama `podio`.

## Pasos

### Paso 1 — El PR

La rama `podio` añade un podio con medallas al marcador. El ticket que la motivó es el #15 («El marcador no dice quién eres»):

```console
$ cd lab/luciernagas
$ git diff --stat main...podio
 public/index.html   |  8 +++++---
 src/motor.ts        |  7 ++++++-
 tests/motor.test.ts | 10 +++++++++-
 3 files changed, 20 insertions(+), 5 deletions(-)
```

Son 20 líneas: en la terminal se revisan rápido. Léelas tú primero (`git diff main...podio`) y apunta lo que encuentres. Al final vas a comparar tu lista con la del agente.

### Paso 2 — La revisión, como página

El prompt está en [`revision.txt`](revision.txt). Pide resumen, mapa de riesgo por archivo, el diff con notas y los siguientes pasos, y lo compara con los tickets. Las marcas sirven para comprobar que cada nota está **en su sitio**:

```text
Marcas para revisarlo con un script:
- cada nota va en un elemento con data-severidad="bloquea", "ojo" o "detalle";
- cada nota lleva data-archivo con la ruta (por ejemplo src/motor.ts) y data-linea con el número de línea en la versión de la rama podio.
```

```console
$ claude -p "$(cat ../../exercises/02-revisar/revision.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../revision.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../revision.json
0.84 USD · 28 turnos · 156 s
$ python3 ../../scripts/revisar.py revision salida/revision.html --repo . | tail -n 4
Revisión
  ✔ 5 notas marcadas con data-severidad
  ✔ cada severidad es bloquea, ojo o detalle
  ✔ cada nota apunta a una línea que el PR cambia (data-archivo y data-linea, ±3)
```

`revisar.py` saca del `git diff` las líneas que el PR añade o cambia y comprueba que cada nota cae en una de ellas, con 3 líneas de margen. Una nota en una línea que el PR no toca es un comentario sobre código viejo (o una línea inventada), y eso conviene saberlo antes de leerla.

![La revisión: el veredicto arriba, el antes y el después del marcador visto por quien va en cuarto lugar, y el mapa de riesgo con un chip por archivo](../../docs/assets/capturas/revision.png)

### Paso 3 — ¿Encontró lo que importa?

Ahora lee la página. En la prueba del taller, la nota que **bloquea** decía:

> **Del cuarto lugar en adelante, nadie ve sus puntos.** El marcador se construye solo con `podio`, que trae tres jugadores como máximo. Los puntos no aparecen en ningún otro sitio de la pantalla.

Es un fallo real: el ticket #15 pedía que el marcador dijera quién eres, y el cambio hace lo contrario para todos los que no están en el podio. Las pruebas pasan, porque prueban el cálculo del podio en el motor, no lo que se ve en pantalla. Además, la página lo dibuja (el marcador de hoy y el de la rama, lado a lado, vistos por quien va cuarto), algo que en texto habría que imaginar.

Las otras cuatro notas eran un `ojo` (hay medallas con 0 puntos) y tres `detalle`, entre ellas un comentario que quedó sobre la función equivocada en `src/motor.ts:73`.

Compara con tu lista del paso 1. ¿Viste el fallo del marcador? ¿El agente marcó algo que tú no consideras un problema?

### Paso 4 — La otra cara: explicar el PR

Imagina que tú escribiste la rama y la va a revisar alguien que no toca el cliente desde hace meses. El prompt de [`explicacion.txt`](explicacion.txt) pide el motivo, el recorrido archivo por archivo **en el orden en que conviene leerlo** y dónde fijarse:

```text
Marcas para revisarlo con un script:
- cada archivo del recorrido va en un elemento con data-orden="1", "2"… (el orden en que conviene leerlo) y data-archivo con su ruta;
- cada punto donde hay que fijarse lleva data-fijate.
```

```console
$ claude -p "$(cat ../../exercises/02-revisar/explicacion.txt ../../material/estilo.txt)" --permission-mode acceptEdits --allowedTools "Read Glob Grep Write Bash(git log:*) Bash(git diff:*) Bash(git show:*)" --output-format json > ../explicacion.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' ../explicacion.json
0.92 USD · 31 turnos · 167 s
$ python3 ../../scripts/revisar.py explicacion salida/explicacion.html --repo . | tail -n 4
Explicación del PR
  ✔ recorre los 3 archivos del diff (data-orden con data-archivo)
  ✔ el orden de lectura es 1, 2, 3… sin repetir
  ✔ dice dónde fijarse (data-fijate)
```

![La explicación: el motivo, el recorrido en orden de lectura (motor, prueba, cliente) y los puntos donde fijarse](../../docs/assets/capturas/explicacion.png)

Propuso leer primero `src/motor.ts`, después la prueba y al final el cliente: de lo que decide a lo que muestra. Y aunque se pidió como explicación, no como revisión, también señaló el problema del marcador, más uno que la revisión no vio: `config/flags.json` ya tiene una opción `podio`, pero ni el servidor ni el cliente la leen.

Ese es el valor de pedir las dos caras: cada una mira desde un lado distinto. Antes de abrir un PR, pedir la explicación también te sirve a ti: si el agente no sabe explicar por qué cambia algo, quizá no debía cambiar.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/02-revisar/check.sh
```

El check pasa `revisar.py` por las dos páginas y comprueba que alguna nota que bloquea o pide ojo cae en `public/index.html`, donde está el fallo del marcador.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ **Una nota fuera de sitio.** Cambia a mano el `data-linea` de una nota a una línea que el PR no toca y pasa `revisar.py`. ¿Qué dice?
2. ⭐⭐ **Arregla y vuelve a revisar.** Pide al agente el arreglo del marcador en la rama `podio` (que todos vean sus puntos y las medallas sigan arriba) y repite el paso 2. ¿Desapareció la nota que bloquea? ¿Apareció otra?
3. ⭐⭐⭐ **Severidad que obliga.** Añade a `check.sh` una comprobación: si la revisión tiene alguna nota `bloquea`, el resumen debe decir «no la fusionaría» o algo equivalente. ¿Cómo lo marcarías para no depender de la redacción?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `fuera del diff: public/index.html:5` (o la línea que hayas puesto). La revisión de la [ficha del catálogo](../../catalogo/index.html#p-pr) no lo comprueba; el script sí.
- **2.** Lo normal es que la nota que bloquea desaparezca y que aparezca un `detalle` nuevo sobre el arreglo. Si el agente vuelve a señalar lo mismo, revisa si de verdad lo arregló.
- **3.** Pide una marca: `data-veredicto="fusionar"` o `"no-fusionar"`. Después, el check compara el veredicto con las severidades.

</details>

Soluciones: las dos páginas de la prueba del taller, en [`solution/`](solution/README.md).

## Limpieza

No hace falta: el 03 sigue con este repo. Si quieres repetir el módulo desde cero, `rm -rf lab/luciernagas/salida`.

## Resumen

| Pieza | Para qué |
|---|---|
| Revisión como página | La nota junto a su línea, con severidad y mapa de riesgo |
| `data-severidad`, `data-archivo`, `data-linea` | Que un script compruebe que cada nota cae en el diff |
| `revisar.py revision` | Notas con severidad válida y en una línea que el PR cambia |
| Explicación del PR | La otra cara: motivo, orden de lectura y dónde fijarse |
| `data-orden`, `data-fijate` | Que recorra todos los archivos del diff y diga dónde mirar |
| Tu propia lista primero | Para juzgar al agente, no solo creerle |
