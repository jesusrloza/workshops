# 03 · Webhooks y HTTP: hablar con otros sistemas

> **Objetivo:** que n8n reciba peticiones (Webhook) y llame a otros sistemas (HTTP Request). Construirás dos servicios para la ciudadanía de Villa Ejemplo, consultar el estado de un folio y registrar una solicitud nueva, y cerrarás un fallo de seguridad por el camino.

**Tiempo:** 60 min · **Conceptos:** red de Podman y DNS entre contenedores, API REST, cabecera `X-API-Key`, Webhook, URL de prueba y de producción, publicar, HTTP Request, Respond to Webhook, códigos HTTP, validar la entrada

## Antes de empezar

```console
$ bash exercises/03-webhooks-http/check.sh --pre
```

## Pasos

### Paso 1 — La API de la dependencia

Villa Ejemplo tiene un sistema de trámites con una API REST. En el laboratorio es un servidor pequeño ([`lab/api/server.js`](../../lab/api/server.js), con datos sintéticos en `datos.json`) que corre con el `node` que ya trae la imagen de n8n: no hay que bajar nada.

Crea una red para el laboratorio y arranca la API en ella:

```console
$ podman network create n8n-lab-red
n8n-lab-red
$ podman run -d --name n8n-lab-api --network n8n-lab-red -p 127.0.0.1:8080:8080 -v ./lab/api:/api:ro,Z --entrypoint node docker.io/n8nio/n8n:3.5.6 /api/server.js
8f119ed2f6df64108412d8f287bddecb25b6ddcfec0450afb387352bd5ff1987
$ podman logs n8n-lab-api
API de Villa Ejemplo en el puerto 8080
```

```anatomia
podman run -d --name n8n-lab-api --network n8n-lab-red -p 127.0.0.1:8080:8080 -v ./lab/api:/api:ro,Z --entrypoint node docker.io/n8nio/n8n:3.5.6 /api/server.js
--network n8n-lab-red → conecta el contenedor a la red creada arriba; ahí los contenedores se encuentran por nombre
-v ./lab/api:/api:ro,Z → monta la carpeta `lab/api` del repo en `/api`: `ro` (*read-only*) la deja de solo lectura y `Z` etiqueta el archivo para SELinux
--entrypoint node → cambia el programa con el que arranca la imagen: en lugar de n8n, corre `node`
docker.io/n8nio/n8n:3.5.6 → la misma imagen de n8n, que ya trae Node.js
/api/server.js → el argumento que recibe `node`: el script de la API de práctica
```

Explórala desde tu máquina. Todo lo que cuelga de `/api/` pide una clave en la cabecera `X-API-Key`:

```console
$ curl -s localhost:8080/api/areas
{
  "error": "Falta la cabecera X-API-Key o no es válida"
}
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/areas | jq -c '.[] | {clave, nombre}'
{"clave":"OBR","nombre":"Obras Públicas"}
{"clave":"AGU","nombre":"Agua Potable"}
{"clave":"ALU","nombre":"Alumbrado Público"}
{"clave":"TES","nombre":"Tesorería"}
{"clave":"DUR","nombre":"Desarrollo Urbano"}
$ curl -s -H 'X-API-Key: villa-2026' 'localhost:8080/api/solicitudes?area=AGU' | jq -c '{total, folios: [.datos[].folio]}'
{"total":3,"folios":["OP-2026-0002","OP-2026-0005","OP-2026-0009"]}
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes/OP-2026-0002
{
  "id": 2,
  "folio": "OP-2026-0002",
  "fecha": "2026-12-01",
  "tipo": "Fuga de agua",
  "area": "AGU",
  "prioridad": "alta",
  "estado": "turnada",
  "ciudadano": {
    "nombre": "Pedro Ruiz",
    "colonia": "Las Flores"
  }
}
```

```anatomia
curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/areas | jq -c '.[] | {clave, nombre}'
-H 'X-API-Key: villa-2026' → agrega una cabecera; esta API pide su llave ahí
jq -c → `-c` imprime cada resultado en una sola línea (*compact*)
.[] → recorre cada elemento de la lista
{clave, nombre} → de cada uno deja solo esos dos campos
```

| Petición | Qué hace |
|---|---|
| `GET /api/areas` | Las áreas, con su correo y su plazo en días |
| `GET /api/solicitudes` | Lista paginada; filtros `estado`, `area`, `prioridad`; `pagina` y `por_pagina` |
| `GET /api/solicitudes/OP-AAAA-NNNN` | Una solicitud, o 404 |
| `POST /api/solicitudes` | Registra una: pide `nombre`, `colonia`, `tipo` y `area`; da 201 con el folio, o 422 |

Los datos viven en memoria: si reinicias `n8n-lab-api`, vuelve a los de `datos.json`.

### Paso 2 — n8n en la misma red

n8n tiene que llegar a la API. Se habla de contenedor a contenedor dentro de una red de Podman, y para meter `n8n-lab` en ella lo vuelves a crear (lo de dentro sigue en el volumen, como viste en el 01):

```console
$ podman rm -f n8n-lab
n8n-lab
$ podman run -d --name n8n-lab --network n8n-lab-red -p 127.0.0.1:5678:5678 -v n8n-lab-datos:/home/node/.n8n -e GENERIC_TIMEZONE=America/Mexico_City -e TZ=America/Mexico_City -e N8N_DIAGNOSTICS_ENABLED=false docker.io/n8nio/n8n:3.5.6
e15e54c31dca2876f91c1f7eb09ae9e4a8d5796c66dfe911d7d4c9fd42c45192
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ podman exec n8n-lab wget -qO- http://n8n-lab-api:8080/salud
{
  "estado": "ok"
}
$ podman exec n8n-lab wget -qO- http://localhost:8080/salud
wget: can't connect to remote host (127.0.0.1): Connection refused
```

```anatomia
podman exec n8n-lab wget -qO- http://n8n-lab-api:8080/salud
wget → cliente HTTP de línea de comandos que ya trae la imagen de n8n
-qO- → `-q` silencia mensajes y `-O-` escribe lo descargado en la salida estándar (el `-` significa «la pantalla») en lugar de un archivo
http://n8n-lab-api:8080/salud → la dirección usa el **nombre del contenedor**: por eso la red `n8n-lab-red` resuelve el nombre
```

Dentro del contenedor de n8n, `localhost` es **el propio contenedor**, no tu máquina ni la API. En una red de Podman, cada contenedor encuentra a los demás **por su nombre**. Es el error número uno al conectar n8n con otros servicios: en n8n, la API es `http://n8n-lab-api:8080`.

### Paso 3 — Un webhook: n8n recibe peticiones

Crea un workflow llamado **Consultar folio**. Como primer paso, elige un nodo **Webhook** y llámalo **GET /folio**:

| Parámetro | Valor |
|---|---|
| **HTTP Method** | GET |
| **Path** | `folio` |
| **Respond** | Using 'Respond to Webhook' Node |

Arriba del nodo hay dos URL:

- **Test URL** (`/webhook-test/folio`): solo funciona mientras el editor está escuchando. Pulsa **Execute step**: el nodo queda en *Listening for test event*. Si en ese momento lo llamas, la petición aparece en el editor y puedes construir los nodos siguientes con datos reales:

  ```text
  curl -s 'localhost:5678/webhook-test/folio?folio=OP-2026-0002'
  ```

- **Production URL** (`/webhook/folio`): la que funciona siempre, una vez que **publicas** el workflow (paso 5).

Hazlo con la URL de prueba y mira la salida del Webhook: los parámetros de la URL llegan en `query`, así que el folio está en `{{ $json.query.folio }}`. También vienen `headers` y, en un POST, `body`.

### Paso 4 — HTTP Request: n8n llama a la API

Añade un nodo **HTTP Request** llamado **Buscar en la API**:

| Parámetro | Valor |
|---|---|
| **Method** | GET |
| **URL** | `http://n8n-lab-api:8080/api/solicitudes/{{ $json.query.folio }}` |
| **Send Headers** | activado: **Name** `X-API-Key`, **Value** `villa-2026` |
| *Options* → **Response** | activa **Include Response Headers and Status** y **Never Error** |

Con esas dos opciones, el nodo no se detiene si la API contesta un error (un 404, por ejemplo): devuelve un *item* con `statusCode`, `headers` y `body`, y tú decides qué hacer. La clave escrita en el nodo es provisional: en el 06 pasará a una **credencial** cifrada.

### Paso 5 — Responder y publicar

Añade un **Respond to Webhook** llamado **Responder**:

| Parámetro | Valor |
|---|---|
| **Respond With** | JSON |
| **Response Body** | `{{ $json.body }}` |
| *Options* → **Response Code** | `{{ $json.statusCode }}` |

Así, el webhook devuelve lo que contestó la API, con el mismo código. Guarda y pulsa **Publish**. Guardar y publicar son cosas distintas: lo guardado es tu borrador; lo publicado es lo que atiende la URL de producción. Cada cambio que quieras poner en servicio hay que volver a publicarlo.

```console
$ curl -s 'localhost:5678/webhook/folio?folio=OP-2026-0002'
{"id":2,"folio":"OP-2026-0002","fecha":"2026-12-01","tipo":"Fuga de agua","area":"AGU","prioridad":"alta","estado":"turnada","ciudadano":{"nombre":"Pedro Ruiz","colonia":"Las Flores"}}
$ curl -s -i 'localhost:5678/webhook/folio?folio=OP-2026-9999' | grep -E '^HTTP|error'
HTTP/1.1 404 Not Found
{"error":"No existe el folio OP-2026-9999"}
```

```anatomia
curl -s -i 'localhost:5678/webhook/folio?folio=OP-2026-9999' | grep -E '^HTTP|error'
-i → incluye en la salida la línea de estado y las cabeceras de la respuesta
'localhost:5678/webhook/folio?folio=OP-2026-9999' → entre comillas, para que la shell no interprete el `?`; lo que va tras él es un parámetro de consulta (*query string*)
grep -E '^HTTP|error' → deja la línea de estado (`^` es «al inicio de la línea») y las líneas que mencionan `error`
```

Las llamadas a la URL de producción no se ven en el lienzo: búscalas en la pestaña **Executions** del workflow.

### Paso 6 — Un fallo de seguridad

¿Qué pasa si alguien llama sin el parámetro `folio`?

```console
$ curl -s localhost:5678/webhook/folio | jq '{total, primeros: [.datos[:2][]? | .ciudadano]}'
{
  "total": 12,
  "primeros": [
    {
      "nombre": "Laura Méndez",
      "colonia": "Centro"
    },
    {
      "nombre": "Pedro Ruiz",
      "colonia": "Las Flores"
    }
  ]
}
```

```anatomia
curl -s localhost:5678/webhook/folio | jq '{total, primeros: [.datos[:2][]? | .ciudadano]}'
{total, primeros: → objeto nuevo: copia `total` y crea la clave `primeros`
.datos[:2] → los dos primeros elementos de la lista `datos` (una rebanada)
[]? → recorre cada uno; el `?` evita el error si `datos` no existe, como en una respuesta de error
| .ciudadano → de cada elemento toma solo `ciudadano`; los corchetes externos los juntan en una lista
```

Acabas de publicar en internet **la lista entera de solicitudes, con nombres y colonias**. La URL quedó en `…/api/solicitudes/` y la API, con su clave (que pone n8n), contestó con la lista. El webhook no pide clave: actúa con los permisos de n8n para cualquiera que lo llame.

La regla: **valida todo lo que entra por un webhook antes de usarlo**. Entre **GET /folio** y **Buscar en la API** añade un **If** llamado **¿Folio válido?**:

- condición: `{{ $json.query.folio }}`, **String → matches regex**, `^OP-\d{4}-\d{4}$`;
- en la salida *false*, un **Respond to Webhook** llamado **Responder folio no válido**: JSON `{"error": "Folio no válido. Formato: OP-AAAA-NNNN"}` y **Response Code** 400.

Guarda, **publica** otra vez y prueba:

```console
$ curl -s -i localhost:5678/webhook/folio | grep -E '^HTTP|error'
HTTP/1.1 400 Bad Request
{"error":"Folio no válido. Formato: OP-AAAA-NNNN"}
```

La expresión regular, con `^` y `$`, acepta exactamente un folio y nada más: ni vacío ni trucos como `OP-2026-0002/../..`.

### Paso 7 — Recibir una solicitud: POST

Crea otro workflow, **Recibir solicitud**, para que la página web del municipio registre solicitudes:

```text
 POST /solicitudes ─► ¿Datos completos? ─true──► Registrar en la API ─► Responder folio         (201)
                                        └false─► Responder faltan datos                        (422)
```

| Nodo | Tipo | Configuración |
|---|---|---|
| **POST /solicitudes** | Webhook | **HTTP Method** POST, **Path** `solicitudes`, **Respond** Using 'Respond to Webhook' Node |
| **¿Datos completos?** | If | Cuatro condiciones **String → is not empty**: `{{ $json.body.nombre }}`, `{{ $json.body.colonia }}`, `{{ $json.body.tipo }}` y `{{ $json.body.area }}`, unidas con **AND** |
| **Registrar en la API** | HTTP Request | **Method** POST, **URL** `http://n8n-lab-api:8080/api/solicitudes`, la cabecera `X-API-Key`, **Send Body** activado, **Body Content Type** JSON, **Specify Body** Using JSON, **JSON** `{{ JSON.stringify($json.body) }}` |
| **Responder folio** | Respond to Webhook | JSON `{{ { folio: $json.folio, mensaje: 'Recibimos tu solicitud con el folio ' + $json.folio } }}`, **Response Code** 201 |
| **Responder faltan datos** | Respond to Webhook | JSON `{"error": "Faltan datos: nombre, colonia, tipo y area son obligatorios"}`, **Response Code** 422 |

Guarda, publica y prueba:

```console
$ curl -s -X POST localhost:5678/webhook/solicitudes -H 'Content-Type: application/json' -d '{"nombre":"Lucía Fernández","colonia":"Centro","tipo":"Bache","area":"OBR"}'
{"folio":"OP-2026-0013","mensaje":"Recibimos tu solicitud con el folio OP-2026-0013"}
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes/OP-2026-0013 | jq -c '{folio, estado, ciudadano}'
{"folio":"OP-2026-0013","estado":"recibida","ciudadano":{"nombre":"Lucía Fernández","colonia":"Centro"}}
$ curl -s -i -X POST localhost:5678/webhook/solicitudes -H 'Content-Type: application/json' -d '{"nombre":"Lucía Fernández","tipo":"Bache"}' | grep -E '^HTTP|error'
HTTP/1.1 422 Unprocessable Entity
{"error":"Faltan datos: nombre, colonia, tipo y area son obligatorios"}
```

Si ya registraste otras solicitudes, tu folio será otro. Con esto tienes el patrón de casi cualquier integración: **recibir, validar, llamar a otro sistema y contestar**.

## Verifica

```console
$ bash exercises/03-webhooks-http/check.sh
```

El check llama a tus dos webhooks como lo haría la página del municipio. Registra una solicitud de prueba a nombre de «Prueba Check».

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Consulta con **Consultar folio** la solicitud que registraste en el paso 7.
2. ⭐⭐ Registra una solicitud con `"area": "XYZ"`. ¿Qué contesta el webhook y por qué? Haz que devuelva el 422 de la API con su mensaje.
3. ⭐⭐ **Consultar folio** devuelve el nombre y la colonia de quien hizo la solicitud a cualquiera que sepa un folio, y los folios son consecutivos. Haz que solo devuelva `folio`, `estado`, `area` y `fecha`, sin estropear la respuesta 404.
4. ⭐⭐⭐ Un webhook `GET /areas` que devuelva la lista de áreas con su `clave` y `nombre`, pero sin el correo ni el plazo.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** `curl -s 'localhost:5678/webhook/folio?folio=…'`.
- **2.** Mira la ejecución fallida en **Executions**. Lo que hiciste en el paso 4 con **Buscar en la API** sirve también aquí.
- **3.** En el **Response Body**, una expresión con `? :` según `$json.statusCode`. Piensa también en si los folios consecutivos son un problema.
- **4.** Webhook → HTTP Request → un nodo que se quede con dos campos → ¿cómo devuelves **todos** los *items* en una respuesta? Mira **Respond With** en Respond to Webhook.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

El 04 sigue con la API y los dos workflows. Para pararlo todo hasta la próxima sesión:

```console
$ podman stop n8n-lab n8n-lab-api
n8n-lab
n8n-lab-api
```

Para volver: `podman start n8n-lab-api n8n-lab`.

## Resumen

| Pieza | Para qué |
|---|---|
| `--network n8n-lab-red` | Que los contenedores se encuentren por su nombre |
| Webhook | Recibir peticiones; **Test URL** mientras construyes, **Production URL** al publicar |
| HTTP Request | Llamar a una API; **Never Error** + **Include Response Headers and Status** para manejar los errores tú |
| Respond to Webhook | Decidir qué contesta el webhook y con qué código |
| If con **matches regex** | Validar lo que entra antes de usarlo |
| Publish | Poner en servicio lo guardado; cada cambio se vuelve a publicar |
