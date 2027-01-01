# Fábrica de software con agentes: fuentes (21-12-2026)

> Investigación de partida para la fase 12. Cada fuente lleva fecha, tipo (P = primaria, S = secundaria) y lo que aporta. Separo **lo que dice la fuente** de **lo que infiero yo** (marcado «→»).

## La pregunta

¿Cómo trabaja un developer cuando los agentes escriben y revisan casi todo el código? ¿Dónde entra, qué escribe, cómo instruye y qué revisa? ¿Y qué forma de montar la «fábrica» tiene sentido con los modelos de hoy?

## A. Qué es una fábrica de software

**BettaTech, «Construí una Software Factory y esto es lo que hace de verdad».** YouTube, 20-12-2026, 22 min. <https://youtu.be/Qphq64YoMC8> · P (prueba de concepto propia). Leído con los subtítulos automáticos.
- Definición sin hype: **automatizar las partes del ciclo de desarrollo (SDLC) que tenga sentido automatizar**. Cita al CEO de Linear: piensa en fábricas para trabajos concretos (arreglar bugs, mantenimiento), no para todo.
- Su prueba: señales (backlog de Linear, errores de PostHog) → **triaje** con humano → el humano mueve a «aceptado» → un agente escribe la spec → el humano la aprueba → un agente parte en subtareas, cada una en su worktree → PR → humano revisa y hace merge → monitoreo → nuevas señales.
- Puntos humanos que conserva: triaje, aprobar la spec, revisar y decidir el despliegue. Cita a Dex Horthy: «si delegas el pensamiento crítico, el resultado es basura».
- Validación: «si la IA puede alucinar escribiendo código, también escribiendo pruebas». Se apoya en Lauren Tan: lo seguro tiene que estar en **código determinista**, no en reglas en markdown.
- Su conclusión: no es para todos. Hay que mantener la fábrica (es mucho código), y sirve para equipos con mucha disciplina de ingeniería. «Para automatizar algo, necesitas ser experto en ese algo». A él le gusta más el *pair programming* con IA, y usaría la fábrica para bugs de producción.

**Dan Shapiro, «The Five Levels: from Spicy Autocomplete to the Dark Factory».** Blog, 23-01-2026. <https://www.danshapiro.com/blog/2026/01/the-five-levels-from-spicy-autocomplete-to-the-software-factory/> · S (opinión con experiencia de campo).
- Cinco niveles, como los de la conducción autónoma: 0 manual; 1 tareas sueltas; 2 pareja con la IA (donde está el 90 %); 3 «tu vida son diffs», revisas código todo el día (casi todos se quedan aquí); 4 escribes la spec, discutes con ella, haces skills, revisas planes y vuelves en 12 h a ver si pasan las pruebas; 5 «fábrica a oscuras»: una caja negra que convierte specs en software.
- → Sirve como mapa para el curso: el objetivo realista es el nivel 4, entendiendo por qué el 3 agota.

**PostHog (Jina Yoon), «Can software factories actually work?».** 11-08-2026. <https://posthog.com/newsletter/software-factories> · S.
- El ciclo típico: los humanos deciden y lo meten en tickets; los agentes construyen y prueban; CI y revisión; despliegue; señales de los usuarios.
- Un espectro con dos ejes: cuánto código escriben los agentes y cuánto leen los humanos. PostHog: los agentes escriben ~70 % de los PR y los humanos hojean al menos el 80 % de esos.
- Crítica: casi todas las fábricas separan «decidir qué construir» de «construirlo», y el agente recibe un ticket sin contexto del producto. Propone darle al agente las señales de producción (logs, uso, quejas).

## B. La fábrica «a oscuras» y su crítica

**StrongDM AI (Justin McCarthy), «Software Factories And The Agentic Moment».** 06-02-2026. <https://factory.strongdm.ai/> · P.
- Reglas: «el código no lo escriben humanos» y «el código no lo revisan humanos». Métrica provocadora: al menos 1,000 USD diarios en tokens por ingeniero.
- Lo útil para el curso: las pruebas no bastaban (el agente aprende a devolver `return true`). Las sustituyen por **escenarios** guardados **fuera del repo**, como un *holdout* de entrenamiento, y miden la **satisfacción** (qué fracción de trayectorias satisface al usuario).
- **Digital Twin Universe:** clones de comportamiento de Okta, Jira, Slack y Google, hechos con agentes, para probar sin límites de uso.
- Simon Willison lo describe tras una visita (07-02-2026, <https://simonwillison.net/2026/Feb/7/software-factory/>, S): «la pregunta más importante del desarrollo de software ahora: ¿cómo demuestras que funciona si tanto el código como las pruebas los escribe un agente?».

**Dex Horthy (HumanLayer), «Why Software Factories Fail».** 2026. <https://github.com/humanlayer/advanced-context-engineering-for-coding-agents/blob/main/wsff.md> · P (opinión con experiencia; vende herramientas del área, lo avisa).
- Tesis: ningún arnés arregla lo que es un problema del entrenamiento. Al modelo se le premia porque pasen las pruebas, no por la mantenibilidad. Sin humano, el código se degrada con el tiempo (*shotgun surgery*).
- Lo vivió: fueron a oscuras en julio de 2025, y en noviembre reescribieron a mano porque nadie entendía el código.
- Su alternativa, «encender las luces»: el humano trabaja **antes del código**, en cuatro fases: revisión de producto (con **maquetas en HTML**, no párrafos), arquitectura (diagramas de secuencia, contratos), **diseño del programa** (tipos, firmas, árbol de llamadas, árbol de archivos en diff) y **cortes verticales** (*tracer bullets*), no planes por capas. «30 minutos de planear ahorran horas de revisión».
- Reparto: ~40 % de las tareas van directas al agente; las medianas, con un plan; las grandes, con todas las fases. «No tienes demasiados PR: tienes demasiados PR malos».

## C. Cómo lo hace el equipo de Claude Code (primarias)

**Lydia Hallie, «Rethinking Claude Code best practices».** claude.dev, 16-12-2026. <https://claude.dev/blog/rethinking-claude-code-best-practices/> · P.
- Las buenas prácticas pasaron **del prompt al entorno**. Lo que hacía la persona lo hace ahora otra pieza: dirigir → el modelo; aprobar → el modo automático; decir que no → deny y sandbox; comprobar → pruebas, hooks, CI y un revisor nuevo; arrancar sesiones → tú o una sesión principal.
- Pruebas de aceptación **antes** del código, revisadas por el humano y protegidas con `Edit(/tests/acceptance/**)` en deny; skill `verify`; hook `Stop` que corre `scripts/check.sh` y devuelve exit 2 (con tope de 3 intentos); CI con CODEOWNERS; `REVIEW.md` corto.
- Los tres trabajos de un PR: un agente **nuevo** encuentra los problemas, el agente del PR los arregla y **tus reglas** deciden si se fusiona.
- Orquestar: una sesión principal reparte el trabajo en hilos (Projects); «propón los hilos y espera mi visto bueno; como mucho 3 a la vez y nunca dos que toquen los mismos archivos».

**Addy Osmani, Morgan Westlee Lunt y Qing Wang, «How the Claude Code team does code review».** 15-10-2026. <https://claude.dev/blog/solving-code-review-at-anthropic/> · P.
- «¿Lo leyó una persona?» es un mal sustituto de «¿qué puede salir mal y qué comprobación lo atrapa?». Siete capas: verificación antes del PR, CI, revisión de IA, revisión de seguridad, aprobación humana **según el riesgo**, merge queue con flags y lanzamiento gradual, detección y rollback rápidos.
- Riesgo bajo: 0 humanos si todo está en verde; medio: 1; alto: 2. **El riesgo lo pone el cambio, no el autor.** Quien pidió el cambio responde por él.
- Las rondas de revisión tienen que converger: un PR pasó por más de 50 rondas en una noche. Tope de 3 rondas, re-revisión solo del diff nuevo y marcar la **clase** de error.
- Lo que sigue siendo humano: decidir si se construye, el código de riesgo, la arquitectura que otros copiarán, **leer la evidencia** y responder por el resultado. Para entender el código, piden una explicación o un artefacto en HTML de esa parte (enlaza al artículo de HTML).

**Mohamed Hegazy, «Our PRs doubled every 45 days. Here's how code review kept up».** 08-12-2026. <https://claude.dev/blog/our-prs-doubled-every-45-days/> · P.
- De ~3,100 a ~38,900 cambios por semana (junio–noviembre), con **dos tercios menos de reverts** por cada mil cambios.
- «Añadir un revisor de IA no basta: si una persona tiene que aprobar cada cambio, las personas siguen siendo el límite».
- Lo que funcionó para decidir qué necesita un humano fue algo **sencillo**: describir el sistema y sus riesgos y que un clasificador decida, ajustado con datos históricos (incidentes, reverts, arreglos). El árbol de decisión complicado fue demasiado estricto.
- El **bucle externo**, cada día: mirar resultados (incidentes, reverts, canarios bloqueados), compararlos con las líneas base y ajustar los clasificadores.

**Addy Osmani, «How the Claude Code team thinks about verification».** 16-11-2026. <https://claude.dev/blog/how-the-claude-code-team-thinks-about-verification/> · P.
- Sin bucles de verificación solo puedes llevar uno o dos Claudes a la vez, porque lo revisas todo tú; con ellos, decenas.
- Tres pruebas difíciles de engañar: **E2E** (un flujo real), **de propiedades** (miles de entradas generadas contra una invariante) y **diferenciales** (el sistema viejo es el oráculo).
- «Un cambio no puede modificar sus propias comprobaciones». Un gate nuevo empieza en modo **observar**. Cada fallo se convierte en regla, pero solo si aparece en dos PR y se puede detectar desde el diff. «Tu trabajo pasa de leer cada diff a definir qué es "hecho" y revisar la evidencia».

**Lance Martin, «Unhobbling agent harnesses».** 08-12-2026. <https://claude.dev/blog/unhobbling-agent-harnesses/> · P, con mediciones en un benchmark de soporte.
- Antipatrones con su costo medido: rituales de verificación (+23 %), **un revisor en cada paso (+89 %)**, **delegación obligatoria a un especialista (+55 %)** y palabras como «IMPORTANT» (+11 %).
- «Evita roles fijos de subagentes (p. ej., que imiten tu organigrama)». Un solo agente con skills suele superar a un equipo predefinido de especialistas. Mejor herramientas generales (shell, SQL) que muchas estrechas.

**Barry Zhang y otros, «Safely scaling multi-agent teams with Claude Fable 5.2».** 09-11-2026. <https://claude.dev/blog/safely-scaling-multi-agent-teams-with-fable-5-2/> · P.
- 1,000 agentes reprodujeron la formalización del último teorema de Fermat en 28.7 h. Recibieron solo Git y una base Postgres compartida, sin herramientas de mensajes ni roles más allá de un líder y ayudantes. El líder **inventó** su propia coordinación (tablas announce, assign, notes, subtasks, landed). Usaron un tercio de los tokens de la versión anterior con plataforma a medida.
- Seguridad en capas: sandbox sin red por agente, un clasificador que bloquea cada acción y un monitor fuera de línea.
- → Cuando de verdad hacen falta muchos agentes, la lección es la misma: herramientas generales y un verificador duro (el compilador de Lean), no roles fijos.

## D. Lauren Tan (ya investigado para la fase 10)

Ver [`../../plan-agentes/investigacion/01-fuentes-y-practicas.md`](../../plan-agentes/investigacion/01-fuentes-y-practicas.md) (apartado G) y las notas del 10a: 3,127 PR suyos en octubre; la «pirámide de confianza» invertida (arquitectura y API que impiden el error, después lint, tipos y pruebas, después verificación en ejecución; la prosa es la capa más pequeña); revisión de **evidencia** (vídeos, capturas, `proof.png`); cada corrección repetida se convierte en regla de lint (de 7 a 167); muestrear en vez de revisar todo; tardó 6 meses en llegar ahí.

## E. Lo que sale de juntar todo (inferencias)

1. **El humano no desaparece: cambia de sitio.** Sale de en medio (escribir y leer cada línea) y se queda en los extremos: **antes** (decidir qué entra, la spec, las pruebas de aceptación, el diseño del programa) y **después** (leer la evidencia, aprobar lo de riesgo y responder por el resultado). Todas las fuentes coinciden, incluidas las de las dos posturas.
2. **El cuello de botella es la verificación, no la escritura.** Quien tiene buenos verificadores (Lean, E2E, escenarios fuera del repo, CI que el agente no puede tocar) escala. Quien no, se ahoga en diffs (el nivel 3 de Shapiro).
3. **Más agentes no es más fábrica.** Los roles fijos, los revisores en cada paso y la delegación obligatoria tienen costo medido y ninguna ganancia. Lo que escala es **una sesión por tarea + checks duros + revisión según el riesgo**. Paralelizar es repartir tareas independientes, no partir una tarea en roles.
4. **La prosa es la capa más débil.** Lo que tiene que cumplirse va en deny, hook, CI, tipos o lint. Escribirlo en `AGENTS.md` es una petición.
5. **Las páginas son la interfaz del humano.** Horthy (maquetas en HTML, diagramas de secuencia), el equipo de Claude Code (explicadores en HTML) y Lauren Tan (evidencia visual) llegan al mismo sitio: el humano revisa planes, diseños y evidencias **como páginas**. → La fase 11 es el requisito natural de la 12.
6. **Hay que medir.** Costo por tarea, rondas, reverts, minutos de humano. Sin el bucle externo no sabes si la fábrica mejora o solo produce más.

## F. Pendiente

- Leer la charla del CEO de Linear que cita BettaTech (<https://youtu.be/EbZHAgYglbw>) y el anuncio de las fábricas de Linear (Linear Agent, Workbench, Loops): cobertura secundaria en SD Times y DevClass.
- *The Pragmatic Engineer*, «What is a software factory» (de pago) y O'Reilly, «The agentic software factory hierarchy of needs».
- El sucesor de Gas Town (Gas City) en Every, como contraejemplo de orquestador con muchos roles (costos anecdóticos: ~6 veces una sesión para un trabajo de 6 pasos).
