# Diagramas y documentación técnica: estándares, buenas prácticas y el flujo con un agente

> Investigación para el plan del curso. Consultado el 17-12-2026. Cada enlace se abrió ese día. Niveles de fuente: **oficial** (documentación o repositorio del propio proyecto o norma), **primaria** (el autor original, aunque sea opinión), **académica** (artículo revisado), **secundaria** (comentario de terceros).

## Resumen

1. Para arquitectura, el estándar de facto es **C4** (Simon Brown): cuatro niveles de zoom y una lista de notación muy concreta (título, leyenda, flechas con verbo).
2. **arc42** da la plantilla del documento (12 secciones) y encaja con C4. Las decisiones van en **ADRs** de Michael Nygard (2011).
3. De UML se usa poco y de forma selectiva: en un estudio con 50 profesionales, 35 no lo usaban y 11 lo usaban a trozos (clases, secuencia, actividad, estados).
4. Diagramas como código: **Mermaid** (GitHub lo pinta en Markdown; v13 salió el 16-12-2026 con un CLI que falla con código 1 si hay error de sintaxis), **D2** (pasos animados), **PlantUML** y **Structurizr DSL** (un modelo C4, muchas vistas).
5. Para bocetos: **Excalidraw** (MIT, importa Mermaid). **tldraw** es un SDK con licencia propia: en producción pide clave.
6. Un diagrama se entiende si responde a una sola pregunta, se lee sin el texto, tiene leyenda y no depende solo del color (WCAG 1.4.1, contraste 3:1 en gráficos y 4.5:1 en texto).
7. En mayo de 2026 un ingeniero de Claude Code publicó en el blog de Claude un texto a favor de HTML frente a Markdown para lo que leen humanos. Es opinión personal, no política de producto.
8. Markdown sigue ganando en lo que dura y lee el agente: diffs, grep, memoria del repo, reglas.
9. El flujo propuesto (audiencia → boceto en texto → exactitud → HTML → interactividad → verificación) se sostiene. Le añado un paso 0 («¿hace falta un diagrama?») y una salida que guarda la fuente en el repo.
10. Todo se puede verificar con scripts: `mermaid render` (compila), lychee (enlaces), axe-core con Playwright (contraste, texto alternativo, en claro y oscuro) y una prueba de que el texto no se sale de su caja.

---

## 1. Estándares de la industria

### Modelo C4

- **Qué es.** Cuatro niveles: contexto del sistema, contenedores, componentes y código. Además, diagramas de paisaje, dinámicos y de despliegue. Es independiente de la notación y de la herramienta. Licencia CC BY 4.0.
- **Lista de notación** (la parte más útil para el curso): cada diagrama lleva un título con tipo y alcance y una leyenda. Se entiende solo, sin narración. Cada elemento dice su tipo, su responsabilidad y su tecnología. Cada línea va en un solo sentido y lleva una etiqueta concreta: «Uses» no vale. El color es libre, pero consistente, y debe aguantar la impresión en blanco y negro y el daltonismo.
- **Un diagrama, una historia.** La FAQ desaconseja meterlo todo en un diagrama: mejor varios simples, cada uno con un foco y al mismo nivel de abstracción. También dice que C4 no cubre procesos ni estados: para eso, UML de estados o de secuencia.
- **C4 y arc42 se combinan.** Por ejemplo, «Context and Scope» de arc42 corresponde al diagrama de contexto.
- Fuentes: [c4model.com](https://c4model.com/), Simon Brown, sin fecha de versión (oficial). [Notación](https://c4model.com/diagrams/notation) (oficial). [FAQ](https://c4model.com/faq) (oficial). [Herramientas](https://c4model.com/tooling) (oficial): pregunta si quieres modelar o solo dibujar, y si los datos viven en git junto al código.

### arc42

- Plantilla de 12 secciones: objetivos, restricciones, contexto y alcance, estrategia, vista de bloques, vista de ejecución, despliegue, conceptos transversales, decisiones, calidad, riesgos y deuda, y glosario.
- Autores: Peter Hruschka y Gernot Starke. CC BY-SA 4.0, «probada desde 2005».
- Fuente: [arc42.org/overview](https://arc42.org/overview) (oficial).

### ADR (Architecture Decision Records)

- Michael Nygard, 15-11-2011. Cinco partes: título, contexto, decisión, estado (propuesta, aceptada, obsoleta, reemplazada) y consecuencias.
- Corto (una o dos páginas), numerado sin reusar números y guardado en el repo (`doc/arch/adr-NNN.md`). Una decisión revertida no se borra: se marca como reemplazada.
- Fuentes: [Documenting Architecture Decisions](https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions) (primaria). [adr.github.io](https://adr.github.io/) reúne plantillas (MADR, Y-statement) y herramientas (oficial de la comunidad).
- **Para el curso:** el ADR es el ejemplo perfecto de documento que debe seguir en Markdown. Es corto, se revisa por diff y lo lee el agente.

### UML: qué se usa de verdad

- Marian Petre, «UML in Practice», ICSE 2013: entrevistas con 50 ingenieros de 50 empresas. 35 no usaban UML, 11 lo usaban de forma selectiva, 3 para generar código, 1 a posteriori y ninguno «completo».
- Lo que sí usaban: clases (7), secuencia (6), actividad (6), máquinas de estados (3) y casos de uso (1). Lo usaban como herramienta para pensar y para hablar con otros, y lo soltaban cuando dejaba de servir.
- Martin Fowler ya lo llamaba en 2003 «UML como boceto»: la esencia es seleccionar y mostrar solo lo que vale la pena discutir.
- Fuentes: [resumen de Greg Wilson en Never Work in Theory](https://neverworkintheory.org/2013/06/13/uml-in-practice-2.html), 13-06-2013 (secundaria sobre académica). [UmlAsSketch](https://martinfowler.com/bliki/UmlAsSketch.html), Martin Fowler, 28-05-2003 (primaria).
- **Para el curso:** enseñar solo **secuencia** (quién habla con quién y en qué orden) y **estados** (ciclo de vida). Clases, si acaso, como boceto.

### Diagramas como código

| Herramienta | Qué aporta | Licencia / versión (17-12-2026) | Fuente |
|---|---|---|---|
| Mermaid | GitHub lo pinta dentro de Markdown (issues, PR, wikis y archivos). v13.0.0 (16-12-2026): núcleo sin DOM, 34 tipos de diagrama y CLI integrado `npx mermaid render x.mmd --format svg` o `--format ascii`. Sale con código 1 si hay error de sintaxis. `accTitle`/`accDescr` para accesibilidad. | MIT; v13.0.0 | [release v13](https://github.com/mermaid-js/mermaid/releases/tag/mermaid@13.0.0), [doc del CLI](https://github.com/mermaid-js/mermaid/blob/develop/packages/docs/config/mermaidCLI.md), [mermaid-cli (`mmdc`, PNG/PDF)](https://github.com/mermaid-js/mermaid-cli), [GitHub Docs](https://docs.github.com/en/get-started/writing-on-github/working-with-advanced-formatting/creating-diagrams) (oficial) |
| D2 | Lenguaje declarativo. `layers`, `scenarios` y `steps` componen tableros, y `steps` hereda del paso anterior. Exporta SVG animado, PNG, PDF, PPTX y GIF. | MPL-2.0; v0.11.0 (09-12-2026) | [composición](https://d2lang.com/tour/composition/), [exportar](https://d2lang.com/tour/exports/), [repo](https://github.com/d2lang/d2) (oficial) |
| PlantUML | UML clásico (secuencia, clases, actividad, estados, tiempos) y más (Gantt, mapas mentales, JSON). | LGPL-3.0; v1.2026.10 | [plantuml.com](https://plantuml.com/), [repo](https://github.com/plantuml/plantuml) (oficial) |
| Structurizr DSL | Un modelo C4 en texto del que salen muchas vistas: contexto, contenedores, dinámicas y despliegue. Exporta a PlantUML, Mermaid y sitio estático. | Apache-2.0 | [docs DSL](https://docs.structurizr.com/dsl), [repo](https://github.com/structurizr/structurizr) (oficial) |

### Bocetos

- **Excalidraw**: pizarra con estilo a mano, colaborativa y cifrada de extremo a extremo. Exporta PNG/SVG y un JSON abierto (`.excalidraw`), y convierte Mermaid en formas editables. MIT, v0.18.1. [Repo](https://github.com/excalidraw/excalidraw) (oficial).
- **tldraw**: SDK de lienzo infinito para React. Su licencia permite usarlo libre en desarrollo, pero en producción pide una clave. [Repo](https://github.com/tldraw/tldraw) (oficial).
- **Para el curso:** el boceto sirve para pensar en grupo. Lo que se queda en el repo es la versión en texto.

---

## 2. Buenas prácticas para que un diagrama se entienda

- **Un diagrama por pregunta.** No es una norma con ese nombre. Lo más cercano es la FAQ de C4: cada diagrama cuenta una parte de la historia, a un solo nivel de abstracción. Lo convierto en regla práctica: escribir la pregunta como título.
- **Se entiende sin el texto, con leyenda y notación consistente.** Lista de notación de C4 (arriba).
- **Niveles de zoom.** Los cuatro niveles de C4. No mezclar niveles en un diagrama.
- **Paso a paso y explorable.** Bret Victor, «Explorable Explanations», 10-03-2011 (con nota de 2024), propone documentos reactivos (el lector cambia supuestos y ve el resultado), ejemplos explorables e información en contexto. Avisa: «la mayoría de los widgets interactivos dejan al usuario en un arenero y le dicen: arréglatelas». Fuente: [worrydream.com](https://worrydream.com/ExplorableExplanations/) (primaria). Nicky Case lo aplica en [«How To Remember Anything Forever-ish»](https://ncase.me/remember/), 10-2018, un cómic interactivo con simulaciones y tarjetas (primaria). El directorio [explorabl.es](https://explorabl.es/) reúne ejemplos (comunidad).
- **Lección práctica:** la animación debe ser guiada (pasos con subtítulo), no un arenero. Y siempre con una versión estática para imprimir y para GitHub. D2 `steps` y la librería del repo (sección 5) hacen eso.
- **Accesibilidad.**
  - Imagen compleja: texto alternativo en dos partes, uno corto que la identifica y una descripción larga con la información esencial, visible para todos. Se puede asociar con `<figure>` y `<figcaption>`. Fuente: [W3C WAI, Complex Images](https://www.w3.org/WAI/tutorials/images/complex/) (oficial).
  - El color no puede ser el único medio de transmitir información: [WCAG 2.2, 1.4.1](https://www.w3.org/WAI/WCAG22/Understanding/use-of-color.html) (oficial).
  - Contraste de 3:1 para elementos gráficos necesarios, sin redondear (2.999 no pasa): [1.4.11](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html). De 4.5:1 para texto: [1.4.3](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) (oficial).
  - En SVG: `role="img"` y `<title>`. axe-core comprueba `svg-img-alt` y `color-contrast`: [reglas de axe-core 4.14](https://github.com/dequelabs/axe-core) (oficial, MPL-2.0).
  - En Mermaid, `accTitle:` y `accDescr:` dentro del diagrama. Lo vi en las pruebas e2e del repo de Mermaid; no encontré la página de accesibilidad en la documentación de v13.
- **Modo oscuro.** `@media (prefers-color-scheme: dark)` con colores como variables CSS. El contraste hay que medirlo en los dos temas. [MDN](https://developer.mozilla.org/en-US/docs/Web/CSS/@media/prefers-color-scheme) (oficial).

---

## 3. HTML frente a Markdown para documentación que leen humanos

**A favor de HTML.** Thariq Shihipar (equipo de Claude Code), «Using Claude Code: The Unreasonable Effectiveness of HTML», blog de Claude, 20-05-2026 (primaria, y el propio artículo aclara que es opinión personal): [claude.com/blog](https://claude.com/blog/using-claude-code-the-unreasonable-effectiveness-of-html). Sus argumentos:
- **Densidad:** tablas, SVG, CSS, código e interacción en un archivo. Sin HTML, el modelo hace diagramas ASCII.
- **Lectura:** «casi nunca leo más de 100 líneas de Markdown» y nadie más en la organización las lee. En HTML hay pestañas, ilustraciones y enlaces, y la página se adapta al móvil.
- **Compartir:** un enlace se abre en cualquier navegador.
- **Ida y vuelta:** deslizadores, y un botón de «copiar como prompt» o «copiar como JSON» que devuelve las decisiones al agente.
- **Flujo:** explorar varias opciones en HTML, ampliar una, maquetas, plan y luego una sesión nueva que recibe esos archivos. También sirven para verificar.
- **Coste:** gasta más tokens, pero la probabilidad de leerlo compensa.
- Galería oficial: [anthropics/html-effectiveness](https://github.com/anthropics/html-effectiveness), creada el 12-05-2026: HTML autocontenidos, sin build, con datos ficticios (oficial).

**Contexto de producto.** Claude genera «custom visuals» (diagramas y gráficos interactivos) en chat y Cowork, en beta: [Help Center](https://support.claude.com/en/articles/13979539-custom-visuals-in-chat-and-cowork) (oficial). Google tiene Canvas en Gemini, con apps y vista previa: [Gemini Help](https://support.google.com/gemini/answer/16047321?hl=en) (oficial). Simon Willison (08-05-2026) dice que reconsidera su costumbre de Markdown, que venía del límite de 8k tokens de GPT-4: [simonwillison.net](https://simonwillison.net/b/9458) (secundaria).

**En contra, o dónde gana Markdown.** Marcus Schuler, «Shihipar Is Right. Markdown Still Wins Memory», 11-05-2026: [implicator.ai](https://www.implicator.ai/shihipar-is-right-markdown-still-wins-memory.md) (secundaria). HTML sirve para lo que se abre, se revisa y se tira. Markdown, para lo que dura años, se edita a mano y se cita: grep, diff, git, enlaces entre notas.

**Mi síntesis para el curso:**
- **Markdown**: lo que lee el agente (`CLAUDE.md`, `AGENTS.md`, reglas, ADR, notas del vault), lo que se revisa por diff y lo que GitHub ya pinta (incluido Mermaid).
- **HTML de un solo archivo**: explicaciones, revisiones de PR, informes, planes para otros y maquetas. Lo lee una persona una vez y lo comparte.
- **Fuente y salida separadas**: la fuente (Mermaid, D2 o Python) va en git; el HTML se genera o se guarda como registro. Así se puede revisar el diff de la fuente.

---

## 4. Contexto local

### La receta de maquetas interactivas (resumen del método)

1. El agente dibuja 3 o 4 propuestas de una pantalla en **un solo HTML**, en pestañas.
2. Las propuestas tienen que cambiar la estructura, no el color.
3. Se usa el estilo de la app real (sus variables CSS), no uno prestado, para que las decisiones se apliquen tal cual.
4. Cada maqueta trae escenarios difíciles: vacío, muchos registros, nombres largos, error y móvil. Suele ganar la que los aguanta.
5. Ajustes en vivo con deslizadores que mueven variables CSS. El valor exacto (`--gap: 14px`) viaja al prompt.
6. Un panel de decisiones: propuesta base, opinión de cada una, piezas a traer de las otras (frases que se entienden solas) y preguntas abiertas.
7. Un botón «Copiar prompt» junta todo para el agente que implementa.
8. Una especificación permanente en las reglas del agente, prompts numerados (especificación, estilo, maqueta, otra vuelta) y una revisión final con capturas en claro, oscuro y 360 px.
9. Datos siempre inventados, una maqueta por pantalla (20–90 KB) y guardada en el repo como registro del porqué.
10. Dos o tres vueltas son normales. Si ninguna convence, se pide otra, no se fuerza.

Coincide punto por punto con la sección «Custom editing interfaces» del artículo de Shihipar (exportar al final como prompt).

### El generador de diagramas del repo

`_shared/diagrams.py` es una mini librería en Python que escribe SVG a mano: cajas, textos y flechas con clases CSS. Los colores son variables (`--dg-*`), así que cada taller y el modo oscuro los cambian. Tiene `role="img"` y `<title>`. La flecha «bloqueada» es roja, discontinua y con un icono, para no depender solo del color.

Con `d.anim(...)` genera además un `NOMBRE.anim.svg`: un «paquete» con sus campos que se mueve entre equipos. Cada paso tiene un subtítulo (`data-steps`) y, si hace falta, una tabla que se va llenando. El movimiento es solo CSS (`:has` y radios). La versión estática se queda para GitHub y para imprimir.

En `seguridad-redes/scripts/gen-diagrams.py` los pasos salen de salidas reales (tcpdump, conntrack, swanctl), citadas en comentarios. Es justo el modelo de «animación guiada con versión estática» que recomiendo enseñar.

---

## 5. El flujo recomendado

El flujo propuesto es correcto. Cambios: un **paso 0** para no dibujar lo que no hace falta, la exactitud se comprueba **contra salidas reales y antes de dar estilo**, y la verificación incluye **los dos temas y el texto alternativo**. No encontré una fuente que proponga estos seis pasos tal cual: es una síntesis de C4 (notación), W3C (accesibilidad), Bret Victor (interactividad guiada), Shihipar y la receta local (HTML con exportación).

**0. ¿Hace falta un diagrama?**
- Prompt: «Antes de dibujar: ¿qué pregunta responde este diagrama y qué no se entiende bien con una lista o una tabla? Si una tabla basta, dímelo.»
- Verificación: la pregunta queda escrita y será el título.

**1. Preguntas y audiencia.**
- Prompt: «Quién lo va a leer: [audiencia]. Qué debe poder decidir o hacer después: [objetivo]. Hazme hasta 5 preguntas antes de empezar. Propón qué nivel de C4 (o qué diagrama de secuencia o de estados) corresponde y por qué.»
- Verificación: una frase por diagrama con el formato «Este diagrama responde a…». Un solo nivel de abstracción.

**2. Boceto en texto (Mermaid o D2).**
- Prompt: «Escribe el diagrama en Mermaid con `accTitle` y `accDescr`. Cada flecha lleva un verbo y, si cruza procesos, el protocolo. Nada de "usa". Máximo 9 cajas; si hacen falta más, pártelo en dos diagramas. Añade una leyenda.»
- Verificación: `npx mermaid render x.mmd --format svg > /dev/null` sale con 0. El agente puede ver también el resultado en ASCII (`--format ascii`) sin navegador.

**3. Revisión de exactitud.**
- Prompt: «Contrasta cada caja y cada flecha con el código o con salidas reales: [rutas, comandos]. Haz una tabla de afirmación, evidencia (archivo:línea o salida) y estado. Lo que no tenga evidencia se marca o se quita.»
- Verificación: tabla sin filas «sin evidencia». Un humano revisa el diff del `.mmd`, que es texto.

**4. Pasar a HTML con estilos.**
- Prompt: «Haz un solo HTML autocontenido con los tokens de [ruta de estilos]: claro y oscuro con `prefers-color-scheme`. El diagrama en SVG en línea dentro de `<figure>`, con `role="img"`, `<title>` y una descripción larga en `<figcaption>`. No dependas solo del color: añade forma, trazo o texto. Usa datos sintéticos.»
- Verificación: se abre sin red, no tiene recursos externos fuera de una lista permitida y el texto alternativo existe.

**5. Interactividad o pasos, solo si aportan.**
- Prompt: «¿Hay un proceso en el tiempo (paquete, petición, estados)? Si sí, pasos con botones Anterior/Siguiente y un subtítulo de una frase por paso (máximo ~20 pasos). Deja una versión estática con los números. Si es para decidir, añade un panel de decisiones y "Copiar como prompt".»
- Verificación: funciona con teclado, cada paso tiene subtítulo y existe la versión estática. Sin arenero: cada control tiene un propósito escrito.

**6. Verificación automática.**
- Prompt: «Pasa el check: compila el Mermaid, enlaces (lychee), axe-core en claro y oscuro (`color-contrast`, `svg-img-alt`) y texto que no se sale de su caja en cada paso. Arregla hasta que pase. No desactives reglas.»
- Verificación: el script sale con 0. Capturas a 360 px y a escritorio en los dos temas.

**7. Guardar.**
- La fuente (`.mmd`, `.d2` o `.py`) y el HTML van al repo. El agente lee la fuente; los humanos, el HTML.

---

## 6. Qué debería enseñar el curso

Tres lecciones, cada una con un check que dice pasa o falla. (No ejecuté estos comandos; se apoyan en la documentación citada.)

### Lección A: «Diagrama como código que compila» (30–40 min)

- **Ejercicio:** pedir al agente un diagrama de secuencia (login con token) y uno de estados (pedido). Romper uno a propósito y ver cómo falla el check.
- **Check (`check-mermaid.sh`):** por cada `*.mmd`:
  1. `npx mermaid render "$f" --format svg >/dev/null` (código 1 si hay error de sintaxis);
  2. `grep -q '^ *accTitle:'` y `grep -q '^ *accDescr:'`;
  3. contar los nodos (con un umbral, p. ej. 12) para obligar a partir el diagrama;
  4. ninguna etiqueta de flecha vacía o igual a «usa».
- **Por qué:** es barato iterar, se revisa por diff y GitHub lo pinta.

### Lección B: «Una página HTML que se comparte y pasa revisión» (45–60 min)

- **Ejercicio:** convertir el diagrama de A en una explicación HTML de un solo archivo con claro y oscuro, `<figure>` y descripción larga.
- **Check (`check-html.py` con Playwright):**
  1. cargar el archivo sin red y fallar si pide recursos de fuera de una lista permitida;
  2. inyectar axe-core y ejecutarlo con `colorScheme: 'light'` y `'dark'`; fallar con `color-contrast`, `svg-img-alt` o `image-alt`;
  3. `lychee --offline archivo.html` para enlaces internos y anclas, y lychee sin `--offline` en CI para los externos;
  4. sin desbordamiento horizontal a 360 px (`scrollWidth <= clientWidth`).
- **Por qué:** HTML solo merece la pena si cumple lo que Markdown da gratis (portabilidad y legibilidad) y más.

### Lección C: «Paso a paso que no se rompe» (60 min)

- **Ejercicio:** animar 6–10 pasos de un proceso real (p. ej. una petición HTTP a través de un proxy) a partir de salidas reales guardadas en un archivo. Puede ser D2 `steps` o una librería propia como `_shared/diagrams.py`.
- **Check (`check-steps.py`):**
  1. cada paso tiene subtítulo, como mucho N caracteres y como mucho 20 pasos;
  2. existe la versión estática;
  3. para cada paso, con Playwright: `getBBox()` de cada `<text>` dentro del `<rect>` que lo contiene y ninguna pareja de cajas en la misma posición. Esto cubre el pendiente que ya anota el vault para `proxy`;
  4. cada valor mostrado en un paso aparece en el archivo de salidas reales (`grep -F`).
- **Por qué:** obliga a que la animación sea exacta y guiada, no decorativa.

---

## 7. Dudas y cosas que no pude verificar

- **Fecha del artículo de HTML.** La entrada del blog dice 20-05-2026, mientras que Willison y Schuler citan un post en X del 08-05-2026. No abrí el post de X. Algunas notas de terceros dan noviembre; no lo creo.
- **Mermaid v13 tiene un día.** `npx mermaid render` y sus códigos de salida salen de la documentación del repo; no los probé. `mermaid.js.org` no resolvía desde mi red, así que leí la documentación en GitHub. No encontré la página de accesibilidad en la documentación de v13; `accTitle`/`accDescr` sí aparecen en sus pruebas.
- **Contenido de páginas leídas por resumen.** La lista de notación de C4 y el artículo de Nygard los leí con una herramienta que resume. Las frases citadas no son literales.
- **Datos de UML.** Son de 2013 y de 50 personas. No encontré un estudio más reciente.
- **«Un diagrama por pregunta».** No es la frase de ningún estándar; es mi lectura de la FAQ de C4.
- **ChatGPT Canvas.** No verifiqué cómo pinta HTML. De Google solo abrí la ayuda de Canvas.
- **Nicky Case.** Lo cito por un cómic concreto. No encontré un texto suyo de método sobre explicaciones explorables.
- **Licencia de tldraw.** El texto exacto de la «tldraw license» no lo abrí; solo la frase del README.
- **Coste en tokens de HTML (~5×).** Lo vi solo en resultados de búsqueda de terceros, sin abrir la fuente. No lo uso como dato.
