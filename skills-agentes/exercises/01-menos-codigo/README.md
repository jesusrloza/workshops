# 01 · Menos código

> **Objetivo:** pedir el mismo cambio dos veces, sin y con **ponytail**, y comparar los dos diffs. Al terminar sabrás qué te da, qué te quita y cómo probar así cualquier otro skill.

Le pides a tu agente una fecha en un formulario y vuelve con funciones auxiliares, casos que nadie mencionó y seis pruebas nuevas. Todo funciona, y todo lo tienes que leer, revisar y mantener tú.

[Ponytail](https://github.com/DietrichGebert/ponytail) le presta al agente el criterio de un senior perezoso: **el mejor código es el que no se escribe**. Antes de escribir, baja esta escalera y se para en el primer peldaño que resuelve el problema. Recórrela con el encargo de este ejercicio:

![La escalera de ponytail: seis preguntas antes de escribir código, y se para en la primera que resuelve el problema](../../docs/assets/diagrams/escalera.svg)

Perezoso no es descuidado: el skill prohíbe recortar validaciones, seguridad, accesibilidad y manejo de errores, y la lógica nueva deja su prueba.

## Antes de empezar

```console
$ bash exercises/01-menos-codigo/check.sh --pre
```

## Pasos

### Paso 1 — El proyecto

Una panadería con un formulario de encargos: HTML, un poco de JavaScript y tres pruebas, sin dependencias.

```console
$ mkdir -p lab && cp -r material/panaderia lab/panaderia && cd lab/panaderia
$ git init -q -b main . && git add -A && git commit -qm "Panadería: punto de partida"
$ node --test | grep -E "pass|fail"
ℹ pass 3
ℹ fail 0
```

### Paso 2 — El encargo, sin el skill

Cada intento va en su rama, para compararlos después:

```console
$ git switch -qc sin-skill
$ ENCARGO="Añade al formulario de encargos la fecha de recogida. No se puede recoger en el pasado ni en lunes (cerramos)."
$ OPCIONES="--model sonnet --setting-sources project --permission-mode acceptEdits --output-format json"
$ claude -p "$ENCARGO" $OPCIONES --allowedTools "Bash(node --test:*) Bash(npm test:*)" > ../sin-skill.json
$ git add -A && git commit -qm "Fecha de recogida" && git diff --stat main
 app.js           |  6 ++++--
 encargos.js      | 13 ++++++++++++-
 encargos.test.js | 19 ++++++++++++++++++-
 index.html       |  1 +
 4 files changed, 35 insertions(+), 4 deletions(-)
```

```anatomia
claude -p "$ENCARGO" --model sonnet --setting-sources project --permission-mode acceptEdits --allowedTools "Bash(npm test:*)"
-p "$ENCARGO" → una sola petición, sin sesión interactiva
--model sonnet → el mismo modelo en los dos intentos; si no, no comparas el skill
--setting-sources project → ignora tus skills, plugins y ajustes personales, que falsearían la prueba
--permission-mode acceptEdits → puede editar archivos sin preguntarte
--allowedTools "Bash(npm test:*)" → puede ejecutar las pruebas, y ningún otro comando
```

### Paso 3 — Instalar ponytail

Vuelve a `main` e instálalo en el proyecto:

```console
$ git switch -q main
$ npx -y skills add DietrichGebert/ponytail --skill ponytail -a claude-code -a opencode -a codex -y 2>/dev/null | tail -n 9
│
◆  Installed 1 skill
│    .agents/skills
│      ✓ ponytail
│        universal: OpenCode, Codex
│        symlinked: Claude Code
│
└  Done! Review skills before use; they run with full agent permissions.

```

«Revisa los skills antes de usarlos»: hazle caso. Son tres minutos de lectura, y es el skill entero:

```console
$ wc -c .agents/skills/ponytail/SKILL.md
3496 .agents/skills/ponytail/SKILL.md
$ grep -E "^[1-6]\. " .agents/skills/ponytail/SKILL.md | cut -c1-76
1. Does it need to exist? Skip features, options and flexibility nobody aske
2. Already in this codebase (a helper, component, service, pattern)? Use it 
3. Standard library or a platform feature? Use it, unless the project has it
4. An installed dependency? Use it. Never add a dependency for a few lines.
5. Can it be one line a reader gets at a glance? One line.
6. Otherwise: the minimum code that works.
$ git add -A && git commit -qm "Skill: ponytail"
```

### Paso 4 — El mismo encargo, con ponytail

Lo único que cambia es `/ponytail` al principio (en Codex, `$ponytail`):

```console
$ git switch -qc con-ponytail
$ claude -p "/ponytail $ENCARGO" $OPCIONES --allowedTools "Bash(node --test:*) Bash(npm test:*)" > ../con-ponytail.json
$ git add -A && git commit -qm "Fecha de recogida" && git diff --stat main
 app.js           |  5 +++--
 encargos.js      |  9 ++++++++-
 encargos.test.js | 10 +++++++++-
 index.html       |  1 +
 4 files changed, 21 insertions(+), 4 deletions(-)
```

### Paso 5 — Comparar

El tuyo saldrá distinto: un agente no da dos veces la misma respuesta. Por eso una sola comparación no demuestra nada. Estas son nuestras cinco, con el mismo encargo y el mismo modelo:

| Líneas añadidas | 1 | 2 | 3 | 4 | 5 | Media |
|---|---|---|---|---|---|---|
| Sin el skill | 60 | 44 | 37 | 35 | 41 | **43** |
| Con ponytail | 21 | 15 | 16 | 21 | 20 | **19** |

Menos de la mitad de código, con las pruebas en verde en los diez casos y un costo casi igual (unos 0.12 USD cada uno). Mira las reglas de las dos ramas:

```console
$ git diff main sin-skill -- encargos.js
$ git diff main con-ponytail -- encargos.js
```

**Lo que ganas.** Para saber qué día es hoy, sin el skill escribió una función de cuatro líneas que rellena ceros. Con él, usó algo que ya trae JavaScript:

```anatomia-codigo
const fechaLocal = (d = new Date()) => d.toLocaleDateString("sv-SE");
toLocaleDateString → da la fecha en hora local, sin librerías
"sv-SE" → el formato sueco es AAAA-MM-DD, el mismo que usa <input type="date">
```

**Lo que pierdes.** El intento de 60 líneas avisaba del lunes **al elegir la fecha**; todos los de ponytail lo dicen al enviar. También rechazaba fechas imposibles, como el 30 de febrero. Nadie lo pidió, y quizá lo querías. Si te importa, dilo en el encargo: ponytail no recorta lo que pides.

> 💡 Esta es la forma de probar **cualquier** skill: mismo encargo, mismo modelo, dos ramas, varias veces. Si no notas la diferencia, desinstálalo.

## Cuándo usarlo

| Úsalo | Mejor no |
|---|---|
| Cambios en un repo con mucho ya hecho: reutiliza en vez de duplicar | Explorar ideas: quieres ver opciones, no la mínima |
| Cuando revisar se volvió tu cuello de botella | Una demo que tiene que lucir desde el primer día |
| Junto a una lista clara de lo que sí hace falta | Encargos vagos: lo vago lo resuelve con lo mínimo |

Para tenerlo siempre activo, instala el plugin en lugar del skill suelto: los comandos están en su [ficha](../../docs/md/cheatsheet.md#ponytail).

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/01-menos-codigo/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo.*

1. ⭐ **Recupera lo perdido.** Con ponytail, pide además que avise del lunes al elegir la fecha. ¿Cuántas líneas cuesta?
2. ⭐⭐ **El revisor.** Instala también `ponytail-review` y pásalo por la rama `sin-skill`. ¿Qué propone quitar? ¿Estás de acuerdo con todo?

<details>
<summary>Pistas</summary>

- **1.** Búscalo en el diff: `setCustomValidity` es la pieza del navegador para esto.
- **2.** `npx skills add DietrichGebert/ponytail --skill ponytail-review`, y después `/ponytail-review` seguido de «la rama sin-skill contra main».

</details>

## Limpieza

No hace falta: los otros ejercicios usan carpetas distintas. `bash scripts/cleanup.sh` borra todo `lab/`.
