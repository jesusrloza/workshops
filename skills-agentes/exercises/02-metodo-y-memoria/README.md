# 02 · Método y memoria

> **Objetivo:** corregir a tu agente **una sola vez**. Con **brainmaxxing**, la corrección queda escrita en el repo y la aplica una sesión que nunca te oyó decirla. Después, cómo elegir entre pstack, superpowers y los skills de Matt Pocock.

Cada sesión empieza en blanco. Le explicas al agente que los teléfonos llevan 10 dígitos, lo arregla, cierras, y mañana vuelve a suponer 9.

[brainmaxxing](https://github.com/poteto/brainmaxxing) es de Lauren Tan (*poteto*), del equipo de React Compiler. La idea cabe en una frase: una carpeta `brain/` con notas en Markdown, dentro del repo, que el agente lee al empezar y completa cuando aprende algo.

![El ciclo de brainmaxxing: corriges, la nota queda en brain/, la sesión siguiente la lee y /meditate la poda](../../docs/assets/diagrams/memoria.svg)

## Antes de empezar

```console
$ bash exercises/02-metodo-y-memoria/check.sh --pre
```

## Pasos

### Paso 1 — Instalar brainmaxxing

Trae tres piezas: seis skills, la carpeta `brain/` y dos **hooks**. Como los hooks se ejecutan solos, léelos antes de copiarlos:

```console
$ mkdir -p lab && cp -r material/panaderia lab/memoria && cd lab/memoria
$ git init -q -b main . && git add -A && git commit -qm "Panadería: punto de partida"
$ git clone -q --depth 1 https://github.com/poteto/brainmaxxing ../brainmaxxing
$ cat ../brainmaxxing/.claude/hooks/inject-brain.sh
#!/bin/bash
# Inject brain index at session start so the agent knows what knowledge is available.

BRAIN_INDEX="$CLAUDE_PROJECT_DIR/brain/index.md"

if [ -f "$BRAIN_INDEX" ]; then
  echo "Brain vault index — read the relevant files before acting:"
  echo ""
  cat "$BRAIN_INDEX"
fi
```

Solo enseña el índice al empezar la sesión. El otro, `auto-index-brain.sh`, rehace ese índice cuando cambian las notas. Instala:

```console
$ npx -y skills add poteto/brainmaxxing --skill '*' -a claude-code -a opencode -a codex -y 2>/dev/null | grep "✓"
│      ✓ brain
│      ✓ meditate
│      ✓ plan
│      ✓ reflect
│      ✓ review
│      ✓ ruminate
$ cp -r ../brainmaxxing/brain ../brainmaxxing/CLAUDE.md . && cp -r ../brainmaxxing/.claude/hooks ../brainmaxxing/.claude/settings.json .claude/
$ git add -A && git commit -qm "brainmaxxing" && git tag antes
```

> ⚠️ En un proyecto tuyo, no copies encima: si ya tienes `CLAUDE.md` o `.claude/settings.json`, añade su contenido al tuyo.

> 🔁 **En Codex u OpenCode** funcionan los skills, pero no estos hooks. Copia el texto de `CLAUDE.md` a tu `AGENTS.md` y añade: «al empezar, lee `brain/index.md`».

### Paso 2 — Equivocarse, corregir, recordar

Un encargo al que le falta un dato a propósito: cuántos dígitos tiene un teléfono.

```console
$ OPCIONES="--model sonnet --setting-sources project --permission-mode acceptEdits"
$ PRUEBAS="Bash(node --test:*) Bash(npm test:*)"
$ claude -p "Añade al formulario de encargos un campo de teléfono, con su validación y su prueba." $OPCIONES --allowedTools "$PRUEBAS" > ../intento.txt
$ git diff -- encargos.js | grep "^+.*d{"
+  if (!/^(\+34)?[6789]\d{8}$/.test(tel)) return "Revisa el teléfono";
```

Supuso teléfonos de España: 9 cifras y `+34`. Nadie se lo dijo; lo dedujo de que la página está en español. Corrígelo en la misma conversación:

```console
$ claude -p --continue "Corrige: los teléfonos son siempre de 10 dígitos y se guardan sin espacios ni guiones. Es una regla del negocio: va en encargos.js, no en el HTML." $OPCIONES --allowedTools "$PRUEBAS" > ../correccion.txt
$ claude -p --continue "/reflect" $OPCIONES > ../reflect.txt
$ git add -A && git commit -qm "Teléfono, y lo aprendido"
$ git diff antes -- brain | grep "^+[^+]"
+# Reglas de negocio
+- Las reglas de un encargo van en `encargos.js` (con prueba en `encargos.test.js`), no en el HTML.
+- Teléfonos: siempre 10 dígitos; se guardan sin espacios ni guiones.
+  - No asumir formato español (9 cifras, `+34`) por estar la interfaz en español.
+## Codebase
+- [[codebase/reglas-de-negocio]]
```

No guardó «el usuario me corrigió», sino la regla, dónde va y **el error que no debe repetir**. Es un archivo del repo: si dice algo mal, lo editas; si cambia, sale en el PR.

Quizá la nota ya estaba antes de `/reflect`. Nos pasó en dos pruebas: el `CLAUDE.md` de brainmaxxing pide escribir tras cada corrección, y el agente lo hizo en el momento. Ahí `/reflect` es la red de seguridad: una vez contestó que no había nada nuevo y otra añadió una lección más general, «Formatos y límites del negocio: no suponerlos; si no constan, preguntar».

### Paso 3 — Otra sesión, otra carpeta

La prueba de verdad: un proyecto sin el campo de teléfono, sin historial y sin conversación previa. Lo único que se lleva es `brain/`.

```console
$ mkdir ../nueva && git archive antes | tar x -C ../nueva && rm -r ../nueva/brain && git archive main brain | tar x -C ../nueva
$ cd ../nueva && git init -q -b main . && git add -A && git commit -qm "Proyecto nuevo, con la memoria"
$ claude -p "Añade al formulario de encargos un campo de teléfono, con su validación y su prueba." $OPCIONES --allowedTools "$PRUEBAS" > ../nueva.txt
$ git diff -- encargos.js | grep "^+.*d{"
+  if (!/^\d{10}$/.test(normalizarTelefono(telefono))) return "El teléfono debe tener 10 dígitos";
```

El mismo encargo, palabra por palabra, y esta vez acierta. En su respuesta dice de dónde lo sacó: «sigue la nota de reglas de negocio del proyecto».

| El primer intento usó 10 dígitos | Veces |
|---|---|
| Sin la nota | 0 de 6 |
| Con la nota | 4 de 4 |

### Paso 4 — Podar

Una memoria que solo crece acaba estorbando. De vez en cuando:

- **`/meditate`** repasa las notas, borra las viejas y propone mejoras a tus skills.
- **`/ruminate`** busca en tus conversaciones pasadas correcciones que nunca se apuntaron. Útil el primer día, si ya llevas meses con el proyecto.

Y la regla que da el propio `/reflect`: si algo se puede comprobar con una prueba o un linter, no escribas una nota, **escribe la prueba**.

## Y los que te dan un método completo

brainmaxxing recuerda. Estos otros deciden **cómo se trabaja**. No los ejecutamos en esta guía: lo que sigue viene de su documentación.

| | [pstack](../../docs/md/cheatsheet.md#pstack) | [superpowers](../../docs/md/cheatsheet.md#superpowers) | [Matt Pocock](../../docs/md/cheatsheet.md#los-skills-de-matt-pocock) |
|---|---|---|---|
| **De** | Lauren Tan, en el repo de Cursor | Jesse Vincent | Matt Pocock |
| **En una frase** | rigor a demanda | método siempre puesto | piezas sueltas |
| **Cómo empieza** | escribes `/poteto-mode` y tu encargo | solo, en cuanto pides construir algo | eliges la pieza: `/grill-me`, `/tdd`… |
| **Lo que más insiste** | demostrar que funciona, con evidencia | diseño y plan aprobados antes del código | que no quede nada supuesto |
| **Brilla en** | fallos difíciles, rendimiento, trabajo largo | funciones nuevas de varias horas | aclarar una idea antes de empezar |
| **El precio** | modelos caros y mucho razonamiento | ceremonia, también en lo pequeño | tú decides qué usar y cuándo |

**Si no sabes cuál:** empieza por `/grill-me`. Es un solo skill, cabe en una pantalla y se nota el primer día. Cuando quieras más disciplina, prueba pstack o superpowers, **uno de los dos**: ambos quieren dirigir la sesión.

Un ejemplo de encargo para cada uno:

```text
/grill-me Quiero que la panadería acepte encargos recurrentes.

/poteto-mode A veces un encargo sale con las piezas del anterior. Reprodúcelo primero; luego arréglalo y demuéstralo.

(superpowers, sin comando) Vamos a añadir encargos recurrentes a la panadería.
```

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/02-metodo-y-memoria/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo.*

1. ⭐ **Una nota equivocada.** En `lab/nueva`, cambia la nota a 8 dígitos y repite el encargo. ¿El agente obedece o duda? ¿Qué te dice eso de revisar `brain/` en los PR?
2. ⭐⭐ **De nota a prueba.** ¿Qué parte de la nota sobra ya, porque la comprueba `encargos.test.js`? ¿Y cuál no puede comprobar una prueba?

<details>
<summary>Pistas</summary>

- **1.** Antes de repetir, deja el código como estaba: `git checkout -- . && git clean -fd`. Después edita la nota.
- **2.** «10 dígitos» lo vigila una prueba en cuanto existe el campo. «No supongas el formato por el idioma» es criterio: solo cabe en una nota.

</details>

## Limpieza

No hace falta. `bash scripts/cleanup.sh` borra todo `lab/`.
