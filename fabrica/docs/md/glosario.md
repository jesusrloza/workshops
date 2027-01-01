# Glosario

> Los términos del taller en una o dos frases. En la guía HTML, la **primera vez** que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima o tócalo para ver la definición.

## La fábrica

### Fábrica de software

*También:* `fábrica`

Automatizar las partes del ciclo de desarrollo que tiene sentido automatizar, de la señal al código en `main`, con agentes donde antes trabajaba una persona.

### A oscuras

*También:* `dark factory` · `lights-off`

Una fábrica en la que nadie escribe ni lee el código: entran specs y escenarios, sale software.

### Bucle externo

El repaso semanal de los resultados (reverts, rondas, costo) para ajustar las reglas de la fábrica.

### Corte vertical

*También:* `cortes verticales`

Un hito que atraviesa todas las capas y ya se puede probar, en lugar de hacer primero toda la base de datos y luego toda la API.

## Verificar

### Contrato

Las pruebas de aceptación de una tarea, escritas antes del código, en su propio commit y fuera del alcance del agente.

### Evidencia

Lo que demuestra que un cambio funciona sin leer todo el código: la salida del check, una captura, la prueba que pasa.

### Holdout

Pruebas o escenarios que el agente no ve, guardados fuera del repo, para evaluar sin que pueda adaptarse a ellos.

### Hook Stop

*También:* `hook \`Stop\``

Un script que corre cuando el agente quiere terminar; si sale con 2, lo manda de vuelta con el error.

### Regla deny

*También:* `reglas deny`

Una regla de `.claude/settings.json` que Claude Code aplica antes de que el agente decida nada: lo que prohíbe no pasa, diga lo que diga el prompt.

### Skill verify

*También:* `skill \`verify\``

Instrucciones para que el agente use la app de verdad: arrancarla, recorrer lo que cambió, probar algo que debe fallar y mostrar la salida.

## Repartir

### Hilo

*También:* `hilos`

Una sesión del agente para una tarea, en su propio worktree. Varios hilos corren a la vez sin tocar los mismos archivos.

### Niveles de riesgo

Cuántas personas revisan un cambio según lo que toca (0, 1 o 2). Lo decide el cambio, no quien lo escribió.

### Cola

Las tareas firmadas que esperan su turno. Un script con reglas fijas decide cuál entra: la que tiene sitio y sus archivos libres.

### Triaje

Decidir qué tickets entran. Un agente lo prepara (criterios, archivos y preguntas); la persona lo firma.

### Cupo

*También:* `límite de piezas en proceso`

Cuántas tareas puede haber en proceso a la vez, contando las que esperan tu firma.

## La planta

### Taller de planos

La parte interactiva de la fábrica: tú y un agente convierten una idea, una investigación o el pedido de un cliente en un contrato (spec, pruebas y maqueta).

### Línea de producción

La parte que corre sin ti: un agente por tarea, el freno (`check.sh`), el revisor y el riesgo, hasta la evidencia.

### Freno

*También:* `andón`

El hook `Stop` con `scripts/freno.sh`: mientras `check.sh` esté en rojo, el agente no puede terminar, como mucho 3 vueltas. En las plantas de Toyota se llama andón: la cuerda con la que cualquiera para la línea al ver un defecto.

### Poka-yoke

Diseño a prueba de errores: el error no se puede cometer. Aquí, las reglas deny.

### Galga

*También:* `galgas`

Instrumento «pasa / no pasa» de una planta. Aquí, la prueba de aceptación.

### Kanban

La cola visible de órdenes de trabajo, con un límite de cuántas están en proceso a la vez.
