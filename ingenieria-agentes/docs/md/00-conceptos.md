# 00 · Conceptos

> **Objetivo:** entender qué cambia cuando un agente de IA escribe la mayor parte del código, qué sigue siendo trabajo tuyo y dónde informarte sin perderte en el ruido. Sin comandos: es la base de los ejercicios.

## El oficio cambió

Durante décadas, programar fue sobre todo **escribir código**. Con los agentes de código (programas que leen tu repositorio, ejecutan comandos, editan archivos y repiten hasta que algo funciona) eso deja de ser el cuello de botella. Un agente escribe en minutos lo que antes llevaba un día.

Lo que no se abarata es **decidir**:

- qué se construye y qué no;
- cómo se sabe que funciona;
- qué arquitectura aguanta el crecimiento;
- qué dependencias entran;
- cuánto cuesta en la nube;
- cómo se explica a las personas que lo van a mantener.

Este taller va de eso. El agente escribe el código; tú decides, preparas el terreno y compruebas el resultado.

## *Vibe coding* e ingeniería con agentes

Las dos usan el mismo agente. Lo que cambia es quién se hace responsable del resultado.

| | *Vibe coding* | Ingeniería con agentes |
|---|---|---|
| Para qué | Prototipos, juguetes, explorar una idea | Software que otras personas usan y mantienen |
| Cómo sabes que funciona | «Parece que va» | Pruebas, tipos, linters y CI que dicen pasa o falla |
| Qué revisas | Nada, o el resultado a ojo | Las pruebas, las decisiones y las evidencias |
| Si algo falla | Le pides al agente que lo arregle | Arreglas el proceso que produjo el fallo: una prueba, una regla, un hook |
| Arquitectura | La que salga | Escrita (ADR) y vigilada por herramientas |

*Vibe coding* no es malo: es la forma más rápida de explorar. El problema es llevar a producción algo hecho así.

Los dos nombres vienen de Andrej Karpathy: *vibe coding* en febrero de 2025 e *ingeniería con agentes* (*agentic engineering*) un año después, para la práctica profesional ([Digit, 2026](https://www.digit.in/news/general/openai-co-founder-says-agentic-engineering-is-the-next-big-thing-in-ai-coding.html)). Simon Willison ([patrones](https://simonwillison.net/guides/agentic-engineering-patterns/)) y Addy Osmani ([artículo](https://addyosmani.com/blog/agentic-engineering/)) lo usan igual: la IA implementa y la persona responde de la arquitectura, la calidad y la corrección.

## Revisar pruebas, no código

Si un agente produce cientos de cambios al día, nadie puede leer cada línea. La revisión se mueve de sitio:

- **Antes:** decides qué debe hacer el código y lo escribes como pruebas. Las pruebas son el **contrato**.
- **Durante:** el agente implementa hasta que las pruebas, los tipos y el linter pasan. **No puede tocar las pruebas** para que pasen: eso se comprueba.
- **Después:** revisas que las pruebas cubren lo que importa, los riesgos (seguridad, datos, costo) y la decisión de diseño, no la sintaxis.

Un ejemplo extremo: Lauren Tan integró 3127 PR en un solo mes, y su equipo 10 926 con un 0,5 % de reversiones. Su método: cada PR trae evidencia (vídeo, capturas, un diagrama) y cada corrección que se repite se convierte en una regla de lint, para no volver a pedirla ([«All Code Is Slop (Except Mine)», AI Engineer, 14-11-2026](https://ai.engineer/talks/O_zcc6Xl12g-all-code-is-slop-except-mine)).

Por eso los ejercicios de esta serie no comprueban *cómo* está escrito el código: su `check.sh` mira lo que hace.

> ⚠️ Las pruebas no lo ven todo. En la reescritura de Bun (abajo), todos los fallos que encontró la revisión **compilaban bien y pasaban las pruebas** que existían. La revisión humana no desaparece: se concentra en lo que las herramientas no ven.

## Del prompt al entorno

Hasta hace poco, trabajar bien con un agente era sobre todo escribir buenos prompts y vigilarlo: decirle qué hacer, aprobar cada comando, corregirlo y revisar al final. Con modelos que trabajan solos durante horas, eso ya no escala, y Anthropic lo resume así: **las buenas prácticas pasaron del prompt al entorno** ([«Rethinking Claude Code best practices», 16-12-2026](https://claude.dev/blog/rethinking-claude-code-best-practices/)). Lo que antes hacías tú, ahora lo hace otra pieza:

| Lo que hacías tú | Lo que lo hace ahora | En este taller |
|---|---|---|
| Guiar al agente | El modelo, con un `AGENTS.md` corto y reglas con su porqué | 01 |
| Aprobar cada comando | El modo automático del harness | 04 |
| Decir que no | Reglas de permisos y el sandbox | 04 y 05 |
| Comprobar el resultado | Pruebas, hooks, CI y un revisor que no escribió el código | 02, 04, 07 y 09 |
| Lanzar las sesiones | Tú, o una sesión que reparte el trabajo | 06 |

La diferencia se ve mejor con una sesión. Esta es real: Haiku arregla una prueba que falla en el juego de la serie, en 9 turnos. Primero, contada como iría con el modo por defecto, que pide permiso para cada comando y cada edición:

![La misma sesión con el modo por defecto: la persona aprueba siete de las ocho acciones](../assets/diagrams/sesion-antes.svg)

Y así fue, en modo automático:

![La misma sesión en modo automático: nadie pregunta y llega a la meta](../assets/diagrams/sesion-ahora.svg)

Las mismas ocho acciones. En la primera estuviste ahí siete veces, y a la tercera ya no lees lo que apruebas. En la segunda nadie te interrumpe, y lo que de verdad no debe pasar lo paran piezas que no preguntan: lo ves en el paso 7 del 07, donde una regla y un hook frenan al agente en otra sesión real.

Lauren Tan llega a lo mismo desde la práctica: «la habilidad más importante es la verificación», darle al agente manos y ojos para que vea el resultado de su trabajo, y «el nuevo trabajo del ingeniero es el entorno»: convenciones y reglas que hacen difícil escribir mal código ([sesión con Matt Pocock, 10-2026](https://www.youtube.com/watch?v=6hxp0SpGxz8)).

## Un agente generalista, no un equipo de especialistas

Es tentador montar «un agente de frontend, otro de backend, otro de pruebas», como un equipo de personas. Con los modelos actuales suele salir peor y más caro:

- cada agente empieza sin el contexto de los demás y lo vuelve a leer (más tokens);
- las decisiones que cruzan capas (un cambio en la API y en la pantalla) se pierden entre agentes;
- coordinar agentes es otro sistema que mantener.

Un solo agente capaz, con buen contexto, resuelve mejor la mayoría de tareas. Los **subagentes** sí tienen sentido en casos concretos:

- búsquedas en paralelo que no se pisan;
- tareas que ensuciarían el contexto principal (leer muchos archivos para traer solo la conclusión);
- trabajo independiente en ramas separadas (git worktrees, ejercicio 06).

Lo dice la propia Anthropic: «evita roles fijos de subagentes (por ejemplo, roles que copian tu organigrama)». En una de sus pruebas, obligar al agente a delegar en un especialista subió el costo un ~55 % ([«Unhobbling agent harnesses»](https://claude.dev/blog/unhobbling-agent-harnesses/); también [cuándo plegar los subagentes en el agente principal](https://claude.com/resources/articles/building-agents-when-to-fold-subagents-into-your-main-agent-loop)). OpenAI recomienda lo mismo: sacar el máximo de un solo agente antes de repartir ([guía práctica, PDF](https://cdn.openai.com/business-guides-and-resources/a-practical-guide-to-building-agents.pdf)). Los casos donde sí convienen están en la [documentación de subagentes de Claude Code](https://code.claude.com/docs/en/sub-agents).

## El harness y las piezas portables

El **harness** es el programa que conecta el modelo con tu máquina: lee archivos, ejecuta comandos, pide permisos. Claude Code, OpenCode, Codex CLI, Cursor o goose son harnesses. Con el mismo modelo, cambiar de harness mueve el costo un 10–30 %; cambiar de modelo, hasta 55 veces ([OpenRouter, 4-12-2026](https://openrouter.ai/blog/insights/ai-coding-agents)).

Algunas piezas son **estándares abiertos** y sirven en casi cualquier harness. Esas son las que más rinden aprender:

| Pieza | Qué es | Estándar |
|---|---|---|
| `AGENTS.md` | Un «README para agentes»: cómo se prueba, se compila y se revisa el repo | [agents.md](https://agents.md), en la Agentic AI Foundation (Linux Foundation) desde el 9-12-2025 |
| Skills (`SKILL.md`) | Una carpeta con instrucciones y scripts que el agente carga solo cuando hacen falta | [agentskills.io](https://agentskills.io), creado por Anthropic y publicado como estándar abierto |
| MCP | Un protocolo para dar al agente herramientas y datos externos | [Model Context Protocol](https://modelcontextprotocol.io), también en la Agentic AI Foundation |

Otras piezas son propias de cada harness: en Claude Code, los **hooks** (programas que se ejecutan antes o después de cada acción y pueden bloquearla), los permisos y los plugins. En los ejercicios van marcados.

Para ver varios agentes trabajando a la vez sin perderte, hay herramientas como [herdr](https://github.com/ogulcancelik/herdr) (Apache-2.0): una terminal con paneles persistentes, un agente en cada uno.

## Por qué ayuda un compilador estricto

Un agente se equivoca como cualquiera, pero a más velocidad. Cuanto antes y más claro sea el aviso, mejor:

- **Tipos, compilador y linter** avisan en segundos, sin ejecutar nada. Son el revisor más barato.
- **La seguridad de memoria** elimina una clase entera de fallos graves. En Microsoft y en Chromium, ~70 % de las vulnerabilidades graves eran de memoria ([MSRC, 2019](https://www.microsoft.com/en-us/msrc/blog/2019/07/a-proactive-approach-to-more-secure-code)). En Android bajaron de más del 70 % a menos del 20 % en 2025, escribiendo solo el código **nuevo** en Rust ([Google, 2025](https://blog.google/security/rust-in-android-move-fast-fix-things/)).

El caso más claro de 2026 es **Bun**, el runtime de JavaScript que compró Anthropic ([anuncio](https://www.anthropic.com/news/anthropic-acquires-bun-as-claude-code-reaches-usd1b-milestone)). En mayo pasó de Zig a Rust en 11 días con agentes de Claude: unas 535 000 líneas, ~165 000 USD en tokens y sin saltar ni borrar ninguna de sus ~60 000 pruebas ([*Rewriting Bun in Rust*](https://bun.sh/blog/bun-in-rust)). Los ~16 000 errores de compilación hicieron de lista de tareas para los agentes. La frase que resume el método: *los errores del compilador son mejor guía que una guía de estilo*. Y el contrapeso: los fallos que encontró la revisión compilaban. El creador de Zig tiene [su propia lectura](https://andrewkelley.me/post/my-thoughts-bun-rust-rewrite.html), que merece leerse.

Otro ejemplo hecho casi entero con agentes es [ArtCraft](https://github.com/storytold/artcraft): una suite de apps creativas de código abierto, las nuevas en Rust puro. Está en alfa: rápido no siempre es terminado.

La serie no enseña Rust (para eso está [Fundamentos de Rust](../../../rust/docs/index.html)); enseña a **elegir** el lenguaje y a usar el compilador como barrera.

## El costo es un requisito

Lo que hace el agente cuesta dos veces: los tokens al escribirlo y la nube al ejecutarlo. Los dos se deciden antes de construir:

- **Eficiencia es dinero.** Grab pasó un servicio de Go a Rust y bajó de 20 a 4,5 núcleos con la misma carga ([Grab, 2025](https://engineering.grab.com/counter-service-how-we-rewrote-it-in-rust)). Discord cambió de Go a Rust por las pausas del recolector de basura, que daban picos de latencia cada pocos minutos ([Discord, 2020](https://discord.com/blog/why-discord-is-switching-from-go-to-rust)).
- **Hay costos que sorprenden:** la salida de datos a internet, el NAT Gateway, las IPv4 públicas y los logs sin retención. Un agente que diseña infraestructura debe nombrarlos siempre.
- **La forma de la carga decide** qué es barato: intermitente, funciones; continua, un contenedor o una VM; grande y estable, un servidor propio.

Esto es el centro del segundo taller de la serie.

## Explicar también es el trabajo

Si escribes menos código, comunicas más: decisiones, arquitectura, cambios. Dos ideas guían el tercer taller:

- **Markdown para lo que lee el agente** (reglas, ADR, notas: se compara con `diff` y se busca con `grep`) y **HTML de un solo archivo para lo que leen personas**: se abre en cualquier navegador, se comparte como un adjunto y admite diagramas, colores y pasos interactivos ([argumento a favor, blog de Claude](https://claude.com/blog/using-claude-code-the-unreasonable-effectiveness-of-html)). La fuente siempre queda en el repo.
- **Un diagrama responde a una sola pregunta.** Se empieza en texto (Mermaid), se comprueba contra la realidad y solo al final se le da estilo e interactividad. Los estándares de la industria son pocos: [C4](https://c4model.com/) para arquitectura, diagramas de secuencia y de estados, y [ADR](https://adr.github.io/) para las decisiones.

## Dónde informarse

Sobre agentes se publica muchísimo, y casi todo envejece en meses. Un criterio sencillo:

1. **Fuente primaria:** lo que publican las empresas que hacen los modelos y los harnesses (Anthropic, OpenAI, Google, xAI) y los mantenedores de los proyectos. Dicen cómo funciona de verdad y qué recomiendan con datos propios.
2. **Casos con números:** equipos que cuentan una migración o un ahorro con cifras (Bun, Grab, Discord, Android).
3. **Opinión:** útil para ideas, pero se contrasta con 1 y 2.

Para empezar, en este orden:

| Lectura | De quién | Para qué |
|---|---|---|
| [Building effective agents](https://www.anthropic.com/engineering/building-effective-agents) | Anthropic | Qué es un agente y por qué empezar por lo más simple |
| [Best practices for Claude Code](https://code.claude.com/docs/en/best-practices) | Anthropic | El ciclo explorar → planear → implementar → verificar |
| [Effective context engineering](https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents) | Anthropic | Qué meter en el contexto y qué no |
| [Equipping agents with Agent Skills](https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills) | Anthropic | Skills: conocimiento que se carga solo cuando hace falta |
| [Writing tools for agents](https://www.anthropic.com/engineering/writing-tools-for-agents) | Anthropic | Cómo diseñar herramientas (y servidores MCP) que un agente usa bien |
| [Effective harnesses for long-running agents](https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents) | Anthropic | Trabajo de horas: progreso, pruebas y traspasos |
| [Harness engineering](https://openai.com/index/harness-engineering/) | OpenAI | Un equipo que no escribe código a mano: el repo como sistema para agentes |
| [Codex best practices](https://developers.openai.com/codex/learn/best-practices) | OpenAI | Lo mismo, visto desde otro harness |
| [Rethinking Claude Code best practices](https://claude.dev/blog/rethinking-claude-code-best-practices/) | Anthropic | Del prompt al entorno: modo automático, permisos, sandbox, checks y CI (diciembre de 2026) |
| [Sesión con Matt Pocock](https://www.youtube.com/watch?v=6hxp0SpGxz8) y [charla sobre Grokbot](https://www.youtube.com/watch?v=Cmoh-yR-usA) | Lauren Tan | Verificación, el entorno como trabajo, muestrear en vez de revisarlo todo |

La bibliografía completa, con más de 40 fuentes anotadas, está en la [investigación de la serie](https://github.com/jesusrloza/workshops/tree/main/docs/plan-agentes/investigacion).

## La serie

| Taller | Pregunta | Estado |
|---|---|---|
| **10a · El oficio con agentes** (este) | ¿Cómo trabajo con un agente sin perder el control? | En diseño |
| 10b · Decidir y hacer cumplir | ¿Qué arquitectura, lenguaje y costo, y cómo lo vigilo? | En diseño |
| 10c · Explicar y colaborar | ¿Cómo se lo cuento a mis colegas? | En diseño |

El temario completo, en el [plan de la serie](plan.md).
