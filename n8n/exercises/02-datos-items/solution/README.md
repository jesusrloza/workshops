# Soluciones · 02

**El workflow completo** está en [`clasificar-solicitudes.json`](clasificar-solicitudes.json). Para importarlo (si ya tienes uno con el mismo nombre, el check revisará el primero que encuentre):

```console
$ podman cp exercises/02-datos-items/solution/clasificar-solicitudes.json n8n-lab:/tmp/
$ podman exec n8n-lab n8n import:workflow --input=/tmp/clasificar-solicitudes.json
```

**1.** Un campo `colonia` con el valor `{{ $json.ciudadano.colonia.toUpperCase() }}`. Para el primer *item* da `EL MIRADOR`.

**2.** **Datos útiles** recibe **1 item**, el que tiene la lista entera en `solicitudes`. Ese *item* no tiene `folio` ni `ciudadano`, así que todas las expresiones dan vacío:

```json
{
  "folio": null,
  "tipo": null,
  "area": null,
  "prioridad": null,
  "nombre": null,
  "resumen": " ·  · "
}
```

Es el error más típico con n8n: una API devuelve `{ "datos": [ … ] }` y se trabaja sobre ella como si fueran varios *items*. Cuando una expresión salga vacía, mira primero cuántos *items* entran al nodo y qué forma tienen.

**3.** El IF saca 0 *items* por *true* y 6 por *false*. **Semáforo rojo** **no se ejecuta**: un nodo sin *items* de entrada no hace nada (en el editor se queda gris). **Juntar**, en modo *Append*, saca los 6 que le llegan por la otra entrada, y **Contar por semáforo** da un solo grupo: `{ "count_folio": 6, "semaforo": "verde" }`.

Recuérdalo para cuando una rama envíe correos: si no le llegan *items*, no se envía nada, y eso suele ser justo lo que quieres.

**4.** Está en [`retos/4-por-area.json`](retos/4-por-area.json). El Switch, en modo **Rules**, tiene dos reglas (`{{ $json.area }}` *is equal to* `AGU`, y lo mismo con `OBR`), con **Rename Output** para que cada salida lleve el nombre del área, y en *Options* **Fallback Output** → **Extra Output**. Salen:

| Salida | *Items* |
|---|---|
| AGU | 2 (`OP-2026-0021`, `OP-2026-0025`) |
| OBR | 1 (`OP-2026-0023`) |
| Fallback | 3 (`OP-2026-0022`, `OP-2026-0024`, `OP-2026-0026`) |

IF sirve para un sí o no; Switch, para repartir entre varios caminos. Sin la salida extra, las solicitudes que no cumplen ninguna regla se pierden sin avisar.
