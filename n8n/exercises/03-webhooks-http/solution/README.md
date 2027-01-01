# Soluciones · 03

**Los dos workflows de la guía** están en [`consultar-folio.json`](consultar-folio.json) y [`recibir-solicitud.json`](recibir-solicitud.json). Para importarlos y publicarlos de una vez (sobrescriben los que tengan el mismo id):

```console
$ bash scripts/importa-solucion.sh 03
Successfully imported 1 workflow.
  publicado: Consultar folio
Successfully imported 1 workflow.
  publicado: Recibir solicitud
```

Las soluciones de los retos están en [`retos/`](retos/). Se importan igual, con `podman cp` y `n8n import:workflow`, y se publican desde el editor.

**1.** Con el folio que te devolvió el paso 7:

```console
$ curl -s 'localhost:5678/webhook/folio?folio=OP-2026-0013'
```

**2. Un área que no existe.** Con el workflow de la guía, la API contesta 422, **Registrar en la API** lo trata como un error y el workflow se detiene sin llegar a ningún Respond to Webhook. n8n contesta entonces por su cuenta:

```text
{"message":"Error in workflow"}
HTTP 500
```

Para la página del municipio, un 500 quiere decir «el servidor falló» y no le dice al ciudadano qué corregir. Solución ([`retos/2-recibir-solicitud.json`](retos/2-recibir-solicitud.json)): en **Registrar en la API**, las mismas opciones que en el paso 4 (**Include Response Headers and Status** y **Never Error**), y en **Responder folio**:

- **Response Code:** `{{ $json.statusCode }}`;
- **Response Body:** `{{ $json.statusCode == 201 ? { folio: $json.body.folio, mensaje: 'Recibimos tu solicitud con el folio ' + $json.body.folio } : $json.body }}`.

```console
$ curl -s -i -X POST localhost:5678/webhook/solicitudes -H 'Content-Type: application/json' -d '{"nombre":"Lucía Fernández","colonia":"Centro","tipo":"Bache","area":"XYZ"}' | grep -E '^HTTP|error'
HTTP/1.1 422 Unprocessable Entity
{"error":"Área desconocida: XYZ"}
```

Ojo: con **Include Response Headers and Status**, la respuesta de la API ya no está en `$json` sino en `$json.body`. En el 09 verás otra forma de manejar errores: la salida de error de cada nodo.

**3. Minimizar los datos.** En **Responder** ([`retos/3-consultar-folio.json`](retos/3-consultar-folio.json)):

```text
{{ $json.statusCode == 200 ? { folio: $json.body.folio, estado: $json.body.estado, area: $json.body.area, fecha: $json.body.fecha } : $json.body }}
```

```console
$ curl -s 'localhost:5678/webhook/folio?folio=OP-2026-0002'
{"folio":"OP-2026-0002","estado":"turnada","area":"AGU","fecha":"2026-12-01"}
$ curl -s -i 'localhost:5678/webhook/folio?folio=OP-2026-9999' | grep -E '^HTTP|error'
HTTP/1.1 404 Not Found
{"error":"No existe el folio OP-2026-9999"}
```

Sobre los folios consecutivos: cualquiera puede recorrer `0001`, `0002`, `0003`… y saber cuántas solicitudes hay, de qué tipo y en qué estado. Si eso importa, la consulta pública debería pedir un segundo dato que solo tenga el ciudadano (un código que se le da en el acuse) o usar un identificador aleatorio. Es una conversación para tener con el cliente **antes** de publicar el servicio.

**4. Una lista recortada.** [`retos/4-listar-areas.json`](retos/4-listar-areas.json): **GET /areas** → **Pedir áreas** (HTTP Request a `/api/areas`) → **Solo clave y nombre** (Edit Fields, sin **Include Other Input Fields**) → **Responder lista** (Respond to Webhook, **Respond With** *All Incoming Items*).

```console
$ curl -s localhost:5678/webhook/areas | jq -c .
[{"clave":"OBR","nombre":"Obras Públicas"},{"clave":"AGU","nombre":"Agua Potable"},{"clave":"ALU","nombre":"Alumbrado Público"},{"clave":"TES","nombre":"Tesorería"},{"clave":"DUR","nombre":"Desarrollo Urbano"}]
```

Cuando una API contesta con una lista JSON, HTTP Request saca **un *item* por elemento**: aquí, 5. Por eso **Solo clave y nombre** trabaja 5 veces, y por eso hace falta *All Incoming Items*: con la opción por defecto (*First Incoming Item*), el webhook devolvería solo Obras Públicas.
