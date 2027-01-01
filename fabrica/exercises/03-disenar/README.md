# 03 · Diseñar antes de delegar

> **Objetivo:** antes de que la línea toque una pantalla nueva, decidir cómo se ve (maqueta interactiva con propuestas y escenarios difíciles), contestar las preguntas de producto que la maqueta saca a la luz y pedir el diseño del programa en cortes verticales. Todo como páginas que revisa un script.

El 02 era un bug: una regla, una línea. Una pantalla nueva que cobra dinero es otra cosa. Si se la das a la línea con dos frases, el agente decide por ti decenas de cosas: cómo se ve, si se puede pagar a medias, quién puede cobrar, qué pasa si se corta la red. Algunas las decidirá bien; las demás las descubrirás en la revisión, cuando ya hay mil líneas escritas.

En una planta, nadie manda a producción sin plano. Aquí el plano tiene dos hojas: la **maqueta** (qué ve la persona) y el **diseño del programa** (tipos, firmas, tablas y el orden de los hitos). Las dos salen del taller de planos, y las dos las revisas tú en minutos porque son páginas, no diffs.

## Antes de empezar

```console
$ bash exercises/03-disenar/check.sh --pre
```

Partes de `lab/bodega` como quedó en el 02. Necesitas Chrome o Chromium para abrir la maqueta y para que el script la revise tal como se ve.

## Pasos

### Paso 1 — La orden de trabajo

```console
$ cd lab/bodega
$ grep -E "#4 |#6 " datos/tickets.md
- #4 Historial de préstamos de un socio — mejora, servidor
- #6 Pagar una multa y desbloquear al socio — mejora, multas
```

Los dos tickets caen en la misma pantalla, la **cuenta del socio**: cuánto debe, qué tiene, qué se llevó antes y un botón para cobrar. Quien la usa atiende el mostrador, muchas veces con gente esperando. Toca dinero y desbloquea personas: es de riesgo alto.

### Paso 2 — La maqueta: tres propuestas, no una

Lee el prompt (`exercises/03-disenar/maqueta.txt`). Sigue el método de las maquetas interactivas:

- **Tres propuestas de verdad distintas** en su estructura, no tres colores de la misma.
- **Escenarios difíciles** que cambian los datos: sin préstamos, bloqueado con varias multas, cientos de préstamos, un nombre larguísimo con acentos, error de red al pagar y el ancho de un celular. Casi siempre gana la propuesta que aguanta esos casos, no la más bonita con cinco filas.
- **Un panel de decisiones** con las **preguntas de producto** que la pantalla obliga a contestar.
- **Un botón «Copiar prompt»** que convierte lo que decidas en el encargo para el agente que construirá la pantalla.

Y pide las marcas que revisa el script: `data-propuesta`, `data-escenario`, `data-pregunta` y `data-exportar`.

```console
$ claude -p "$(cat ../../exercises/03-disenar/maqueta.txt)" --permission-mode auto --output-format json > ../maqueta.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' ../maqueta.json
2 USD, 29 turnos
$ python3 ../../scripts/revisar.py maqueta docs/maquetas/cuenta-socio.html | tail -n 6
Maqueta
  ✔ 3 propuestas distintas con data-propuesta (3 o más)
  ✔ 8 escenarios con data-escenario (5 o más)
  ✔ 9 preguntas de producto con data-pregunta (2 o más)
  ✔ tiene un botón para exportar las decisiones como prompt (data-exportar)
  ✔ avisa que los datos son inventados
```

Siete minutos y 2 USD, lo más caro del taller hasta ahora. El agente abrió la maqueta sin pantalla, recorrió cada escenario en claro, oscuro y 360 px, y arregló lo que se veía roto. El script cuenta las marcas sobre la página **ya dibujada** por un navegador, porque las preguntas las arma el JavaScript de la maqueta.

![La maqueta: escenarios arriba, pestañas A, B y C, y la propuesta A con la deuda y el botón de cobrar](../../docs/assets/capturas/maqueta.png)

### Paso 3 — Recorrerla y decidir

Ábrela en tu navegador (`xdg-open docs/maquetas/cuenta-socio.html`, o `open` en Mac) y date diez minutos. Las tres propuestas de nuestra corrida:

- **A · Cobrar primero:** la deuda arriba con un botón que la cobra entera; el historial al final.
- **B · Libreta:** cada multa en la fila del préstamo que la causó, con filtros.
- **C · Un paso a la vez:** cobrar en tres pasos, con el cambio calculado.

Pasa cada una por los escenarios difíciles y lee las **nueve preguntas** del panel. Son las que el agente habría contestado en silencio. Una basta para ver por qué existe este paso:

> **¿Quién puede registrar un pago?** Bodega no tiene usuarios ni contraseñas: hoy, quien abra la página podría marcar una multa como pagada.

Nadie lo había pensado. Ni el ticket ni las pruebas lo mencionan, y es un hueco de seguridad en una pantalla que mueve dinero. Salió porque la maqueta obliga a imaginar a alguien usándola.

Decide: la base, una opinión de cada propuesta, las piezas que tomas de las otras, una respuesta a cada pregunta y una nota. Después pulsa **«Copiar prompt»**.

### Paso 4 — Las decisiones van al repo

Pega lo que copiaste en `docs/maquetas/decisiones.md`. Para seguir igual que la guía, usa las nuestras: base A, con el cambio calculado de C y las multas en la fila de su préstamo, como en B. Pagos de multas completas, desbloqueo automático por debajo de $50, se anota quién cobró y no se cobra hasta resolver el #11.

```console
$ cp ../../exercises/03-disenar/decisiones.md docs/maquetas/
$ grep -c "" docs/maquetas/decisiones.md
70
$ git add docs/maquetas && git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Maqueta de la cuenta del socio y decisiones"
```

Lee esas 70 líneas. El botón no solo copia tus respuestas: añade el contexto real (rutas, tablas, que `abrir()` no migra columnas), las **reglas para cobrar** (el servidor calcula el monto, pago y desbloqueo en una transacción, repetir la petición no cobra dos veces) y la calidad (vacío, cientos, 360 px, teclado). Es el encargo que la línea necesita, y lo escribiste decidiendo, no redactando.

La maqueta y sus decisiones se quedan en el repo. Meses después explican por qué la pantalla es así.

### Paso 5 — El diseño del programa, en cortes verticales

La maqueta dice *qué* se ve. Falta *cómo* se construye, y en qué orden. Lee el prompt (`exercises/03-disenar/plan.txt`): pide tipos, firmas, rutas, tablas y el árbol de archivos, **solo firmas, sin implementar**. Después pide el plan en **cortes verticales**: cada hito atraviesa las capas que necesita (datos, API, página, prueba) y se puede usar al terminar. Nada de «primero toda la base de datos, luego toda la API».

```console
$ claude -p "$(cat ../../exercises/03-disenar/plan.txt)" --permission-mode auto --output-format json > ../plan.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' ../plan.json
2.03 USD, 24 turnos
$ python3 ../../scripts/revisar.py cortes docs/planes/cuenta-socio.html --repo . | tail -n 7
Plan
  ✔ 5 hitos marcados con data-hito (3 o más)
  ✔ cada hito dice cómo se verifica (data-verifica dentro)
  ✔ al menos 2 riesgos marcados con data-riesgo
  ✔ las 20 citas archivo:línea existen en el repo
Cortes verticales
  ✔ cada hito es un corte vertical: data-capas con 2 o más de datos/api/pagina/prueba, siempre con prueba
```

![El plan: aviso de que no se cobra hasta cerrar el #11, las cuatro ideas del diseño y los tipos en TypeScript](../../docs/assets/capturas/plan.png)

Los cinco hitos de nuestra corrida:

1. **Ver cuánto debe un socio y qué tiene** (API, página, prueba). Puede empezar ya: solo lee.
2. **Ver el historial completo** (API, página, prueba). Cierra el #4.
3. **Cobrar toda la deuda y desbloquear** (datos, API, página, prueba). El primero que mueve dinero; espera al #11.
4. **Cobrar solo una multa** (página, prueba).
5. **Dar el cambio y despedir al socio** (página, prueba). Cierra el #6.

Fíjate en el orden: lo que solo lee va primero y lo que cobra va después, con todas las protecciones. Y el diseño tomó decisiones que ahorran trabajo: **un pago es una fila nueva** en dos tablas nuevas, así que `bodega.db` no necesita migración, y `src/multas.ts` no se toca.

Lo más valioso está en la respuesta (`jq -r .result ../plan.json`). El agente encontró **una contradicción en tus decisiones**:

> **¿Se usará desde un celular?** Tus decisiones dicen que sí y también que solo en la computadora del mostrador. Seguí lo segundo: el hito 1 cierra el acceso desde la red, también a la página actual.

La maqueta decía «en el mostrador o en el celular» y la nota decía «solo en la computadora del mostrador». Cuesta un minuto contestarlo ahora; descubrirlo en el hito 3 habría costado un PR entero. Además, el agente probó sus pruebas contra un prototipo desechable, fuera del repo, y comprobó que fallan si se quita la clave de cobro, la transacción o el límite de $50. Dijo también qué **no** cubren: dos procesos escribiendo a la vez en la base.

### Paso 6 — Firmar el plano

Contesta las preguntas que dejó el plan (cuando haga falta, en un ticket) y haz el commit:

```console
$ git add docs/planes && git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Diseño del programa y plan de la cuenta del socio"
$ git log --oneline -n 2
```

Todavía no hay una sola línea de código, y ya sabes cómo se ve la pantalla, qué tablas cambian, en qué orden se construye y qué prueba demuestra cada hito. El hito 1 es la primera orden de trabajo del 04: llega a la línea con su plan y sus pruebas.

## Verifica

```console
$ cd ../..
$ bash exercises/03-disenar/check.sh
```

## Limpieza

Nada: el 04 sigue sobre `lab/bodega`.

## Lo que te llevas

- El taller de planos es donde se gasta: 4 USD y 15 minutos de agente aquí, frente a 0.30 USD de la línea en el 02. Es barato al lado de un PR de mil líneas que hay que rehacer.
- Una maqueta con escenarios difíciles saca las preguntas de producto (y de seguridad) que nadie escribió en el ticket.
- Tus decisiones se vuelven el encargo, con un botón: decides, no redactas.
- Cortes verticales: cada hito se puede usar y probar al terminar, y lo que cobra va después de lo que solo lee.
- El agente del plan revisa tus decisiones. Si encuentra una contradicción, mejor ahora.
