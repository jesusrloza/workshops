# 03 · Mejores interfaces

> **Objetivo:** pedir la misma página sin y con **frontend-design**, medirla con el detector de **impeccable** y consultar **modern-web-guidance**. Al terminar sabrás cuál usar para empezar, cuál para mejorar y cuál para construir bien.

Pídele una página a un agente y se parecerá a todas las demás. No es mal gusto: sin indicaciones, da la respuesta más probable. Cada uno de estos skills ataca una parte distinta del problema:

| Skill | Responde a… | Momento |
|---|---|---|
| **frontend-design** | ¿qué aspecto debe tener *esta* página y no otra? | al empezar |
| **modern-web-guidance** | ¿cómo se construye hoy, con lo que trae el navegador? | al programar |
| **impeccable** | ¿qué mejoro, y qué delata que la hizo una IA? | sobre lo que ya existe |
| **web-design-guidelines** | ¿qué detalle se me olvidó? | antes del PR |

## Antes de empezar

```console
$ bash exercises/03-interfaz/check.sh --pre
```

## Pasos

### Paso 1 — La página, sin skill

El encargo está en [`pagina.txt`](pagina.txt): la portada de una panadería de barrio que hornea de noche, abre a las 7 y cierra los lunes.

```console
$ mkdir -p lab/web && cd lab/web && git init -q .
$ PAGINA=$(cat ../../exercises/03-interfaz/pagina.txt)
$ OPCIONES="--model sonnet --setting-sources project --permission-mode acceptEdits --output-format json"
$ claude -p "$PAGINA Guárdala en sin.html." $OPCIONES > sin.json
```

### Paso 2 — La misma, con frontend-design

```console
$ npx -y skills add anthropics/skills --skill frontend-design -a claude-code -a opencode -a codex -y 2>/dev/null | grep "✓"
│      ✓ frontend-design  Example Skills
$ claude -p "/frontend-design $PAGINA Guárdala en con.html." $OPCIONES > con.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD · \(.num_turns) turnos · \(.duration_ms/1000|round) s"' sin.json con.json
0.15 USD · 5 turnos · 46 s
0.24 USD · 7 turnos · 85 s
```

Ábrelas en el navegador. Estas son las nuestras, primero sin el skill:

![Sin el skill: degradado de noche a naranja, título con serifa y las últimas palabras en cursiva naranja, botón en forma de píldora y un pan brillante](../../docs/assets/capturas/web-sin.png)

Y con él:

![Con frontend-design: fondo color masa, título negro enorme y un control para mover la hora y ver en qué fase va el pan](../../docs/assets/capturas/web-con.png)

La primera es correcta, y ya la has visto cien veces. La generamos cuatro veces, y **las cuatro** salieron con el mismo título («Mientras duermes, *sube el pan*»), el mismo degradado nocturno y las últimas palabras en cursiva naranja. Con el skill, las cuatro partieron de algo propio de esta panadería, la línea de tiempo de la noche, y ninguna usó la cursiva. Eso sí, también se parecen entre ellas, y una volvió al degradado: el skill te saca de la plantilla de todos, pero la dirección la sigues dando tú.

> ⚠️ **Más bonita no es más cierta.** El encargo no dice a qué hora cierra la panadería. La página con el skill afirma que a las 15:00, y hasta puso una hora límite para los encargos. En otra corrida se inventó un número de WhatsApp. Un skill de diseño no revisa los datos: eso te toca a ti.

### Paso 3 — Medir, sin IA

[impeccable](https://github.com/pbakaus/impeccable) trae un detector de 63 reglas fijas. No usa ningún modelo: no cuesta nada, tarda segundos y da siempre el mismo resultado.

```console
$ for p in sin con; do npx -y impeccable detect --json $p.html > $p-avisos.json; echo "$p: $(jq length $p-avisos.json) avisos"; done
sin: 6 avisos
con: 0 avisos
$ jq -r '.[] | "\(.antipattern) · \(.snippet)"' sin-avisos.json
low-contrast · 2.7:1 (need 4.5:1) — text #f6efe2 on #d9783c (gradient on header) (and 5 more)
low-contrast · 1.5:1 (need 4.5:1) — text #f0a04b on #d9783c (gradient on header)
dark-glow · Zero-offset box-shadow glow (#f0a04b)
italic-serif-display · italic serif h1 (iowan old style) at 88px "Mientras duermes, sube el pan."
cream-palette · cream/beige page background rgb(246, 239, 226)
dark-glow · Zero-offset box-shadow glow (#f0a04b)
```

`italic-serif-display` y `cream-palette` son justo los tics que viste en la captura. Los de contraste, en cambio, míralos antes de creértelos: comparan el texto con el color **más claro** del degradado, el naranja de abajo, y el título está arriba, sobre fondo casi negro. **Un aviso es un sitio donde mirar, no un veredicto**, y cero avisos tampoco significa que la página sea buena.

### Paso 4 — Mejorar lo que ya existe

Donde impeccable más ayuda es sobre una página que ya tienes. En lugar de «hazla mejor», le das una orden con nombre y una parte concreta:

| Quieres… | Pides |
|---|---|
| una opinión con prioridades | `/impeccable critique la portada` |
| bajarle el volumen | `/impeccable quieter la portada` |
| arreglar letra y jerarquía | `/impeccable typeset los panes de hoy` |
| que aguante errores y textos largos | `/impeccable harden el formulario` |
| el repaso final | `/impeccable polish el horario` |

Lo probamos con `polish` sobre otra de las páginas sin skill (0.27 USD, 70 s). No cambió el estilo: agrandó los botones de cantidad, mejoró el foco del teclado, explicó qué hacer con el pedido vacío y terminó con una lista de **datos que faltaban y no quiso inventar**: la dirección, el teléfono y la hora de cierre.

Si quieres probarlo tú, `npx impeccable install` lo instala en el proyecto; los pasos están en su [ficha](../../docs/md/cheatsheet.md#impeccable).

### Paso 5 — Lo que el navegador ya sabe hacer

Los modelos aprendieron con años de código viejo, y por eso escriben JavaScript para cosas que hoy son un atributo. [modern-web-guidance](https://github.com/GoogleChrome/modern-web-guidance), del equipo de Chrome, es un buscador de guías al día. El agente lo consulta solo, pero puedes ver lo mismo que él sin instalar nada:

```console
$ npx -y modern-web-guidance@latest search "close a dialog when clicking outside" | jq -r '.[:2][] | "\(.id) — \(.description)"'
light-dismiss-a-dialog — Create a modal dialog that can be closed via light dismiss (i.e. clicking or tapping outside of the dialog)
dialog — Build a modal or non-modal dialog component that is accessible, manages focus appropriately, and can be dismissed the way users expect on each platform.
$ npx -y modern-web-guidance@latest retrieve light-dismiss-a-dialog | grep -A3 "^To enable"
To enable light-dismiss:

1. Add `closedby="any"` to the `<dialog>` element.
2. Open the dialog using `dialog.showModal()`.
```

Cerrar una ventana al pulsar fuera era un clásico de quince líneas con sus fallos. Hoy es esto:

```anatomia-codigo
<dialog id="pedido" closedby="any" aria-labelledby="titulo">
<dialog → ventana del navegador: atrapa el foco y se cierra con Esc
closedby="any" → se cierra también al pulsar fuera, sin JavaScript
aria-labelledby="titulo" → el lector de pantalla anuncia su título
```

La guía dice además qué hacer en los navegadores que aún no lo admiten. Funciona buscando en español, pero en inglés ordena mejor los resultados.

## Cómo combinarlos

No los actives todos a la vez. Un orden que funciona:

1. **frontend-design** para decidir el aspecto de una página nueva. Si ya tienes un sistema de diseño, sáltatelo.
2. **modern-web-guidance** mientras se construye.
3. **impeccable** (o `web-design-guidelines`, más corto) para repasar, una parte cada vez.
4. **Tus ojos**, en el móvil y con datos reales.

## Verifica

Desde la carpeta del taller:

```console
$ cd ../..
$ bash exercises/03-interfaz/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo.*

1. ⭐ **Tu propia página.** Pasa el detector por una web tuya: `npx impeccable detect` acepta también una URL. ¿Cuántos avisos son de verdad?
2. ⭐⭐ **¿Skill o buen encargo?** Repite el paso 1 sin skill, pero añade al encargo tres frases de dirección de arte tuyas. ¿Se acerca a la versión con frontend-design?

<details>
<summary>Pistas</summary>

- **1.** Con `--json` y `jq 'group_by(.antipattern)'` los agrupas por tipo.
- **2.** Di de qué tema concreto debe partir, qué tipografía quieres y qué tres cosas no quieres ver. Un skill es, al final, un buen encargo que escribió otra persona.

</details>

## Limpieza

```console
$ bash scripts/cleanup.sh -y
✔ Borrado lab/.
```
