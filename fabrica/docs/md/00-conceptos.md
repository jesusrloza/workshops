# 00 · El nuevo oficio

> **Objetivo:** entender dónde se queda la persona cuando los agentes escriben y revisan casi todo el código, qué escribe y qué deja de leer, y por qué más agentes no es más fábrica.

Una **fábrica de software** es automatizar las partes del ciclo de desarrollo que tiene sentido automatizar: de la señal (un ticket, un error en producción) al código en `main`, con agentes en los pasos que antes hacía una persona. La idea no es nueva (CI/CD ya automatizaba el final). Lo nuevo es que ahora los agentes también escriben el código y hacen la primera revisión.

## Dónde estás

Dan Shapiro ordena el camino en cinco niveles, como la conducción autónoma. Casi todos se quedan en el 3, revisando diffs todo el día. Este taller apunta al 4:

![Los niveles 0 a 5: casi todos se quedan en el 3, revisando diffs; la meta del taller es el 4, spec y evidencia](../assets/diagrams/niveles.svg)

El salto del 3 al 4 no consiste en leer más rápido: consiste en **dejar de ser quien comprueba**. Mientras tú seas la única prueba de que algo funciona, solo puedes llevar uno o dos agentes a la vez. Con verificadores que no dependen de ti, puedes llevar decenas.

## La persona cambia de sitio

Todas las fuentes que leímos coinciden en esto, incluidas las que defienden posturas opuestas: **la persona sale de en medio y se queda en los extremos**.

![La planta: en el taller de planos decides y firmas el contrato; en la línea trabajan el agente y las máquinas; al final lees la evidencia](../assets/diagrams/tarea.svg)

- **Antes**, en el **taller de planos**, decides qué entra (triaje) y qué significa «hecho»: una spec corta y las **pruebas de aceptación**. Puedes redactarlas con un agente, y la idea puede venir de ti, de una investigación o de un cliente. Lo que no cambia: las firmas tú, van en su propio commit y el agente que implementa no las puede tocar.
- **En medio** el agente implementa en su worktree; un hook no lo deja terminar mientras `check.sh` esté en rojo; un agente con contexto nuevo revisa; un script decide el riesgo según las rutas que toca el cambio.
- **Después** lees la **evidencia** (la salida del check, la prueba, las pocas líneas que importan) y apruebas lo que es de riesgo. Y alguien mide: costo, rondas, reverts.

## La planta, pieza por pieza

La metáfora de la fábrica no es solo un nombre. La industria resolvió hace décadas el mismo problema: producir mucho sin revisar cada pieza a mano. Varias de sus ideas, sobre todo las del sistema de producción de Toyota, tienen un equivalente directo. Esta es la fábrica completa, de la señal al bucle externo:

![La fábrica completa: señales, triaje, contrato, plano e hilos; la línea con implementa, check.sh, revisor y riesgo; después evidencia, merge y mejora, que vuelve a las señales con reglas nuevas](../assets/diagrams/flujo.svg)

Y cada estación, con su nombre en la planta. Esta tabla es la única traducción: en el resto del taller, cada cosa se llama por su nombre en el código.

| En una planta | En la fábrica de software | Módulo |
|---|---|---|
| **Orden de trabajo** | El ticket que pasó el triaje | 07 |
| **Plano** | La spec y la maqueta: qué se construye y cómo se ve | 02, 03 |
| **Galga** «pasa / no pasa» | La prueba de aceptación: no opina, mide | 02 |
| **Poka-yoke** (a prueba de errores) | La regla deny: el error no se puede cometer, no solo se pide no cometerlo | 01 |
| **Andón** (cualquiera para la línea al ver un defecto) | El hook `Stop`: con el check en rojo, la pieza no avanza | 04 |
| **Inspección** | El revisor con contexto nuevo y `REVIEW.md` | 05 |
| **Muestreo** según el riesgo | Cuántas personas revisan: 0, 1 o 2 según las rutas que toca | 05 |
| **Kanban** y límite de piezas en proceso | La cola y el máximo de hilos a la vez | 06, 07 |
| **Tablero de planta** | El panel con lo que entra, lo que corre y lo que espera tu firma | 07 |
| **Kaizen** (mejora continua) | El bucle externo: cada semana, una regla nueva de lo que se repitió | 08 |

Donde la metáfora no aguanta: en una planta las piezas son iguales y en software cada tarea es distinta. Por eso el taller de planos importa tanto. La línea solo es confiable si cada tarea llega con su spec y sus pruebas.

## Qué escribes (y qué ya no)

| Escribes | Ya no escribes ni lees |
|---|---|
| La spec: problema, para quién, qué es éxito, qué queda fuera | El código línea a línea (solo por muestreo y en lo de riesgo) |
| Las pruebas de aceptación, antes del código | Prompts paso a paso: el agente elige los pasos si conoce la meta y el porqué |
| El diseño del programa en las tareas grandes: tipos, firmas, árbol de archivos | «IMPORTANT» y «NEVER»: si no se puede romper, es una regla deny, un hook o un check |
| `check.sh`, las reglas deny y el hook | Descripciones del código en `CLAUDE.md`: el agente lee el código |
| `REVIEW.md`: qué es un fallo en este repo | Comentarios de estilo: eso es del linter |
| Un comentario solo cuando dice el porqué que el código no puede decir | Comentarios que repiten el código, y archivos `.md` que nadie pidió: envejecen, y el siguiente agente les cree |
| Una regla nueva cada vez que corriges lo mismo dos veces | — |

Fíjate en la columna de la izquierda: casi todo es **código o pruebas**, no prosa. Lauren Tan lo resume con su «pirámide de confianza» invertida: lo más fiable es lo que el código impide (tipos, arquitectura), después lint y pruebas, después la verificación en ejecución; la prosa (reglas y skills) es la capa más pequeña.

Hay una razón más para cuidar lo que ya está en el código. El agente aprende «cómo se hace aquí» leyendo el repo, así que un atajo que entró «solo por esta vez» funciona como un defecto en el molde: sale en cada pieza siguiente. Con una persona escribiendo, el atajo se queda en un sitio. Con una fábrica, se vuelve el patrón de la casa en una semana. Por eso la revisión de la fábrica busca sobre todo **lo que no debe repetirse**, no las comas.

![Cada copia hace más probable la siguiente: un molde con un defecto marca cada pieza, y al final las piezas defectuosas son el patrón de la casa](../assets/diagrams/molde.svg)

## Más agentes no es más fábrica

La tentación es dibujar un organigrama: un agente de producto, uno de tareas, un orquestador, uno que programa, uno que audita, uno de seguridad, uno de QA y uno que aprueba. Parece ordenado. Lo que se ha medido dice otra cosa:

| Lo que se añade | Efecto medido | Fuente |
|---|---|---|
| Un revisor que comprueba cada paso | +89 % de costo, sin mejorar la precisión | Lance Martin, Anthropic, 08-12-2026 |
| Obligar a delegar en un especialista | +55 % de costo; el principal repite la búsqueda de todos modos | ídem |
| Un segundo revisor encima del primero | Peor que afinar el primero | Addy Osmani, Anthropic, 16-11-2026 |
| Autor y revisor agentes, sin tope | Un PR pasó por más de 50 rondas en una noche | Osmani y otros, 15-10-2026 |

Y cuando de verdad hicieron falta 1,000 agentes (la formalización del último teorema de Fermat), Anthropic no les dio roles ni herramientas de mensajes: les dio Git, una base de datos y **un verificador duro** (el compilador de Lean). El líder inventó su propia coordinación y usaron un tercio de los tokens de la versión anterior.

La regla que sale de todo esto: **paralelizar es repartir tareas independientes, no partir una tarea en roles.** Una sesión por tarea, cada una con su check.

## Las dos posturas

| | A oscuras (StrongDM) | Luces encendidas (Dex Horthy) |
|---|---|---|
| ¿Leer el código? | Nunca: ni escribirlo ni revisarlo | Sí: los modelos degradan la mantenibilidad con el tiempo |
| ¿Qué demuestra que funciona? | Escenarios guardados **fuera del repo**, como un holdout, contra copias de los servicios | El humano, sobre todo **antes** del código: producto, arquitectura, diseño del programa, cortes verticales |
| Lo que tomamos | Pruebas que el agente no puede ver ni tocar | 30 minutos de diseño ahorran horas de revisión |

El taller toma lo verificable de las dos: el contrato y el holdout de la primera, y el diseño previo de la segunda. Y decide cuánto código leer **según el riesgo**, que es lo que hace el equipo de Claude Code: 0 personas para cambios de bajo riesgo con todo en verde, 1 para los normales y 2 para los de dinero, seguridad o credenciales.

## Cómo se ve un día

Por la mañana, triaje y specs: decides qué entra y escribes las pruebas de los dos o tres trabajos del día (con las páginas de la fase 11, una maqueta o un plan se revisan en minutos). A media mañana lanzas los hilos, como mucho tres, que no toquen los mismos archivos. Mientras corren, escribes la siguiente spec o aprendes una parte del código con un explicador. Por la tarde llega la evidencia: lo de bajo riesgo ya entró solo; lees lo de riesgo. Al final de la semana miras los números y conviertes en regla lo que se repitió.

Las cuatro formas de montarlo, con sus diagramas y el día animado, están en [las propuestas](../../../docs/plan-fabrica/propuestas.html).

## El proyecto: Bodega

La biblioteca de herramientas de un barrio: los socios piden prestado un taladro o una escalera por 7 días y, si se retrasan, pagan una multa (10 pesos por día, hasta 100); con 50 de deuda quedan bloqueados. Bun, TypeScript y SQLite, sin dependencias. Tiene lo que necesita una fábrica para practicar:

- **Invariantes** que se prueban con miles de entradas (una herramienta no se presta dos veces; una multa nunca es negativa).
- Una **interfaz** que se prueba de punta a punta.
- Una **ruta de alto riesgo**: `src/multas.ts` mueve dinero y bloquea personas.
- Un **backlog** de 10 tickets (`datos/tickets.md`), con un fallo real escondido.

## La ruta del taller

| # | Módulo | Qué construyes |
|---|---|---|
| 00 | El nuevo oficio (esta página) | — |
| 01 | La bodega y su entorno | `CLAUDE.md` mínimo, `check.sh`, reglas deny, skill `verify` |
| 02 | «Hecho» antes del código | Spec y pruebas de aceptación protegidas |
| 03 | Diseñar antes de delegar | Maqueta, diseño del programa y cortes verticales, como páginas |
| 04 | Una tarea sola hasta el verde | `claude -p` con hook `Stop` y la evidencia en el PR |
| 05 | Revisor nuevo y riesgo | `REVIEW.md`, tope de rondas y niveles de riesgo por ruta |
| 06 | Varias a la vez | Hilos en paralelo sin pisarse |
| 07 | La cola | Triaje y un dispatcher mínimo y determinista |
| 08 | El bucle externo | Holdout fuera del repo y un reporte semanal |
| 09 | Reto: medir dos fábricas | Una sesión por tarea contra una cadena de roles, con datos |

## Fuentes

Detalle y citas en [`docs/plan-fabrica/investigacion/01-fuentes.md`](../../../docs/plan-fabrica/investigacion/01-fuentes.md). Las principales: Lydia Hallie, «Rethinking Claude Code best practices» (16-12-2026); Addy Osmani y otros sobre revisión (15-10-2026) y verificación (16-11-2026); Mohamed Hegazy, «Our PRs doubled every 45 days» (08-12-2026); Lance Martin, «Unhobbling agent harnesses» (08-12-2026); Dan Shapiro, «The Five Levels» (23-01-2026); StrongDM, «Software Factories» (06-02-2026); Dex Horthy, «Why Software Factories Fail» (2026); Lauren Tan, «All Code Is Slop (Except Mine)» (14-11-2026); BettaTech, «Construí una Software Factory» (20-12-2026).
