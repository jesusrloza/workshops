# 01 · Fuentes de autoridad y buenas prácticas para trabajar con agentes de código

> Investigación para el plan del curso de *agentic engineering*. Fecha: 17-12-2026.
> Todos los enlaces se abrieron en esta fecha, salvo los que se indican en «Dudas».
> **Primaria** = la propia empresa o el propio autor. **Secundaria** = prensa, blogs o resúmenes de terceros.

## Resumen (10 líneas)

1. Lo que más se repite en todas las fuentes es **dar al agente una comprobación que pueda ejecutar**: pruebas, build, linter o una captura de pantalla. Sin eso, la persona se convierte en la batería de pruebas.
2. Anthropic (dic-2026) ya llama **antipatrón** a los subagentes con roles fijos («frontend», «backend», el organigrama): suben el costo (+55 % en su benchmark) y no mejoran el resultado.
3. Matiz: los subagentes **siguen sirviendo** para trabajo en paralelo, para sacar salidas ruidosas del contexto y para tener un revisor que no vio cómo se escribió el código.
4. Un estudio de arXiv (oct-2026) mide lo mismo: con subagentes concurrentes, Claude Code bajó del 83 % al 59 % en SWE-bench Verified y el uso de tokens subió entre 1,4 y 3,3 veces.
5. **Contexto como recurso finito**: el mínimo de tokens con mucha señal; divulgación progresiva (skills, búsqueda de herramientas) en vez de prompts gigantes.
6. **Archivo de instrucciones corto** (CLAUDE.md / AGENTS.md): un mapa, no un manual. Solo lo que el agente no puede leer en el repo.
7. **Las reglas que no admiten excepciones van en código** (hooks, permisos, linters), no en mayúsculas dentro del prompt.
8. **Revisar evidencia, no solo diffs**: Lauren Tan (unos 3000 PR suyos al mes) dirige la revisión a vídeos, capturas y diagramas, y convierte cada corrección repetida en una regla de lint.
9. *Agentic engineering* (Karpathy, feb-2026) es el nombre de la práctica profesional. El *vibe coding* (Karpathy, feb-2025) es prototipo sin revisar.
10. Los cursos oficiales duran entre 1 y 2,5 h (Anthropic, DeepLearning.AI) o 5 días (Google/Kaggle). Ninguno enseña a construir el «arnés» de verificación de un proyecto real: ese es nuestro hueco.

## Bibliografía anotada

### A. Anthropic: fundamentos de agentes

**Building effective agents.** Erik Schluntz y Barry Zhang, Anthropic, 19-12-2024. <https://www.anthropic.com/engineering/building-effective-agents> · Primaria.
Distingue *workflows* (rutas fijas en código) de *agentes* (el modelo decide). La regla es empezar por lo más simple y subir la complejidad solo si mejora algo que se pueda medir. Introduce la idea de interfaz agente-computadora (ACI): las herramientas se diseñan como una interfaz de usuario. → Lección 1 (qué es un agente) y lección 6 (herramientas).

**Effective context engineering for AI agents.** Anthropic (ingeniería), 29-09-2025. <https://www.anthropic.com/engineering/effective-context-engineering-for-ai-agents> · Primaria.
Habla de *context rot* y de un «presupuesto de atención»: buscar «el conjunto más pequeño de tokens con mucha señal». Presenta tres técnicas: compactación, notas estructuradas y subagentes que devuelven resúmenes de 1000 a 2000 tokens. → Lección 3 (contexto).

**How we built our multi-agent research system.** Anthropic, 13-06-2025. <https://www.anthropic.com/engineering/multi-agent-research-system> · Primaria.
Según sus datos, un agente gasta unas 4 veces más tokens que un chat y un sistema multiagente unas 15 veces más. Dice expresamente que «la mayoría de las tareas de programación tienen menos partes realmente paralelizables que la investigación». → Lección 7 (cuándo paralelizar).

**Writing effective tools for agents — with agents.** Anthropic, 11-09-2025. <https://www.anthropic.com/engineering/writing-tools-for-agents> · Primaria.
Crea las herramientas a partir de evaluaciones con tareas reales, les pone espacios de nombres y hace que sus respuestas gasten pocos tokens. → Lección 6.

**Equipping agents for the real world with Agent Skills.** Anthropic, 16-10-2025. <https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills> · Primaria. Estándar abierto: <https://agentskills.io/> · Primaria.
Una skill es una carpeta con un `SKILL.md`. Al inicio solo se cargan su nombre y su descripción (divulgación progresiva). → Lección 5 (skills).

**Introducing the Model Context Protocol.** Anthropic, 25-11-2024. <https://www.anthropic.com/news/model-context-protocol> · Primaria. **Donating MCP to the Agentic AI Foundation**, 09-12-2025. <https://www.anthropic.com/news/donating-the-model-context-protocol-and-establishing-of-the-agentic-ai-foundation> · Primaria. **Code execution with MCP**, 04-11-2025. <https://www.anthropic.com/engineering/code-execution-with-mcp> · Primaria.
MCP es el estándar para conectar agentes con sistemas externos, y desde dic-2025 lo gestiona una fundación. Ojo: las definiciones de herramientas pueden ocupar más de 50 000 tokens. → Lección 6.

**Effective harnesses for long-running agents.** Anthropic, 26-11-2025. <https://www.anthropic.com/engineering/effective-harnesses-for-long-running-agents> · Primaria.
Usa un agente inicializador (`init.sh`, `claude-progress.txt`, primer commit) y un agente que avanza **una función por sesión**. Parte de una lista de más de 200 funciones, todas marcadas al principio como «failing». Cada sesión deja el repo en «estado limpio». → Lección 8 (sesiones largas). Es casi el mismo método que ya usa este repo (NOW.md, commits por bloque).

### B. Anthropic: 2026

**Best practices for Claude Code** (documentación, vigente en dic-2026). <https://code.claude.com/docs/en/best-practices> · Primaria.
Es la fuente más útil para el curso. Tiene cuatro ejes: decirle a Claude lo que no puede ver, darle una comprobación que ejecutar, imponer en el arnés las reglas sin excepción y ajustar los valores por defecto. Incluye la tabla «What you can stop doing»: ya no hacen falta las MAYÚSCULAS, el «think hard» ni los subagentes «para proteger el contexto», y delegar en un subagente «no hace la respuesta mejor». → Lecciones 2, 3, 4 y 7.

**Subagents** (documentación). <https://code.claude.com/docs/en/sub-agents> · Primaria.
Un subagente tiene su propio contexto, su propio prompt y sus propias herramientas. Se usa cuando una tarea secundaria inundaría la conversación principal. → Lección 7.

**Building a C compiler with parallel Claudes.** Nicholas Carlini, Anthropic, 05-02-2026. <https://www.anthropic.com/engineering/building-c-compiler> · Primaria.
16 agentes, unas 2000 sesiones y 20 000 USD dieron un compilador de 100 000 líneas que compila Linux. Lección clave: «el verificador tiene que ser casi perfecto, si no, Claude resuelve el problema equivocado». Pide pruebas que impriman poco, que marquen los fallos con `ERROR` y que tengan un modo `--fast`. Usa GCC como oráculo. → Lección 4 (verificación) y lección 9 (paralelo).

**Demystifying evals for AI agents.** Anthropic, 09-01-2026. <https://www.anthropic.com/engineering/demystifying-evals-for-ai-agents> · Primaria. → Lección 10 (evaluar tu propio flujo).

**Harness design for long-running apps.** Prithvi Rajasekaran, Anthropic, 24-03-2026. <https://www.anthropic.com/engineering/harness-design-long-running-apps> · Primaria.
Un agente que evalúa su propio trabajo tiende a elogiarlo, así que propone separar al generador del evaluador (con Playwright). Este es el caso en que sí conviene «otro agente». → Lección 4.

**How we built Claude Code auto mode.** Anthropic, 25-03-2026. <https://www.anthropic.com/engineering/claude-code-auto-mode> · Primaria. Trata la «fatiga de aprobación» y la elección entre sandbox y permisos. → Lección 2 (seguridad y permisos).

**Scaling Managed Agents with stable interfaces.** Anthropic, 08-04-2026. <https://www.anthropic.com/engineering/managed-agents> · Primaria.
«Los arneses codifican supuestos sobre lo que Claude no puede hacer», y esos supuestos caducan con cada modelo. Ejemplo: los reinicios de contexto que necesitaba Sonnet 4.5 sobraban con Opus 4.5. → Lección 11 (revisar el arnés).

**Redesigning source control at Anthropic.** Anthropic, 13-10-2026. <https://www.anthropic.com/engineering/redesigning-source-control> · Primaria.
Pasaron de unos 2500 cambios integrados al día (may-2026) a más de 30 000 (sep-2026). Escribir código ya no es el cuello de botella: lo son el control de versiones, el build y la CI. → Motivación del curso.

**How AI agents shape experts' judgment calls.** Anthropic, 27-10-2026. <https://www.anthropic.com/research/agents-judgment-calls> · Primaria.
50 analistas trabajaron con Claude Code y siguieron la inclinación del agente el 86 % de las veces. El 77 % usó sus argumentos, pero solo el 15 % lo reconoció. → Lección 12 (juicio humano y sesgo de automatización).

**Building agents: When to fold subagents into your main agent loop.** Diane Sarkis, Anthropic (claude.com), 22-10-2026. <https://claude.com/resources/articles/building-agents-when-to-fold-subagents-into-your-main-agent-loop> · Primaria.
En varias implantaciones empresariales, un solo agente con skills «frecuentemente superó» tanto al prompt único como al diseño con subagentes, con menos costo y menos latencia. Advierte de la arquitectura que copia el organigrama (ley de Conway). Plan de migración: primero evaluaciones, después fusionar los subagentes de uno en uno. → Lección 7.

**Unhobbling agent harnesses.** Lance Martin, Anthropic (claude.dev), 08-12-2026. <https://claude.dev/blog/unhobbling-agent-harnesses/> · Primaria.
Repasa los antipatrones de arnés con modelos frontera. Es la fuente que cita midudev (ver C). → Lecciones 7 y 11.

**Using Claude Code: The unreasonable effectiveness of HTML.** Thariq Shihipar, Anthropic (claude.com), 20-05-2026. <https://claude.com/blog/using-claude-code-the-unreasonable-effectiveness-of-html> · Primaria (opinión personal, según el propio artículo).
Pedir planes, revisiones de PR e informes en HTML (diff anotado, diagramas, editores desechables con un botón «copiar como prompt») porque nadie lee un Markdown de más de 100 líneas. → Lección 9 (revisar a escala).

### C. La afirmación «agentes especializados = error»

Lo que dice **exactamente** Anthropic, en *Unhobbling agent harnesses* (primaria):

- «Con modelos anteriores, los arneses añadían estructura que repartía el contexto entre roles de subagente predefinidos e imponía decisiones de delegación.» Hoy, «Claude delega en subagentes sin que se lo pidan».
- «En varias implantaciones empresariales, un solo agente que usa skills para gestionar su contexto superó a menudo a un equipo predefinido de subagentes especialistas.»
- Datos de su benchmark de soporte: **obligar** a delegar la búsqueda de datos en un especialista (en lugar de solo ofrecerlo) subió el costo por ticket un **~55 %**, porque Claude volvía a buscar lo mismo. Un revisor en cada llamada de herramienta: **+89 %** de costo sin ganar precisión. Un ritual de «vuelve a verificar»: **+23 %**.
- Recomendación literal: «Avoid fixed sub-agent roles (e.g., roles that mirror your org chart)».

**Matices** (de la misma familia de fuentes):

- La documentación de Claude Code dice que los subagentes compensan en cuatro casos: trabajo independiente en paralelo, sacar del contexto salidas largas, tener un revisor que no vio cómo se escribió el código y dar menos herramientas (por ejemplo, un revisor de solo lectura). Su costo son tokens y, a veces, tiempo, porque un subagente nuevo tiene que volver a reunir el contexto.
- El artículo de Sarkis da tres criterios para conservar un subagente: degradación medible por contexto inflado, tareas paralelas con contexto desechable, o herramientas e instrucciones que chocan entre sí. Si se usan, hay que **dividir por contexto, no por tipo de problema**: dividir por tipo provoca un «teléfono descompuesto».
- El artículo sobre el compilador de C sí usa agentes especializados (documentación, calidad), pero sobre una tarea enorme y paralelizable, y con un verificador muy fuerte.
- *Effective harnesses* (nov-2025) lo dejaba abierto: «no está claro si un agente generalista rinde mejor que una arquitectura multiagente».

**midudev** (Miguel Ángel Durán), post en X del 10-12-2026: <https://x.com/midudev/status/2131113506233622670> · Secundaria (divulgador).
Texto: «crear subagentes con roles especializados y predefinidos es una mala práctica si usas modelos frontera. Duplica trabajo, fragmenta contexto, aumenta costes y añade complejidad innecesaria». Enlaza a *Unhobbling agent harnesses*. Su resumen es fiel en lo de los «roles predefinidos». Si se le quita el adjetivo, puede leerse como «los subagentes son malos», y eso no es lo que dice Anthropic.

**Evidencia externa:** Li, Li, Jiang y Lou, *When Sub-Agents Work in Parallel: The Promises and Pitfalls of Dynamic Concurrency in Long-Horizon Coding Tasks*, arXiv 2610.10263, 07-10-2026. <https://arxiv.org/abs/2610.10263> · Primaria (académica, sin revisión por pares).
En SWE-bench Verified: Claude Code pasa del 83 % al 59 % con subagentes concurrentes, Kimi Code del 77 % al 59 % y Codex se queda en 71 %. Los tokens se multiplican entre 1,41 y 3,31, y las ejecuciones fueron más lentas en 14 de 15 combinaciones. La concurrencia ayudó en las tareas más largas (LoopsBench) y resolvió algunas tareas únicas.

**Resúmenes de terceros:** Codely, «¿Hay que dejar de utilizar subagentes?», 29-10-2026. <https://codely.com/newsletter/anthropic-recomienda-quitar-subagentes> · Secundaria. También Café con Codely, 30-10-2026. <https://codely.com/en/cafe/subagentes-pfkf> · Secundaria. Ojo: atribuye a Anthropic «la mitad de tokens al doble de velocidad». La fuente primaria solo dice que un cliente vio una ejecución «aproximadamente 2 veces más rápida».

### D. OpenAI

**Harness engineering: leveraging Codex in an agent-first world.** Ryan Lopopolo, OpenAI, 11-02-2026. <https://openai.com/index/harness-engineering/> · Primaria.
Cero líneas escritas a mano, unos 1500 PR y alrededor de un millón de líneas en cinco meses. Lecciones: AGENTS.md como **mapa**, el repo como fuente de verdad (`docs/`), la arquitectura impuesta con linters cuyos mensajes explican cómo arreglar el fallo, y agentes de limpieza continua («recolección de basura» de deuda técnica). → Lecciones 2 y 9.

**Codex best practices** (documentación). <https://developers.openai.com/codex/learn/best-practices> · Primaria.
Pide definir siempre «Done when», usar el modo plan para tareas difíciles y mantener un AGENTS.md corto. Si el agente repite un error, se añade una regla. → Lección 2.

**A practical guide to building agents.** OpenAI, PDF de 34 páginas, abr-2025. <https://cdn.openai.com/business-guides-and-resources/a-practical-guide-to-building-agents.pdf> · Primaria.
«Nuestra recomendación general es maximizar primero las capacidades de un solo agente». Solo se divide cuando la lógica es demasiado compleja o hay demasiadas herramientas parecidas. Coincide con Anthropic. → Lección 7.

### E. Google y xAI

**Google / Kaggle, «Inside our 353,000-person vibe coding course».** Nawalgaria y Flynn, blog de Google, 03-08-2026. <https://blog.google/innovation-and-ai/technology/developers-tools/ai-agents-intensive-recap-2026/> · Primaria.
Curso de 5 días con *whitepapers*, codelabs y proyecto final. Se enfoca en construir agentes, no en programar con ellos. Sirve para calibrar la duración.

**xAI:** no encontré una guía oficial de buenas prácticas. Solo está la página del producto Grok Build (<https://x.ai/cli>, que no abrí) y guías de la comunidad. Sin valor como autoridad para el curso.

### F. *Agentic engineering* frente a *vibe coding*

- **Origen de «vibe coding»:** Karpathy, X, feb-2025 (<https://twitter.com/karpathy/status/1886192184808149383>, citado por Willison; X no dejó abrirlo). Es programar con un LLM «olvidando que el código existe».
- **«Agentic engineering»:** Karpathy, post en X, feb-2026 (en el primer aniversario del término). Lo recoge Digit.in, 09-02-2026: <https://www.digit.in/news/general/openai-co-founder-says-agentic-engineering-is-the-next-big-thing-in-ai-coding.html> · Secundaria. Citas: «my current favorite is 'agentic engineering'», porque «there is an art & science and expertise to it».
- **Addy Osmani, «Agentic Engineering»**, 04-02-2026. <https://addyosmani.com/blog/agentic-engineering/> · Secundaria (blog personal). «La IA implementa; la persona es dueña de la arquitectura, la calidad y la corrección». Primero un plan, revisión como en un PR y pruebas para que el agente no declare «hecho» con código roto.
- **Simon Willison, *Agentic Engineering Patterns*** (guía viva, desde 23-02-2026). <https://simonwillison.net/guides/agentic-engineering-patterns/> · Secundaria muy citada. Define la práctica como «desarrollar software con la ayuda de agentes de código». Pide reservar *vibe coding* para código de calidad de prototipo sin revisar. Tiene capítulos de Red/green TDD, «First run the tests» y subagentes. → Lección 1 y como lectura de todo el curso.

### G. «Revisar pruebas, no código»: los dos vídeos

**«All Code Is Slop (Except Mine)».** Lauren Tan (poteto), SpaceXSI, canal AI Engineer, 14-11-2026, 17:31 min. <https://youtu.be/O_zcc6Xl12g> · Primaria (charla). Transcripción por capítulos: <https://ai.engineer/talks/O_zcc6Xl12g-all-code-is-slop-except-mine>.
- Dato: ella sola pasó de 68 PR (marzo) a **3127 PR en octubre**. El equipo de Grok Bot llegó a **10 926 PR en un mes**, con un 0,5 % de reversiones.
- Tesis: la «pirámide de confianza» invertida. Primero la arquitectura y las APIs que impiden el error, luego lint, tipos y pruebas, luego la verificación en ejecución y formal (TLA+, Lean). La **prosa** (reglas y skills) es la capa más pequeña, y la revisión humana es la punta.
- La revisión de código se centra en **evidencia**: vídeos, capturas, diagramas de estados. Un «mapa de funciones» y una CLI le permiten al agente manejar la app y guardar `proof.png`.
- Cada corrección repetida se convierte en una regla de lint (pasaron de 7 a 167). Prohibieron el 99 % de los comentarios, porque los agentes copian los apaños como si fueran patrones. Gran parte de los tokens se va en verificar; cita a otra ingeniera que dedica el 70 %.
- Orden recomendado antes de automatizar: lint → limpiar ejemplos malos → verificación. Si no, «más copias del bucle multiplican los arreglos».
- Ojo: el encargo decía «~3000 PR al mes». Es correcto para ella sola. El título del vídeo y su descripción hablan de los 11 000 del equipo.

**«La irrazonable eficacia del HTML: por qué el equipo de Claude Code ya casi no usa Markdown».** Canal Articulator ES, 03-11-2026, 12:11 min. <https://youtu.be/MBWwn15rmXU> · Secundaria (adaptación en español, con voz clonada según su descripción) del artículo de Thariq Shihipar (apartado B).
- Tesis: pedir al agente sus resultados (especificaciones, revisión de código, prototipos, informes, editores a medida) en HTML. Así son más densos, más visuales y más fáciles de compartir, y tienen un botón para volver al bucle («copiar como prompt»).
- Relación con «revisar pruebas»: la persona revisa un artefacto rico (diff anotado por gravedad, diagrama de flujo) en vez de texto plano.

### H. Cursos existentes (para calibrar)

| Curso | Quién | Duración | Temario | Fuente |
|---|---|---|---|---|
| Claude Code 101 | Anthropic Academy | no indicada | qué es un agente, explore→plan→code→commit, CLAUDE.md, subagentes, hooks | <https://anthropic.skilljar.com/claude-code-101> (primaria) |
| Claude Code in Action | Anthropic Academy | ~1 h (Coursera: 5 módulos, unos 52 min) | Steer the Work, Configure Claude, Automate Repeat Work, Verify and Share | <https://anthropic.skilljar.com/claude-code-in-action>, <https://www.coursera.org/learn/claude-code-in-action> |
| Introduction to subagents / agent skills | Anthropic Academy | no indicada | subagentes y skills | <https://anthropic.skilljar.com/> |
| Claude Code: A Highly Agentic Coding Assistant | DeepLearning.AI + Anthropic (Elie Schoppik) | 2 h, 10 vídeos, actualizado 17-08-2026 | entender el código, añadir funciones, pruebas y depuración, varias funciones a la vez, GitHub y hooks, Figma | <https://www.deeplearning.ai/courses/claude-code-a-highly-agentic-coding-assistant> |
| Agent Skills with Anthropic | DeepLearning.AI (Schoppik) | 2 h 19 min, actualizado 17-07-2026 | por qué skills, skills frente a MCP y subagentes, crear skills, API, Code, SDK | <https://www.deeplearning.ai/courses/agent-skills-with-anthropic> |
| AI Agents: Intensive Vibe Coding | Google + Kaggle | 5 días | ciclo completo de agentes en la nube | blog de Google (E) |

Conclusión: los cursos oficiales son **cortos (1–2,5 h) y centrados en la herramienta**. Ninguno tiene ejercicios con un check automático ni trabaja sobre un repo con deuda. Un curso de unas 10–14 h con ejercicios verificables (el formato de este repo: unos 12 h en Seguridad de redes) llenaría ese hueco sin solaparse.

## Qué debería enseñar el curso

Cada lección termina con un ejercicio **comprobable por script** (`check.sh` con salida PASS/FAIL), igual que los talleres actuales.

1. **Agente, workflow y vibe coding.** Definiciones (Anthropic, Karpathy, Willison). *Ejercicio:* clasificar 6 casos y justificar cada uno. El check valida las respuestas contra una clave.
2. **El archivo de instrucciones mínimo.** CLAUDE.md / AGENTS.md como mapa: comandos, trampas y «done when». *Ejercicio:* reducir un CLAUDE.md inflado de 300 líneas a menos de 40 sin perder lo que el repo no dice. El check comprueba la longitud y la presencia del comando de pruebas, y el agente tiene que pasar las pruebas en una sesión nueva.
3. **Contexto como presupuesto.** Divulgación progresiva, `/clear` entre tareas, notas fuera del contexto (tipo `NOW.md`). *Ejercicio:* retomar una tarea a medias solo con `progress.md` y `git log`. El check mira que el siguiente commit cierre una función de la lista.
4. **Darle una comprobación que ejecutar.** Pruebas como contrato, red/green TDD, *Stop hook* que exige pruebas en verde y pedir evidencia (comando y salida). *Ejercicio:* arreglar un bug con un hook que bloquea el cierre si `pytest` falla. El check verifica que el hook existe y que la prueba nueva primero fallaba.
5. **Skills.** Convertir un procedimiento repetido en una skill. *Ejercicio:* skill «release notes» que se dispara por su descripción. El check verifica el frontmatter y que una ejecución sin intervención genera el archivo esperado.
6. **Herramientas y MCP.** Diseñar una herramienta con pocas respuestas, mensajes de error que dicen cómo arreglar el problema y nombres claros. *Ejercicio:* un servidor MCP pequeño y una evaluación de 10 tareas. El check pide al menos 8/10.
7. **Un agente o varios.** Contenido de la sección C: no usar roles fijos y usar subagentes solo para paralelo, para ruido y para revisión independiente. *Ejercicio:* resolver la misma tarea con «equipo frontend/backend» y con un solo agente, y comparar tokens (`/usage`), tiempo y pruebas. El check exige una tabla con las tres métricas y una conclusión que salga de los datos.
8. **Sesiones largas.** Inicializador, lista de funciones en «failing», una función por sesión y estado limpio. *Ejercicio:* 5 funciones en 3 sesiones. El check cuenta las funciones en verde y confirma que no hay commits rotos (`git bisect run`).
9. **Revisar a escala: evidencia, no diffs.** La pirámide de Tan, convertir correcciones en reglas de lint, pedir capturas o vídeo y revisar en HTML (Thariq). *Ejercicio:* una regla de lint personalizada que impide un error típico del agente y un script que guarda `proof.png` de la función. El check ejecuta el linter sobre un caso malo (debe fallar) y comprueba que la captura existe.
10. **Evaluar tu propio flujo.** 10 casos dorados y repetir cada uno dos veces (Sarkis). *Ejercicio:* medir si quitar una regla del CLAUDE.md cambia el resultado.
11. **Desaprender.** Arneses que caducan: MAYÚSCULAS, «think hard», rituales de verificación, presupuestos ocultos. *Ejercicio:* auditar un prompt con antipatrones y reescribirlo. El check busca con grep los antipatrones y vuelve a pasar las pruebas.
12. **Permisos, seguridad y juicio humano.** Sandbox, reglas *deny* y auto mode. Sesgo de automatización (el 86 % del estudio de Anthropic). *Ejercicio:* una regla que impide leer `.env`, comprobada con un intento real que debe fallar. Escribir la decisión propia antes de preguntar al agente.
13. **Reto final.** Repo con deuda y bugs. Se entrega un PR con pruebas, evidencia (capturas o log), un CLAUDE.md mínimo y un informe de costo.

Duración propuesta: 12–14 h en 13 ejercicios. Lecciones 7 y 9 son el diferencial frente a los cursos oficiales.

## Dudas y cosas que no pude verificar

- **Post original de Karpathy sobre «agentic engineering»:** X devolvió 402 y no pude abrirlo. La fecha exacta (4 u 8 de feb-2026) y la frase del «99 %» solo aparecen en fuentes secundarias que no coinciden entre sí. Uso solo los fragmentos que cita Digit.in.
- **Tuit de midudev:** x.com no se pudo abrir directamente. El texto y el enlace los leí con un espejo público (api.fxtwitter.com). Un segundo intento con ese espejo fue bloqueado por la política de permisos, así que no lo usé para nada más.
- **Vídeos:** no vi ni escuché el audio. Lo de Lauren Tan sale de la descripción de YouTube y de la transcripción por capítulos de ai.engineer. Lo del vídeo de Articulator ES sale de su descripción y del artículo original de Thariq.
- **Autoría de «Building effective agents»:** la página da como autores a Erik S. y Barry Zhang. El apellido completo «Schluntz» sale de mi conocimiento previo; conviene confirmarlo.
- **Fecha de «Unhobbling agent harnesses»:** la página muestra «Dec 08, 2026» junto a otras fechas de artículos relacionados. Es probable, pero conviene confirmarlo.
- **Duración de los cursos de Anthropic Academy:** Skilljar no la indica. La única cifra es la de Coursera (~1 h), y una búsqueda mostraba otra versión de 3 h.
- **OpenAI, *A practical guide…*:** la fecha (abr-2025) sale de los metadatos del PDF, no de una página de publicación.
- **xAI y Google DeepMind:** no encontré guías primarias de buenas prácticas para programar con agentes, y no abrí la documentación de Grok Build.
- **Estudio de arXiv:** es un preprint sin revisión por pares. Las cifras de SWE-bench salen de la versión HTML. La política que mide (concurrencia dinámica) no es lo mismo que «roles fijos».
- **«Half the tokens, twice the speed»** (Codely): no aparece en la fuente primaria. No hay que citarlo.
