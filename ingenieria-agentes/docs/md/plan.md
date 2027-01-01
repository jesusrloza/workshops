# Plan de la serie

> El primer taller ya está disponible; el resto de la serie está planeado. Investigación de partida en [`docs/plan-agentes/investigacion/`](https://github.com/jesusrloza/workshops/tree/main/docs/plan-agentes/investigacion): fuentes y prácticas (01), harness y herramientas (02), lenguajes, Rust y Bun (03), nube y costos (04), diagramas y documentación (05).

**La tesis.** Cada vez escriben más código los agentes. La persona escribe menos código y decide más: arquitectura, dependencias, qué se verifica y cómo, seguridad de memoria, rendimiento, costo, despliegue, y cómo se explica a otras personas. Al terminar la serie, un developer usa agentes para hacer software robusto, con buena arquitectura, que se puede llevar a la nube sin costos innecesarios, y **revisa pruebas y evidencias, no cada línea de código**.

**Por qué una serie.** Son tres preguntas distintas: *¿cómo trabajo con un agente sin perder el control?*, *¿qué decido yo y cómo lo hago cumplir?* y *¿cómo lo explico a mis colegas?*. Juntas serían ~25 h. Cada taller dura una semana a ritmo de trabajo (~8 h) y se puede hacer por separado.

**Criterios del ROADMAP, con dos excepciones.** Se verifica con scripts y corre en una laptop, pero **no es offline**: el harness principal usa un modelo en la nube. Lo que se pueda hacer con un modelo local (Ollama) se marca. Y el harness principal (Claude Code) es propietario: todo lo portable (`AGENTS.md`, skills, MCP, worktrees, CI) se enseña para que funcione también con OpenCode (MIT) o Codex CLI (Apache-2.0); lo propio de Claude Code (hooks, permisos, plugins) va marcado.

**Hilo conductor:** una app nueva y vistosa que crece en los tres talleres (ver candidatas abajo).

## 10a · El oficio con agentes (`ingenieria-agentes/`)

**Duración:** ~8–10 h. **Requisito:** saber programar y usar git.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos | *Vibe coding* frente a ingeniería con agentes; el agente como generalista (por qué varios agentes «especializados» suelen costar más y salir peor, y cuándo sí conviene un subagente: contexto aislado, búsqueda en paralelo); revisar pruebas, no código; dónde está la información de autoridad | — |
| 01 | El repo amigable | `AGENTS.md`/`CLAUDE.md` cortos, con los comandos exactos de prueba, lint y tipos | existe, < 100 líneas y cada comando citado sale con 0 |
| 02 | Pruebas primero | Caracterizar el comportamiento antes de pedir cambios; el agente no toca las pruebas | las pruebas pasan y `git diff --stat tests/` sale vacío |
| 03 | Una skill propia | `SKILL.md` portable (estándar abierto) con su script | frontmatter válido y la skill produce el archivo esperado |
| 04 | Hooks y permisos | Un hook que bloquea con *exit 2*; reglas *deny* para `.env` | el hook devuelve 0/2 con un JSON de ejemplo; la lectura de `.env` falla |
| 05 | MCP | Un servidor MCP mínimo que solo acepta rutas del repo; inyección de prompts y la «tríada letal» | `inspector --cli` lista la herramienta; una ruta fuera del repo da error |
| 06 | En paralelo | Varias tareas en git worktrees; `herdr` (Apache-2.0) para ver varios agentes a la vez | dos worktrees, cada rama en verde, merge sin conflictos |
| 07 | CI y modo headless | CI como red de seguridad; `claude -p --output-format json` en un pipeline | el workflow bloquea un cambio roto preparado; el JSON es válido |
| 08 | Costo por tarea resuelta | La misma tarea con dos modelos (o dos harnesses): tokens, costo y si pasa | tabla generada por script |
| 09 | Reto | Una función nueva de punta a punta: plan, pruebas, implementación por el agente, CI en verde, sin tocar pruebas | todo lo anterior |

## 10b · Decidir y hacer cumplir: arquitectura, lenguaje y costo

**Duración:** ~8–10 h. **Requisito:** 10a; Podman 01–06. Remite a Rust 9a/9b/9c sin enseñar Rust.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos | El costo y la latencia son requisitos que se escriben antes; los números de la seguridad de memoria (Android, MSRC, CISA); la ola de reescrituras y sus fallos (Bun Zig→Rust con agentes; uutils en Ubuntu) | — |
| 01 | Decisiones por escrito | ADR por decisión; C4 de contexto y contenedores | ADR con estado, contexto y consecuencias |
| 02 | Límites que se cumplen | Monolito modular; un linter de imports impide cruzar límites | el linter pasa tras la función que añade el agente |
| 03 | Dependencias | Auditoría, licencias y SBOM antes de aceptar lo que trae el agente (enlaza con la fase 1) | ninguna dependencia nueva sin licencia permitida ni CVE con arreglo |
| 04 | Medir la cola | El mismo servicio en Go y en Rust: p50, p99, p99.9; `GOGC`/`GOMEMLIMIT` (caso Discord) | el script extrae los p99 y el informe explica la diferencia |
| 05 | El compilador como barrera | Un agente porta un módulo con `forbid(unsafe_code)` y Clippy estricto; y un fallo de lógica que compila y solo la prueba detecta | compila, Clippy limpio, prueba diferencial en verde, `unwrap()` bajo un umbral |
| 06 | Elegir runtime de JS/TS | Node frente a Bun: arranque, `bun build --compile`, incompatibilidades | tabla de tiempos y decisión razonada |
| 07 | Eficiencia es dinero | CPU y RAM por petición pasadas a $/mes | el informe cuadra con la medida |
| 08 | Estimar antes de desplegar | Precios públicos de AWS guardados + `costes.py`; NAT, IPv4, egress y logs | el total coincide (±1 %) y nombra las cuatro trampas |
| 09 | Reto | El agente propone dos arquitecturas, las estima, elige con un ADR y la despliega en local (AWS Emulator o Podman) | todo lo anterior |

## 10c · Explicar y colaborar

**Duración:** ~6 h. **Requisito:** 10a. Markdown para lo que lee y compara el agente (diffs, reglas, ADR); HTML de un solo archivo para lo que leen personas; la fuente siempre en el repo.

| # | Módulo | Qué se aprende | Qué verifica `check.sh` |
|---|---|---|---|
| 00 | Conceptos | ¿Hace falta un diagrama?; C4, secuencia y estados (lo que de verdad se usa); el flujo de 8 pasos con el agente | — |
| 01 | Diagrama como código | Mermaid con `accTitle`/`accDescr`, flechas con verbo, ≤ 9 cajas | compila, tiene texto alternativo y no tiene flechas «usa» |
| 02 | Exactitud antes que estilo | Cada caja y flecha contra el código o salidas reales | tabla afirmación/evidencia sin huecos |
| 03 | Una página HTML que pasa revisión | Un solo archivo, claro y oscuro, `<figure>` con descripción | sin recursos externos, contraste (axe-core) en los dos temas, enlaces, 360 px |
| 04 | Paso a paso que no se rompe | Animación guiada con datos reales | texto dentro de su caja y cada valor en las salidas reales |
| 05 | Maquetas para decidir | 3–4 propuestas en un HTML, escenarios difíciles y un prompt exportado para el agente | la maqueta trae escenarios vacío/muchos/error y exporta el prompt |
| 06 | Reto | Explicar la arquitectura de 10b a otro equipo: C4, un paso a paso y un ADR legible | todo lo anterior |

## Relación con otros talleres

- **Rust 9c (Rust e IA):** se solapa en parte con 10a-02 y 10b-05, y no pasa nada: cada serie es independiente.
- **AWS en local (fase 7):** es el destino de despliegue de 10b-09; su plan está actualizado con la investigación de diciembre de 2026.
- **Seguridad de contenedores (fase 1):** 10b-03 reutiliza Trivy y el SBOM.

## Decisiones del usuario (17-12-2026)

1. **Nombre:** «Ingeniería con agentes».
2. **Hilo conductor:** una **app nueva y vistosa**, no `logstats`. Candidatas abajo.
3. **Harness estándar:** Claude Code. Los ejercicios que se puedan hacer con un modelo local (Ollama) se marcan como tales.
4. **Rust 9c y esta serie se pueden solapar:** son cosas distintas. Esta serie se centra en la IA; Rust entra por las mismas razones por las que muchos equipos migran a Rust.

## Candidatas a hilo conductor

Tiene que servir a los tres talleres: pruebas y agentes (10a), arquitectura, lenguaje y costo (10b) y explicarla con diagramas (10c).

| App | Por qué es vistosa | Qué hace visible en 10b |
|---|---|---|
| **Un juego multijugador pequeño en el navegador** (original, partidas de 2–8 personas) | Se juega en clase; cada cambio se ve | Un servidor con *tick* fijo: una pausa del recolector de basura se nota como un tirón en pantalla, no solo como un número p99. WebSockets, costo de salida de datos y estado en memoria |
| **Un mapa en vivo de una ciudad sintética** (repartos, sensores) | Animación continua, muchos puntos moviéndose | Muchos eventos por segundo, colas, costo por evento, la cola de latencias |
| **Un estudio de imágenes en el navegador** (filtros con WebAssembly) | Resultado visual inmediato | Rust en el navegador (como ArtCraft), sin servidor: el costo más bajo es no tener backend |
