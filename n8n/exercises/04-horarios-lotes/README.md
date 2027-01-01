# 04 · Horarios, paginación y lotes

> **Objetivo:** un workflow que trabaja solo, cada mañana: pide a la API todas las solicitudes pendientes aunque vengan en varias páginas, las procesa por lotes para no saturar la API y se puede repetir sin hacer daño.

**Tiempo:** 50 min · **Conceptos:** Schedule Trigger y zona horaria, dos disparadores en un workflow, paginación en HTTP Request (`$pageCount`, `$response`), Loop Over Items, Wait, límite de peticiones (429), idempotencia

Cada mañana, alguien de la oficialía de partes revisa las solicitudes «recibidas» y las marca como «turnadas» al área que toca. Hoy lo haces automático.

## Antes de empezar

Parte del 03: la API y n8n en la red `n8n-lab-red`. Reinicia la API: carga su versión con `PATCH` y vuelve a los datos de partida.

```console
$ podman start n8n-lab-api n8n-lab
n8n-lab-api
n8n-lab
$ podman restart n8n-lab-api
n8n-lab-api
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ bash exercises/04-horarios-lotes/check.sh --pre
```

## Pasos

### Paso 1 — Lo que ofrece la API: páginas y un límite

La lista de solicitudes viene **paginada**: cada respuesta trae una página y dice cuántas hay.

```console
$ curl -s -H 'X-API-Key: villa-2026' 'localhost:8080/api/solicitudes?estado=recibida&por_pagina=3&pagina=1' | jq -c '{pagina, paginas, total, folios: [.datos[].folio]}'
{"pagina":1,"paginas":3,"total":7,"folios":["OP-2026-0003","OP-2026-0005","OP-2026-0007"]}
$ curl -s -H 'X-API-Key: villa-2026' 'localhost:8080/api/solicitudes?estado=recibida&por_pagina=3&pagina=3' | jq -c '{pagina, paginas, total, folios: [.datos[].folio]}'
{"pagina":3,"paginas":3,"total":7,"folios":["OP-2026-0012"]}
```

```anatomia
curl -s -H 'X-API-Key: villa-2026' 'localhost:8080/api/solicitudes?estado=recibida&por_pagina=3&pagina=1' | jq -c '{pagina, paginas, total, folios: [.datos[].folio]}'
estado=recibida → primer parámetro de consulta (tras el `?`): filtra por estado
por_pagina=3 → cuántas solicitudes devuelve cada página (los parámetros se separan con `&`, y por eso la URL va entre comillas)
pagina=1 → cuál página pedir
jq -c '{pagina, paginas, total, folios: [.datos[].folio]}' → de la respuesta deja los datos de paginación y una lista con solo los folios
```

Para cambiar el estado de una solicitud se usa `PATCH`. Y como muchas APIs reales, esta acepta **pocas peticiones por segundo**; si te pasas, contesta `429 Too Many Requests`:

```console
$ for i in 1 2 3 4 5; do curl -s -o /dev/null -w '%{http_code} ' -H 'X-API-Key: villa-2026' -X PATCH localhost:8080/api/solicitudes/OP-2026-0003 -d '{"estado":"recibida"}'; done; echo
200 200 200 429 429
```

```anatomia
for i in 1 2 3 4 5; do curl -s -o /dev/null -w '%{http_code} ' -H 'X-API-Key: villa-2026' -X PATCH localhost:8080/api/solicitudes/OP-2026-0003 -d '{"estado":"recibida"}'; done; echo
for i in 1 2 3 4 5; do → repite lo que sigue 5 veces, con `i` valiendo 1, 2, … 5
-o /dev/null → tira el cuerpo de la respuesta
-w '%{http_code} ' → al terminar imprime solo el código HTTP (`-w`, *write-out*), con un espacio al final
-X PATCH → método PATCH: modifica parte de un recurso
-d '{"estado":"recibida"}' → el cambio que se envía
done; echo → cierra el ciclo y añade un salto de línea
```

Las páginas y los límites son lo normal en las APIs de cualquier sistema (un ERP, un CRM, la plataforma de un gobierno estatal). Un workflow que funciona con 10 registros y se rompe con 10 000 suele haber ignorado una de las dos cosas.

### Paso 2 — Dos disparadores: el horario y el manual

Crea un workflow llamado **Turnar recibidas** con dos disparadores:

- **Schedule Trigger** llamado **Cada día a las 8:00**: **Trigger Interval** *Days*, **Days Between Triggers** 1, **Trigger at Hour** *8am*;
- **Trigger manually** llamado **Al pulsar Ejecutar**, para probarlo cuando quieras sin esperar a mañana.

Los dos se conectan al mismo nodo siguiente. La hora se interpreta en la zona de `GENERIC_TIMEZONE`, que pusiste en el 01: sin ella, «las 8:00» serían las de Nueva York.

### Paso 3 — Todas las páginas: paginación

Añade un **HTTP Request** llamado **Pedir recibidas**, conectado a los dos disparadores:

| Parámetro | Valor |
|---|---|
| **URL** | `http://n8n-lab-api:8080/api/solicitudes` |
| **Send Query Parameters** | `estado` = `recibida`, `por_pagina` = `3` |
| **Send Headers** | `X-API-Key` = `villa-2026` |
| *Options* → **Pagination** | **Pagination Mode** *Update a Parameter in Each Request*; parámetro **Query** `pagina` = `{{ $pageCount + 1 }}`; **Pagination Complete When** *Other*, **Complete Expression** `{{ $response.body.pagina >= $response.body.paginas }}` |

`$pageCount` es el número de páginas ya pedidas (empieza en 0), y `$response` es la última respuesta. Ejecuta el paso: salen **3 items**, uno por página. `por_pagina` = 3 es pequeño a propósito para que se vea; en la vida real usarías el máximo que permita la API.

### Paso 4 — Una por solicitud

Añade un **Split Out** llamado **Una por solicitud**, sobre el campo `datos`. Salen las **7** solicitudes recibidas, ya juntas aunque llegaran en tres páginas.

### Paso 5 — El problema: demasiado rápido

Prueba lo directo: conecta un **HTTP Request** llamado **Turnar** después de **Una por solicitud**:

| Parámetro | Valor |
|---|---|
| **Method** | PATCH |
| **URL** | `http://n8n-lab-api:8080/api/solicitudes/{{ $json.folio }}` |
| **Send Headers** | `X-API-Key` = `villa-2026` |
| **Send Body** | JSON, *Using JSON*: `{"estado": "turnada"}` |

Ejecuta el workflow. **Turnar** falla con *The service is receiving too many requests from you*: n8n mandó las 7 peticiones casi a la vez. Mira cómo quedó la API:

```console
$ curl -s -H 'X-API-Key: villa-2026' 'localhost:8080/api/solicitudes?estado=recibida' | jq -c '{total, quedan: [.datos[].folio]}'
{"total":4,"quedan":["OP-2026-0009","OP-2026-0010","OP-2026-0011","OP-2026-0012"]}
```

Tres se turnaron y cuatro no: el proceso quedó **a medias**. En un sistema real es lo peor que puede pasar. Por suerte, este workflow es **idempotente**: solo pide las que siguen «recibidas», así que volver a ejecutarlo termina el trabajo sin repetir nada. Diseña siempre así: que repetir una ejecución sea seguro.

Vuelve a los datos de partida:

```console
$ podman restart n8n-lab-api
n8n-lab-api
```

### Paso 6 — Por lotes, con pausa: Loop Over Items

Desconecta **Turnar** y mete entre **Una por solicitud** y **Turnar** un **Loop Over Items (Split in Batches)** llamado **De 3 en 3**, con **Batch Size** 3. Tiene dos salidas:

- **loop**: cada lote de 3. Conéctala a **Turnar**; después de **Turnar**, un **Wait** llamado **Esperar 1 s** (**Resume** *After Time Interval*, **Wait Amount** 1, **Wait Unit** *Seconds*), y la salida del **Wait** de vuelta a la entrada de **De 3 en 3**;
- **done**: cuando ya no quedan lotes, sale todo lo procesado. Conéctala a un **Summarize** llamado **Resumen**: *Count* de `folio`, dividido por `estado`.

```text
                                                          ┌──── loop ───► Turnar ─► Esperar 1 s ──┐
 Cada día a las 8:00 ─┐                                   │                                       │
                      ├─► Pedir recibidas ─► Una por ─► De 3 en 3 ◄─────────────────────────────────┘
 Al pulsar Ejecutar ──┘     (3 páginas)      solicitud    └──── done ───► Resumen
                                             (7 items)
```

Ejecuta: **Turnar** se ejecuta 3 veces (3, 3 y 1 *items*) y **Resumen** da `{"count_folio": 7, "estado": "turnada"}`. Tarda unos segundos más, y no falla. Ejecútalo otra vez: **Una por solicitud** saca 0 *items* y no pasa nada. Eso es la idempotencia del paso 5 funcionando.

### Paso 7 — Publicar: que ocurra solo

Guarda y pulsa **Publish**. Un workflow con horario solo se dispara solo si está **publicado**; el disparador manual sigue sirviendo para probarlo. Mañana a las 8:00 verás la ejecución en la pestaña **Executions**.

Antes de publicar algo que corre solo, contesta tres preguntas: ¿qué pasa si falla a la mitad? (aquí, nada: es idempotente); ¿quién se entera si falla? (lo resuelves en el 09); ¿qué pasa si lo ejecutas dos veces? (aquí, nada).

## Verifica

```console
$ bash exercises/04-horarios-lotes/check.sh
```

El check **reinicia la API** a sus datos de partida, ejecuta tu workflow dos veces y comprueba que no queda ninguna solicitud «recibida».

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ La oficialía no abre en fin de semana: haz que el horario sea de lunes a viernes a las 8:00.
2. ⭐⭐ Sin Loop Over Items: consigue lo mismo con una opción del propio nodo **Turnar**. ¿Por qué una pausa de exactamente 1000 ms a veces no basta?
3. ⭐⭐ Vuelve a la versión del paso 5 y activa **Retry On Fail** en **Turnar** (en *Settings*), con 5 intentos y 1000 ms entre ellos. ¿Funciona? Mira `podman logs n8n-lab-api` para entender por qué.
4. ⭐⭐⭐ Las urgentes no pueden esperar a mañana: un segundo workflow que cada hora, de 9:00 a 18:00 en días laborables, turne solo las de prioridad `alta`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** **Trigger Interval** *Custom (Cron)*. Una expresión cron tiene cinco campos: minuto, hora, día del mes, mes y día de la semana.
- **2.** *Options* de HTTP Request → **Batching**. Piensa en cómo cuenta la API: «3 en el último segundo».
- **3.** Cuenta cuántos `PATCH` llegan en cada segundo. ¿Qué reintenta n8n, el *item* que falló o el nodo entero?
- **4.** Copia el workflow (*Duplicate*) y cambia el filtro de la consulta y el horario. Cron admite rangos: `9-18`, `1-5`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Despublica **Turnar recibidas** si no quieres que corra cada mañana en tu laboratorio (botón junto a **Publish**). Para pararlo todo:

```console
$ podman stop n8n-lab n8n-lab-api
n8n-lab
n8n-lab-api
```

## Resumen

| Pieza | Para qué |
|---|---|
| Schedule Trigger | Ejecutar a una hora o cada cierto tiempo; solo si está publicado |
| Trigger manually junto al horario | Probar sin esperar (y poder ejecutarlo desde la CLI) |
| HTTP Request → **Pagination** | Pedir todas las páginas: `$pageCount`, `$response` |
| Loop Over Items | Procesar por lotes; salida **loop** para cada lote, **done** al terminar |
| Wait | Pausar entre lotes para respetar el límite de la API |
| Idempotencia | Que repetir una ejecución sea seguro: pedir solo lo pendiente |
