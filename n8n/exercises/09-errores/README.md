# 09 · Errores y robustez

> **Objetivo:** que la captura de ventanilla del 08 aguante el mundo real. Que un fallo **avise** por correo en vez de pasar en silencio. Que una fila mala no tumbe el archivo entero. Y que reenviar un archivo **no duplique** nada, aunque la primera vez fallara a medias.

**Tiempo:** 60 min · **Conceptos:** Error Trigger y *Error workflow*, estado a medias, *Retry On Fail* y por qué puede empeorar las cosas, *On Error → Continue (using error output)*, Merge *Append*, idempotencia, `Idempotency-Key`

Un workflow que funciona con el archivo de prueba aún no está terminado. Hay que preguntarse qué pasa cuando la API está caída, cuando una fila trae un dato imposible o cuando alguien envía dos veces lo mismo. Este ejercicio provoca esos fallos a propósito y arregla cada uno.

## Antes de empezar

Se parte de **Captura de ventanilla** tal como quedó en el 08, y de Mailpit (el 06):

```console
$ podman start n8n-lab-api n8n-lab n8n-lab-mail
n8n-lab-api
n8n-lab
n8n-lab-mail
$ podman restart n8n-lab-api
n8n-lab-api
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ bash exercises/09-errores/check.sh --pre
```

## Pasos

### Paso 1 — Un workflow que avisa de los fallos

Crea un workflow llamado **Avisar fallos**:

1. **Cuando falle un workflow**: nodo **Error Trigger**. Se dispara cuando falla **otro** workflow que lo tenga asignado (paso 2).
2. **Correo a soporte**: **Send Email** con la credencial **Correo de la oficialía**, de `n8n@villa-ejemplo.example` a `soporte@villa-ejemplo.example`, sin la firma de n8n (*Append n8n Attribution* desactivado):

   | Parámetro | Valor |
   |---|---|
   | **Subject** | `Falló «{{ $json.workflow.name }}»` |
   | **Text** | el cuerpo de abajo |

```text
Falló el workflow «{{ $json.workflow.name }}» (ejecución {{ $json.execution.id }}, modo {{ $json.execution.mode }}).

Nodo: {{ $json.execution.lastNodeExecuted }}
Error: {{ $json.execution.error.message }}
{{ $json.execution.error.description ?? '' }}

Detalle: {{ $json.execution.url }}
```

Si pulsas **Execute workflow** en el editor, el Error Trigger se inventa un fallo de ejemplo (*Example Workflow*) para que pruebes el correo.

**Publícalo.** Parece raro publicar algo que no tiene webhook ni horario, pero sin publicarlo n8n no lo llama. Lo dice en el log del contenedor (`podman logs n8n-lab`):

```text
Calling Error Workflow for "…". Workflow "…" is not active and cannot be executed
```

### Paso 2 — Asignarlo y provocar un fallo

En **Captura de ventanilla**: menú **…** → **Settings** → **Error workflow (to notify when this one errors)** → **Avisar fallos**. Guarda y publica.

Envía una petición sin el campo `archivo`. **Leer CSV** no encuentra nada que leer y la ejecución falla:

```console
$ curl -s -w ' %{http_code}\n' -F otro=@exercises/09-errores/captura-con-error.csv localhost:5678/webhook/captura
{"message":"Error in workflow"} 500
$ curl -s localhost:8025/api/v1/messages | jq -r '.messages[] | "\(.To[0].Address)  \(.Subject)"'
soporte@villa-ejemplo.example  Falló «Captura de ventanilla»
```

El aviso solo sale cuando la ejecución viene de un **disparador** (webhook, horario, formulario). Cuando ejecutas a mano desde el editor o desde la CLI, ya estás mirando y n8n no avisa (el reto 1 lo comprueba).

### Paso 3 — Una fila mala y el estado a medias

En el siguiente archivo, a alguien se le escapó el área de Tesorería: escribió `XYZ`.

```console
$ grep Leticia exercises/09-errores/captura-con-error.csv exercises/09-errores/captura-corregida.csv
exercises/09-errores/captura-con-error.csv:Leticia Campos,San José,Cobro duplicado,XYZ,normal
exercises/09-errores/captura-corregida.csv:Leticia Campos,San José,Cobro duplicado,TES,normal
```

Envía el que tiene el error:

```console
$ curl -s -w ' %{http_code}\n' -F archivo=@exercises/09-errores/captura-con-error.csv localhost:5678/webhook/captura
{"message":"Error in workflow"} 500
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
15
$ curl -s -H 'X-API-Key: villa-2026' 'localhost:8080/api/solicitudes?por_pagina=50' | jq -r '.datos[12:][] | "\(.folio)  \(.ciudadano.nombre)"'
OP-2026-0013  Marta Olvera
OP-2026-0014  Javier Robles
OP-2026-0015  Ernesto Salinas
```

La ventanilla recibió un error 500 y **ningún** acuse, pero tres solicitudes **sí** se registraron: es un **estado a medias**. HTTP Request envía las peticiones de todos los *items* a la vez, así que Ernesto, que va **después** de la fila mala, también entró. Lo natural ahora es corregir el archivo y reenviarlo, y así se duplicarían tres solicitudes.

Al menos, soporte se enteró:

```console
$ curl -s 'localhost:8025/api/v1/search?query=to:soporte@villa-ejemplo.example' | jq -r '.messages[0].ID' | xargs -I{} curl -s localhost:8025/api/v1/message/{} | jq -r .Text
Falló el workflow «Captura de ventanilla» (ejecución 153, modo webhook).

Nodo: Registrar en la API
Error: Your request is invalid or could not be processed by the service
Área desconocida: XYZ

Detalle: http://localhost:5678/workflow/CapturaVentan08/executions/153
```

```anatomia
curl -s 'localhost:8025/api/v1/search?query=to:soporte@villa-ejemplo.example' | jq -r '.messages[0].ID' | xargs -I{} curl -s localhost:8025/api/v1/message/{} | jq -r .Text
search?query=to:soporte@villa-ejemplo.example → Mailpit busca los mensajes cuyo destinatario sea esa dirección
jq -r '.messages[0].ID' → el `ID` del primer resultado, sin comillas
xargs -I{} → toma lo que llega por la tubería y lo coloca donde esté `{}` en el comando que sigue
/api/v1/message/{} → pide ese mensaje completo; `{}` se sustituye por el `ID`
jq -r .Text → imprime el cuerpo en texto plano, con los saltos de línea reales
```

El enlace abre la ejecución en el editor, con el nodo en rojo y los datos que llevaba.

### Paso 4 — Reintentar no arregla esto (lo empeora)

En **Registrar en la API** → **Settings**, activa **Retry On Fail** con **Max. Tries** 3 y **Wait Between Tries (ms)** 2000. Reinicia la API (vuelve a sus 12 solicitudes) y envía el mismo archivo:

```console
$ podman restart n8n-lab-api
n8n-lab-api
$ curl -s -w ' %{http_code}\n' -F archivo=@exercises/09-errores/captura-con-error.csv localhost:5678/webhook/captura
{"message":"Error in workflow"} 500
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
21
```

Nueve solicitudes nuevas en vez de tres. Cada reintento repite el nodo **entero**, con todos sus *items* (el 04): las tres filas buenas se registraron tres veces, y la mala falló las tres. Reintentar sirve para fallos **pasajeros** (la red parpadea, la API responde 503 un momento) en operaciones que se pueden repetir sin efecto, como un GET. Un error 422 no se arregla reintentando, y un POST que crea algo no se puede repetir a ciegas.

**Desactiva Retry On Fail** en este nodo antes de seguir.

### Paso 5 — Un error por fila, no por archivo

En **Registrar en la API** → **Settings** → **On Error**, elige *Continue (using error output)*. El nodo tiene ahora **dos** salidas: *Success* y *Error*. Cada *item* sale por la suya, y la ejecución sigue.

1. En **Datos del acuse**, añade el campo `resultado` = `registrada`.
2. Conecta la salida *Error* a un Edit Fields llamado **Rechazada**, con los mismos campos que el acuse:

   | Campo | Valor |
   |---|---|
   | `folio` | vacío |
   | `fecha` | `{{ $now.toISODate() }}` |
   | `nombre`, `tipo`, `area` | `{{ $json.nombre }}`… (por la salida de error sale el *item* que entró, más `error`) |
   | `resultado` | `rechazada: {{ $json.error.status === 422 ? JSON.parse(JSON.parse($json.error.message.slice(6))).error : $json.error.message }}` |

   Con un 422, la API explica el motivo en su respuesta, y n8n lo guarda dentro del mensaje como texto entre comillas: `422 - "{\n  \"error\": \"Área desconocida: XYZ\"\n}"`. Los dos `JSON.parse` lo desenvuelven. Con otros errores (la API caída), el mensaje va tal cual.
3. **Juntar resultados**: un **Merge** en modo *Append*, con **Datos del acuse** en la entrada 1 y **Rechazada** en la 2, y de ahí a **Acuse en CSV**.

```console
$ podman restart n8n-lab-api
n8n-lab-api
$ curl -s -w ' %{http_code}\n' -F archivo=@exercises/09-errores/captura-con-error.csv localhost:5678/webhook/captura
﻿folio,fecha,nombre,tipo,area,resultado
OP-2026-0013,2026-12-12,Marta Olvera,Poda de árbol,OBR,registrada
OP-2026-0014,2026-12-12,Javier Robles,Medidor dañado,AGU,registrada
OP-2026-0015,2026-12-12,Ernesto Salinas,Lámpara fundida,ALU,registrada
,2026-12-12,Leticia Campos,Cobro duplicado,XYZ,rechazada: Área desconocida: XYZ 200
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
15
```

La ventanilla sabe qué entró, qué no y por qué. Ya no es un fallo del workflow: es un resultado, y por eso **no** llega correo a soporte. Ese aviso queda para lo que nadie en la ventanilla puede arreglar.

### Paso 6 — Reenviar sin duplicar

Ventanilla corrige el área y reenvía el archivo **completo**, como haría cualquiera:

```console
$ curl -s -F archivo=@exercises/09-errores/captura-corregida.csv localhost:5678/webhook/captura; echo
﻿folio,fecha,nombre,tipo,area,resultado
OP-2026-0016,2026-12-12,Marta Olvera,Poda de árbol,OBR,registrada
OP-2026-0017,2026-12-12,Javier Robles,Medidor dañado,AGU,registrada
OP-2026-0018,2026-12-12,Leticia Campos,Cobro duplicado,TES,registrada
OP-2026-0019,2026-12-12,Ernesto Salinas,Lámpara fundida,ALU,registrada
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
19
```

Marta, Javier y Ernesto tienen ahora **dos** folios cada uno. La operación no es **idempotente**: repetirla tiene efecto.

La API de la Dirección acepta la cabecera **`Idempotency-Key`**, el mismo mecanismo que usan muchas API de pagos. Si una petición llega con una clave que ya creó algo, la API devuelve lo que creó entonces y no crea nada nuevo. La clave la pone quien llama, y tiene que ser la misma para la misma solicitud. En **Registrar en la API**, activa **Send Headers** y añade:

| Name | Value |
|---|---|
| `Idempotency-Key` | `{{ [$json.nombre, $json.colonia, $json.tipo, $json.area, $now.toISODate()].join('\|').hash('sha256') }}` |

La clave sale de los datos **normalizados** (el 08) y de la fecha: la misma persona, con el mismo trámite, el mismo día, es la misma solicitud. `hash('sha256')` la convierte en un texto corto, sin acentos ni datos personales a la vista. Prueba la secuencia completa desde cero:

```console
$ podman restart n8n-lab-api
n8n-lab-api
$ curl -s -F archivo=@exercises/09-errores/captura-con-error.csv localhost:5678/webhook/captura | tail -n 1; echo
,2026-12-12,Leticia Campos,Cobro duplicado,XYZ,rechazada: Área desconocida: XYZ
$ curl -s -F archivo=@exercises/09-errores/captura-corregida.csv localhost:5678/webhook/captura; echo
﻿folio,fecha,nombre,tipo,area,resultado
OP-2026-0013,2026-12-12,Marta Olvera,Poda de árbol,OBR,registrada
OP-2026-0014,2026-12-12,Javier Robles,Medidor dañado,AGU,registrada
OP-2026-0016,2026-12-12,Leticia Campos,Cobro duplicado,TES,registrada
OP-2026-0015,2026-12-12,Ernesto Salinas,Lámpara fundida,ALU,registrada
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
16
$ curl -s -F archivo=@exercises/09-errores/captura-corregida.csv localhost:5678/webhook/captura | tail -n 2; echo
OP-2026-0016,2026-12-12,Leticia Campos,Cobro duplicado,TES,registrada
OP-2026-0015,2026-12-12,Ernesto Salinas,Lámpara fundida,ALU,registrada
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
16
```

Al reenviar, Marta, Javier y Ernesto recuperan **su** folio de la primera vez, y solo Leticia es nueva. Enviarlo diez veces deja la API igual. La clave la guarda la API **cuando registra**: si una fila falla, no queda apuntada y el reenvío la registra. Si la API de un cliente no acepta claves de idempotencia, la alternativa tiene una trampa (reto 4).

### Paso 7 — Lo que la salida de error se traga

Para la API y envía el archivo:

```console
$ podman stop n8n-lab-api
n8n-lab-api
$ curl -s -F archivo=@exercises/09-errores/captura-corregida.csv localhost:5678/webhook/captura; echo
﻿folio,fecha,nombre,tipo,area,resultado
,2026-12-12,Marta Olvera,Poda de árbol,OBR,rechazada: getaddrinfo EAI_AGAIN n8n-lab-api
,2026-12-12,Javier Robles,Medidor dañado,AGU,rechazada: getaddrinfo EAI_AGAIN n8n-lab-api
,2026-12-12,Leticia Campos,Cobro duplicado,TES,rechazada: getaddrinfo EAI_AGAIN n8n-lab-api
,2026-12-12,Ernesto Salinas,Lámpara fundida,ALU,rechazada: getaddrinfo EAI_AGAIN n8n-lab-api
$ curl -s localhost:8025/api/v1/messages | jq .total
0
$ podman start n8n-lab-api
n8n-lab-api
```

La ventanilla ve cuatro rechazos con un mensaje que no entiende (`EAI_AGAIN`: n8n no encuentra la API en la red), y soporte **no** se entera. Con *Continue (using error output)* no hay fallo, así que el Error workflow no se dispara. La salida de error es para errores **de la fila**. Que la API no conteste es un error **del sistema**, y tiene que avisar: es el reto 2.

Al volver, la API está otra vez en sus 12 solicitudes: guarda los datos en memoria.

## Verifica

```console
$ bash exercises/09-errores/check.sh
```

El check revisa la configuración y después reinicia la API. Envía el archivo con error, el corregido dos veces y una petición sin archivo, y espera el correo de soporte.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Asigna **Avisar fallos** a **Sincronizar solicitudes** (el 07) y para la base (`podman stop n8n-lab-db`). Ejecútala desde la terminal, como en el 07: ¿llega correo? Añádele un **Schedule Trigger** cada minuto, publícala y espera. ¿Y ahora?
2. ⭐⭐ Que una caída de la API sí avise a soporte: si el error de una fila **no** trae código HTTP, la ejecución tiene que fallar.
3. ⭐⭐⭐ El formulario del 03 también registra solicitudes, pero sin normalizar ni clave de idempotencia. Pasa **Normalizar**, **Quitar duplicados**, **Registrar en la API** y el armado del resultado a un **sub-workflow**, **Registrar solicitudes**, y úsalo desde la captura y desde un webhook JSON. ¿Qué folio recibe Marta Olvera si se registra por los dos canales el mismo día?
4. ⭐⭐ Imagina que la API no acepta `Idempotency-Key`. Quita la cabecera y pon antes del registro un **Remove Duplicates** → *Remove Items Processed in Previous Executions* con la misma clave. Funciona al reenviar... hasta que la API está caída durante el primer envío. ¿Qué pasa entonces?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Mira `execution.mode` en el correo.
- **2.** Un **If** en la rama de error con `{{ $json.error.status }}` *exists*: la rama *false* va a un nodo **Stop and Error**.
- **3.** **Execute Workflow** en el que llama y **When Executed by Another Workflow** (*Accept all data*) en el sub-workflow. n8n no te dejará publicar el que llama hasta que publiques el sub-workflow.
- **4.** ¿En qué momento apunta Remove Duplicates una clave como vista: cuando el *item* pasa por él, o cuando la API lo registra?

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ podman restart n8n-lab-api
n8n-lab-api
```

## Resumen

| Pieza | Para qué |
|---|---|
| Error Trigger + *Error workflow* | Un aviso cuando un workflow falla; publícalo |
| Estado a medias | Parte se hizo y parte no: el peor resultado; diséñalo para que no pase |
| *Retry On Fail* | Para fallos pasajeros en operaciones repetibles; repite el nodo entero |
| *Continue (using error output)* | Cada *item* sale por *Success* o *Error*; la ejecución sigue |
| Merge *Append* | Juntar las dos ramas en un solo acuse |
| `Idempotency-Key` | Repetir una petición sin repetir su efecto |
| Stop and Error | Fallar a propósito para que el error llegue a soporte |
