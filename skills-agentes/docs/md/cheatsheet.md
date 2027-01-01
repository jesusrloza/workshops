# Fichas

> Qué hace cada skill, cuándo usarlo y el comando para instalarlo. Comprobado el 1 de enero de 2027.

**Cómo leer «Probado»:** ✔ *usado* = lo ejecutamos en esta guía y enseñamos el resultado; *instalado* = comprobamos que el comando de Claude Code funciona, pero la descripción viene de su documentación; *documentación* = solo la leímos. Los comandos de Codex, Cursor y otros salen siempre de la documentación de cada autor.

## De un vistazo

| Skill | En una frase | Estrellas | Licencia | Probado |
|---|---|---|---|---|
| [ponytail](#ponytail) | el código mínimo que resuelve la tarea | 224 mil | MIT | ✔ usado |
| [brainmaxxing](#brainmaxxing) | memoria en Markdown que crece con tus correcciones | 3.7 mil | MIT | ✔ usado |
| [pstack](#pstack) | el modo de trabajo riguroso de Lauren Tan | 34 mil (repo de Cursor) | MIT | instalado |
| [superpowers](#superpowers) | un método completo: idea, plan, TDD, revisión | 347 mil | MIT | instalado |
| [Los de Matt Pocock](#los-skills-de-matt-pocock) | que el agente te entreviste antes de construir | 365 mil | MIT | instalado |
| [frontend-design](#frontend-design) | dirección de arte para que no parezca plantilla | 214 mil (repo de Anthropic) | Apache-2.0 | ✔ usado |
| [impeccable](#impeccable) | vocabulario y revisor de diseño | 135 mil | Apache-2.0 | ✔ usado |
| [modern-web-guidance](#modern-web-guidance) | lo que el navegador ya sabe hacer | 32 mil | Apache-2.0 | ✔ usado |
| [web-design-guidelines](#web-design-guidelines) | lista de control de interfaz, con `archivo:línea` | 37 mil (repo de Vercel) | MIT | documentación |

Las estrellas son del repositorio, no del skill, y miden fama, no calidad.

## Construir

### ponytail

[DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail) · pruébalo en el [01](../../exercises/01-menos-codigo/README.md)

- **Cómo funciona:** seis preguntas antes de escribir código (¿hace falta?, ¿ya existe?, ¿lo trae la plataforma?…). Se para en la primera que resuelve el problema.
- **Valor:** menos código que leer, revisar y mantener.
- **Úsalo:** en casi cualquier cambio de código, sobre todo en un repo con mucho ya hecho.
- **No lo uses:** para explorar ideas o cuando quieres algo vistoso y completo desde el principio.
- **También trae:** `/ponytail-review` (revisa un cambio) y `/ponytail-audit` (revisa el repo entero).

| Agente | Instalación |
|---|---|
| Claude Code | `/plugin marketplace add DietrichGebert/ponytail` y `/plugin install ponytail@ponytail` |
| Codex | `codex plugin marketplace add DietrichGebert/ponytail` y `codex plugin add ponytail@ponytail`; acepta sus hooks en `/hooks` |
| OpenCode | `opencode plugin add @dietrichgebert/ponytail` |
| Cualquiera | `npx skills add DietrichGebert/ponytail --skill ponytail` |

El plugin lo deja activo en todas las sesiones. Con `npx skills` lo llamas tú o lo elige el agente.

## Método y memoria

### brainmaxxing

[poteto/brainmaxxing](https://github.com/poteto/brainmaxxing) · pruébalo en el [02](../../exercises/02-metodo-y-memoria/README.md)

- **Cómo funciona:** una carpeta `brain/` en tu repo. `/reflect` guarda lo aprendido, `/ruminate` lo busca en conversaciones viejas y `/meditate` lo poda.
- **Valor:** no corriges dos veces lo mismo, y la memoria se lee y se revisa como cualquier archivo.
- **Úsalo:** en un proyecto en el que trabajas semanas.
- **No lo uses:** en un proyecto de una tarde, o si tu equipo ya lleva bien su `AGENTS.md`.
- **Ten en cuenta:** el repo no cambia desde febrero de 2026. Sus hooks son para Claude Code; en otros agentes funcionan los skills, pero no la carga automática.

**Instalación:** pídeselo a tu agente, como sugiere su autora: «Instala brainmaxxing desde https://github.com/poteto/brainmaxxing en este proyecto». O a mano, como en el 02.

### pstack

[cursor/plugins/pstack](https://github.com/cursor/plugins/tree/main/pstack) · de Lauren Tan (*poteto*), del equipo de React Compiler y hoy en el de Grok Bot, [según AI Engineer](https://ai.engineer/speakers/lauren-tan)

- **Cómo funciona:** `/poteto-mode` lee tu encargo, elige una de 22 guías (arreglar un fallo, investigar, medir rendimiento, abrir un PR…) y llama a los demás skills según hagan falta.
- **Valor:** obliga a reproducir, medir y demostrar antes de decir «listo».
- **Úsalo:** en fallos difíciles, cambios grandes y trabajo largo sin supervisión.
- **No lo uses:** para cambiar un texto o un color. Por defecto usa modelos caros con mucho razonamiento; ajústalo con `/setup-pstack`.
- **Sueltos muy útiles:** `/how` (cómo funciona esta parte), `/why` (por qué se hizo así), `/interrogate` (revisión dura de un cambio), `/unslop` (quita el tono de IA de un texto).

| Agente | Instalación |
|---|---|
| Cursor | `/add-plugin pstack` |
| Claude Code | `/plugin marketplace add cursor/plugins` y `/plugin install pstack@cursor-plugins`; los comandos llevan prefijo: `/pstack:poteto-mode` |

### superpowers

[obra/superpowers](https://github.com/obra/superpowers) · de Jesse Vincent

- **Cómo funciona:** se activa solo. Primero pregunta qué quieres de verdad, luego escribe un diseño y un plan, y solo entonces programa, con TDD y revisión.
- **Valor:** disciplina completa sin tener que acordarte de pedirla.
- **Úsalo:** en funciones nuevas de varias horas, o si empiezas con agentes y quieres un método ya montado.
- **No lo uses:** para cambios de cinco minutos: el proceso cuesta más que el cambio. Y no lo juntes con pstack: los dos quieren dirigir.

| Agente | Instalación |
|---|---|
| Claude Code | `/plugin install superpowers@claude-plugins-official` |
| Codex | `/plugins`, busca `superpowers` e instálalo |
| Cursor | `/add-plugin superpowers` |
| OpenCode | dile: «Fetch and follow instructions from https://raw.githubusercontent.com/obra/superpowers/refs/heads/main/.opencode/INSTALL.md» |
| Otros | Gemini CLI, Copilot CLI y más, en su [README](https://github.com/obra/superpowers#installation) |

### Los skills de Matt Pocock

[mattpocock/skills](https://github.com/mattpocock/skills) · piezas sueltas, no un método único

- **Cómo funciona:** el más famoso, `/grill-me`, te entrevista por rondas: cada pregunta trae su respuesta recomendada y no para hasta que no queda nada supuesto.
- **Valor:** descubres lo que no habías decidido antes de que el agente lo decida por ti.
- **Úsalo:** antes de una función nueva o de una decisión difícil de deshacer.
- **No lo uses:** si ya tienes claro lo que quieres: serán veinte preguntas que sabes contestar.
- **Otros del mismo repo:** `/grill-with-docs` (además escribe el glosario y las decisiones), `tdd`, `diagnosing-bugs`, `/handoff` (pasar el trabajo a otra sesión).

| Agente | Instalación |
|---|---|
| Claude Code | `claude plugin install mattpocock-skills@claude-plugins-official` |
| Cualquiera | `npx skills add mattpocock/skills` y elige; después, `/setup-matt-pocock-skills` una vez por repo |

## Interfaces

### frontend-design

[anthropics/skills](https://github.com/anthropics/skills/tree/main/skills/frontend-design) · pruébalo en el [03](../../exercises/03-interfaz/README.md)

- **Cómo funciona:** son dos páginas de dirección de arte: parte del tema, elige tipografía y color con intención y evita los tics de página generada.
- **Valor:** páginas nuevas con carácter propio.
- **Úsalo:** al empezar una página o rehacer su aspecto.
- **No lo uses:** si ya tienes un sistema de diseño que respetar: pide carácter justo donde necesitas consistencia.

**Instalación, en cualquier agente:** `npx skills add anthropics/skills --skill frontend-design`

### impeccable

[pbakaus/impeccable](https://github.com/pbakaus/impeccable) · pruébalo en el [03](../../exercises/03-interfaz/README.md)

- **Cómo funciona:** 24 órdenes con nombre (`critique`, `polish`, `quieter`, `typeset`, `harden`…) y un detector de 63 reglas que no usa IA.
- **Valor:** palabras para pedir lo que quieres, y un revisor que da el mismo resultado cada vez.
- **Úsalo:** sobre una interfaz que ya existe, apuntando a una sola parte: `/impeccable critique la tabla de precios`.
- **No lo uses:** para rediseñar la página entera de una vez.

**Instalación:** `npx impeccable install` detecta tus agentes. Después, `/impeccable init` una vez por proyecto. El detector no necesita instalación: `npx impeccable detect index.html`.

### modern-web-guidance

[GoogleChrome/modern-web-guidance](https://github.com/GoogleChrome/modern-web-guidance) · de Chrome, con Edge, Firefox y MDN · pruébalo en el [03](../../exercises/03-interfaz/README.md)

- **Cómo funciona:** un buscador de guías. El agente busca el tema, lee solo esa guía y escribe con ella.
- **Valor:** menos JavaScript, más navegador: `<dialog>`, popovers, validación, View Transitions, rendimiento, accesibilidad.
- **Úsalo:** siempre que se toque HTML, CSS o JavaScript del navegador.
- **No lo uses:** para elegir el aspecto. Dice *cómo* construirlo, no cómo debe verse: combínalo con frontend-design.

| Agente | Instalación |
|---|---|
| Cualquiera | `npx modern-web-guidance@latest install` |
| Claude Code | `/plugin marketplace add GoogleChrome/modern-web-guidance` y `/plugin install modern-web-guidance@googlechrome` |

### web-design-guidelines

[vercel-labs/agent-skills](https://github.com/vercel-labs/agent-skills)

- **Cómo funciona:** repasa tus archivos contra una lista de reglas de interfaz (foco, formularios, movimiento, textos) y contesta con `archivo:línea`.
- **Valor:** una revisión rápida de detalles que casi todos olvidan.
- **Úsalo:** antes de abrir un PR que toca la interfaz.
- **No lo uses:** como auditoría de accesibilidad completa.

**Instalación, en cualquier agente:** `npx skills add vercel-labs/agent-skills --skill web-design-guidelines`. Si usas React, el mismo repo trae `vercel-react-best-practices`.

## Repartir el gasto entre modelos

¿Se acerca el límite de tu plan? La pregunta habitual es si hay un skill que lo detecte y siga con modelos gratuitos. **No encontramos ninguno con buena reputación, y hay un motivo:** un skill son instrucciones que lee el modelo. Cuando el límite salta, ya no hay modelo que las lea. El relevo tiene que estar **fuera** (un router) o hacerse **antes** (delegar).

Estas piezas no son skills sueltos, pero resuelven el problema. De menos a más invasivo:

| Opción | Qué hace | ¿Salta sola en el límite? | Reputación | Probado |
|---|---|---|---|---|
| `/model opusplan` | Opus planea y Sonnet implementa | no | de serie en Claude Code | documentación |
| [OpenCode con un modelo gratuito](#delegar-en-opencode) | implementa lo que otro modelo decidió | no: lo lanzas tú o tu agente | OpenCode es muy usado | ✔ usado |
| [codex-plugin-cc](#codex-plugin-cc) | Claude Code le pasa tareas a Codex | no | 36 mil estrellas, de OpenAI | documentación |
| [claude-code-router](#claude-code-router) | desvía las peticiones a otros proveedores | sí, si lo configuras | 39 mil estrellas | documentación |
| 9router | suscripción, luego barato, luego gratis | sí | 34 mil estrellas, con avisos de seguridad graves | no lo recomendamos |

> ⚠️ `--fallback-model`, de Claude Code, **no** sirve para esto: cambia de modelo si el tuyo está caído o saturado, pero no por límite de uso, según [su documentación](https://code.claude.com/docs/en/model-config).

### Delegar en OpenCode

El modelo bueno decide y uno gratuito escribe. Sirve hoy, sin instalar ningún skill:

1. Con tu mejor modelo: «No programes. Escribe en `PLAN.md` las decisiones, tan concretas que un modelo más sencillo pueda implementarlas sin decidir nada».
2. Con el gratuito, en una rama: que lo implemente.
3. Otra vez con el bueno: que revise **el diff**, no el proyecto entero.

El paso 2, en la terminal:

```text
opencode models | grep free
opencode run -m opencode/deepseek-v4.1-flash-free "Lee PLAN.md e impleméntalo tal cual. Ejecuta npm test."
```

Probamos el encargo del [01](../../exercises/01-menos-codigo/README.md) con tres modelos gratuitos:

| Modelo gratuito | Resultado |
|---|---|
| DeepSeek V4.1 Flash | 2 de 2 bien, con pruebas, en 20 y 30 s. 56 y 40 líneas: convendría sumarle ponytail |
| Nemotron 3.5 Lightning | 1 de 2: una vez terminó bien en casi 5 minutos; la otra la cortamos a los 110 s |
| GLM 5.3 Flash | no estaba disponible |

Ese es el trato: gratis, pero la lista cambia y a veces no responde.

También probamos el reparto completo con la página del [03](../../exercises/03-interfaz/README.md): Opus con `--effort high` y frontend-design escribió el diseño, y DeepSeek V4.1 Flash lo programó:

![Página diseñada por Opus y programada por un modelo gratuito: cielo azul marino en franjas que amanece en amarillo, un pan con una espiga, y los datos que faltan marcados entre corchetes](../assets/capturas/web-reparto.png)

Es la más propia de todas las que hicimos, salió sin avisos del detector y **dejó marcados los datos que faltaban** en lugar de inventarlos, porque el encargo lo pedía. Pero mira el precio: solo el diseño costó **0.75 USD**, y Sonnet había hecho la página entera por 0.24. Repartir mejora el resultado; **ahorra solo si lo que delegas es mucho más grande que el plan**.

- **Úsalo:** en tareas acotadas, con pruebas que digan si salió bien.
- **No lo uses:** con código privado o de tu trabajo sin leer antes las condiciones. [OpenCode avisa](https://opencode.ai/docs/zen/) de que algunos modelos gratuitos usan los datos para mejorar; de DeepSeek V4.1 Flash dice que no los conserva.

### codex-plugin-cc

[openai/codex-plugin-cc](https://github.com/openai/codex-plugin-cc) · de OpenAI

- **Cómo funciona:** `/codex:rescue` le pasa una tarea a Codex sin salir de Claude Code, y `/codex:review` le pide una revisión.
- **Valor:** gasta el límite de **otra** cuenta tuya, la de ChatGPT (vale la gratuita), y te da una segunda opinión de otro modelo.
- **No lo uses:** si no tienes cuenta de ChatGPT o no quieres que tu código pase por dos empresas.

**Instalación en Claude Code:** `/plugin marketplace add openai/codex-plugin-cc`, `/plugin install codex@openai-codex` y `/codex:setup`.

### claude-code-router

[musistudio/claude-code-router](https://github.com/musistudio/claude-code-router)

- **Cómo funciona:** un servidor en tu máquina entre tu agente y los proveedores. Tú pones las claves y el orden de relevo.
- **Valor:** es lo más parecido a «cuando se acabe uno, sigue con otro».
- **Úsalo:** con **claves de API** propias de otros proveedores.
- **No lo uses:** para pasar por él tu suscripción de Claude sin leer antes [las condiciones](https://code.claude.com/docs/en/legal-and-compliance). El acceso con suscripción está pensado para Claude Code y las apps de Anthropic, y un tercero no puede encaminar peticiones con ella en nombre de sus usuarios.

**Instalación:** `npm install -g @musistudio/claude-code-router@latest`, o su app de escritorio.

**Por qué no 9router:** hace justo lo que se busca, pero guarda las credenciales de todas tus cuentas y, entre junio y diciembre de 2026, publicó 18 [avisos de seguridad](https://github.com/decolua/9router/security/advisories) altos o críticos, uno de ellos por robo completo de credenciales.

## Encontrar más

- [skills.sh](https://skills.sh): buscador y clasificación por instalaciones. También `npx skills find TEMA`.
- [Agent Skills](https://agentskills.io): la especificación del estándar.

## Mantenerlos

| Quiero… | Comando |
|---|---|
| ver lo instalado en el proyecto | `npx skills list` |
| saber si hay versiones nuevas | `npx skills check` |
| actualizar | `npx skills update`, y revisa el `git diff` |
| instalar lo mismo en otra máquina | `npx skills install` (lee `skills-lock.json`) |
| quitar uno | `npx skills remove ponytail` |
