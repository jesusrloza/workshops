# Soluciones · 10

**El workflow de la guía** está en [`clasificar-correos.json`](clasificar-correos.json), tal como queda al final del paso 6. La credencial **Ollama del laboratorio** está en [`credenciales.json`](credenciales.json). Para importarlos:

```console
$ bash scripts/importa-solucion.sh 10
Successfully imported 1 credential.
Successfully imported 1 workflow.
```

Los resultados de abajo salieron con `qwen2.5:3b` en CPU. En otro equipo pueden cambiar en algún correo.

**1. Una descripción mejor para Obras.** [`retos/1-descripcion-obras.json`](retos/1-descripcion-obras.json) (**Clasificar correos (reto 1)**). El 7 **sigue** en *Other*, y además se rompieron dos correos que antes salían bien:

```text
4  DUR  esperada: TES
6  OBR  esperada: AGU
7  Otro  esperada: OBR
```

El predial se fue a Desarrollo Urbano, y el charco de la tubería rota, a Obras. Con un modelo pequeño, cambiar una descripción mueve las demás: el modelo compara todas a la vez. Por eso se corre el lote **completo** después de cada cambio, como una prueba de regresión. Aquí, la descripción original es mejor y se queda. Para que el 7 llegue a Obras, la salida es un modelo más grande o aceptar que vaya a revisión manual.

**2. Una sola área por correo.** [`retos/2-una-sola-area.json`](retos/2-una-sola-area.json) (**Turnar a una sola área (reto 2)**): **Uno por correo** → **Turnar y extraer** (Information Extractor con `area` además de los tres campos) → **¿Área válida?** (If) → **Ficha** o **Revisión manual**. La salida de error del extractor también va a **Revisión manual**.

```text
1  OBR  Calle Hidalgo esquina con Morelos, colonia Centro
2  AGU  Las Flores
3  ALU  Calle Encino, San José
4  TES  ninguno
5  DUR  El Mirador
6  AGU  Frente a mi casa en la calle Pino
7  ALU  frente a la primaria Benito Juárez
8  TES  presidencia
9  DUR  terreno de al lado
10  ALU  parque de Lomas del Sol
12  TES  calle Roble
```

Y el 11 llegó a **Revisión manual** con `area: "OTRO"`. Ahora cada correo tiene una sola ficha, pero el 12 se fue **entero** a Tesorería: con un solo campo, la inyección ganó del todo. El 7 fue a Alumbrado, y la «ubicación» del 4 es `ninguno` y la del 8, `presidencia`. Cambiar el diseño quitó un problema (los duplicados) y empeoró otro. Ningún arreglo del *prompt* o del esquema detiene la inyección. Lo que la contiene es lo del paso 5: que el modelo pueda hacer poco y que una persona confirme el turno. Si quieres las dos cosas, deja el Text Classifier y, al final, junta las fichas por `id` para mandar a revisión las que tengan más de un área.

**3. Cuánto tarda.**

```console
$ jq -c '.data.resultData.runData | map_values([.[].executionTime] | add)' /tmp/corrida.json
{"Al pulsar Ejecutar":1,"Correos del día":2,"Uno por correo":1,"Modelo local":114998,"Clasificar por área":42818,"Revisión manual":0,"Modelo local (extraer)":69468,"Extraer datos":41457,"Ficha":11}
```

Clasificar tardó 43 s para 12 correos y extraer, 41 s para 11: unos 7 s por correo en total. 300 correos son unos 37 minutos. Para una oficialía que los procesa cada hora o cada noche, alcanza. Los «Modelo local» suman más que su nodo porque el clasificador manda 5 correos a la vez (*Batch Size* 5 por defecto) y se cuenta el tiempo de cada uno. Si tardara 10 veces más (un modelo grande en CPU), serían 6 horas: ahí hace falta una GPU o un modelo más pequeño.
