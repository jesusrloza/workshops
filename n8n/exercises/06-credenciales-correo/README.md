# 06 · Credenciales y correo

> **Objetivo:** sacar las claves de los workflows y guardarlas como **credenciales** cifradas, y enviar correos: cada mañana, un aviso a cada área con sus solicitudes pendientes. Por el camino, juntar dos listas por un campo común (Merge por campos) y entender qué protege el cifrado y qué no.

**Tiempo:** 50 min · **Conceptos:** credenciales, Header Auth, SMTP, Mailpit, cifrado de credenciales, Summarize con *Concatenate*, Merge *Combine* por campos, Send Email

Hasta ahora, la clave de la API (`villa-2026`) estaba escrita en cada nodo HTTP Request. Cualquiera que vea un workflow exportado la ve, y cambiarla obliga a tocar todos los nodos. En un proyecto real eso no pasa una revisión.

## Antes de empezar

```console
$ podman start n8n-lab-api n8n-lab
n8n-lab-api
n8n-lab
$ podman restart n8n-lab-api
n8n-lab-api
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ podman pull docker.io/axllent/mailpit:v1.35.0
$ bash exercises/06-credenciales-correo/check.sh --pre
```

## Pasos

### Paso 1 — Un servidor de correo de mentira: Mailpit

[Mailpit](https://mailpit.axllent.org/) (licencia MIT) es un servidor SMTP que **no entrega nada**: guarda cada correo y lo muestra en una bandeja web. Es lo que se usa para probar envíos sin molestar a nadie.

```console
$ podman run -d --name n8n-lab-mail --network n8n-lab-red -p 127.0.0.1:8025:8025 docker.io/axllent/mailpit:v1.35.0
a09313da48c8a9424b05263f3c4ba4f5a88b62598c4aba67248dc6ae462a8e26
$ podman logs n8n-lab-mail 2>&1 | grep starting
time="2026/12/12 18:29:49" level=info msg="[smtpd] starting on [::]:1025 (no encryption)"
time="2026/12/12 18:29:49" level=info msg="[http] starting on [::]:8025"
```

```anatomia
podman run -d --name n8n-lab-mail --network n8n-lab-red -p 127.0.0.1:8025:8025 docker.io/axllent/mailpit:v1.35.0
--network n8n-lab-red → la misma red que n8n y la API: así n8n encuentra a Mailpit por su nombre
-p 127.0.0.1:8025:8025 → publica solo el puerto de la bandeja web (8025); el de SMTP (1025) queda dentro de la red
docker.io/axllent/mailpit:v1.35.0 → la imagen de Mailpit, fijada por *tag*
```

Abre la bandeja en `http://localhost:8025`. El puerto SMTP, el 1025, **no** se publica en tu máquina: solo lo usa n8n dentro de la red `n8n-lab-red`.

### Paso 2 — La credencial de la API

En el editor, **Overview** → **Create credential** → busca **Header Auth**. Llámala **API Villa Ejemplo**:

| Campo | Valor |
|---|---|
| **Name** | `X-API-Key` |
| **Value** | `villa-2026` |

Guárdala. Desde ahora, un nodo HTTP Request la usa así: **Authentication** *Generic Credential Type* → **Generic Auth Type** *Header Auth* → **API Villa Ejemplo**. El nodo ya no lleva la clave: lleva una **referencia** a la credencial.

### Paso 3 — La credencial del correo

Otra credencial, de tipo **SMTP**, llamada **Correo de la oficialía**:

| Campo | Valor |
|---|---|
| **User** y **Password** | vacíos (Mailpit no pide usuario) |
| **Host** | `n8n-lab-mail` |
| **Port** | 1025 |
| **SSL/TLS** | desactivado |
| **Disable STARTTLS** | activado |

Con un servidor real (el de la dependencia, Microsoft 365, Gmail), aquí irían su host, el puerto 587 o 465, el cifrado y una cuenta de servicio: nunca la cuenta personal de alguien.

### Paso 4 — Qué guarda n8n

n8n guarda las credenciales **cifradas** con la clave de cifrado del volumen (el 01):

```console
$ podman exec n8n-lab n8n export:credentials --all 2>/dev/null | jq -c '.[] | {name, type, data: .data[0:40]}'
{"name":"API Villa Ejemplo","type":"httpHeaderAuth","data":"ch5oXquXhhBqFJ4r:AaJ+Eo0zyQKgL3yKBD6E6aY"}
{"name":"Correo de la oficialía","type":"smtp","data":"ch5oXquXhhBqFJ4r:Af71OHzbBnaAxxETMY+Ka4o"}
```

```anatomia
podman exec n8n-lab n8n export:credentials --all 2>/dev/null | jq -c '.[] | {name, type, data: .data[0:40]}'
export:credentials --all → escribe todas las credenciales como JSON
2>/dev/null → descarta los mensajes de error y de aviso (el canal 2) para que no se mezclen con el JSON
{name, type, data: → objeto nuevo con nombre, tipo y ese fragmento de `data`
.data[0:40] → solo los primeros 40 caracteres del campo `data`
```

Pero quien pueda ejecutar órdenes en el servidor tiene la clave de cifrado a mano, y puede leerlas en claro:

```console
$ podman exec n8n-lab n8n export:credentials --all --decrypted 2>/dev/null | jq -c '.[] | {name, data}'
{"name":"API Villa Ejemplo","data":{"name":"X-API-Key","value":"villa-2026"}}
{"name":"Correo de la oficialía","data":{"user":"","password":"","host":"n8n-lab-mail","port":1025,"secure":false,"disableStartTls":true}}
```

```anatomia
podman exec n8n-lab n8n export:credentials --all --decrypted 2>/dev/null | jq -c '.[] | {name, data}'
export:credentials --all → el mismo subcomando de antes
--decrypted → cambia lo que sale: en lugar del texto cifrado, los secretos en claro; por eso es la opción peligrosa
jq -c '.[] | {name, data}' → una línea por credencial, con su nombre y su `data`
```

El cifrado protege una **copia** de la base de datos (un respaldo perdido, un disco desechado) y que los secretos no viajen dentro de los workflows exportados. **No** protege de quien entra al servidor. Por eso, al instalarle n8n a un cliente, el acceso al servidor se cuida tanto como el de su sistema de nómina (el 14).

### Paso 5 — El aviso: pedir y agrupar

Crea un workflow llamado **Aviso diario a las áreas**:

1. **Trigger manually** (en la vida real, además, un horario como el del 04).
2. **Pedir áreas**: HTTP Request a `http://n8n-lab-api:8080/api/areas`, con la credencial **API Villa Ejemplo**. Saca 5 *items*.
3. **Pedir recibidas**: HTTP Request a `/api/solicitudes` con `estado` = `recibida` y `por_pagina` = `50`, la misma credencial y **Execute Once** (el 05).
4. **Una por solicitud**: Split Out sobre `datos`. Saca 7.
5. **Línea del aviso**: Edit Fields con **Include Other Input Fields** y un campo `linea` = `{{ $json.folio }} · {{ $json.tipo }} · {{ $json.ciudadano.colonia }} ({{ $json.prioridad }})`.
6. **Agrupar por área**: Summarize con dos agregaciones, *Count* de `folio` y *Concatenate* de `linea` (**Separator** *New Line*), y **Fields to Split By** `area`. Saca 5 *items*, uno por área con pendientes, con `count_folio` y `concatenated_linea`.

### Paso 6 — Juntar cada grupo con su área: Merge por campos

Cada grupo tiene la clave del área (`area`: `AGU`), pero no su nombre ni su correo; eso está en la salida de **Pedir áreas** (`clave`: `AGU`). Hay que **juntar** las dos listas por ese campo, como un `JOIN` de SQL.

Añade un **Merge** llamado **Con su área**. Conecta **Agrupar por área** a la entrada 1 y **Pedir áreas** a la entrada 2 (una salida puede ir a dos nodos a la vez):

| Parámetro | Valor |
|---|---|
| **Mode** | Combine |
| **Combine By** | Matching Fields |
| **Fields To Match Have Different Names** | activado: **Input 1 Field** `area`, **Input 2 Field** `clave` |

Ejecuta: el primer *item* queda así.

```json
{
  "count_folio": 1,
  "concatenated_linea": "OP-2026-0003 · Lámpara fundida · San José (normal)",
  "area": "ALU",
  "clave": "ALU",
  "nombre": "Alumbrado Público",
  "correo": "alumbrado@villa-ejemplo.example",
  "plazo_dias": 10
}
```

### Paso 7 — Enviar el correo

Añade un **Send Email** llamado **Enviar aviso**, con la credencial **Correo de la oficialía**:

| Parámetro | Valor |
|---|---|
| **From Email** | `oficialia@villa-ejemplo.example` |
| **To Email** | `{{ $json.correo }}` |
| **Subject** | `Solicitudes por turnar en {{ $json.nombre }}: {{ $json.count_folio }}` |
| **Email Format** | Text |
| **Text** | el cuerpo de abajo |
| *Options* → **Append n8n Attribution** | desactivado (si no, cada correo termina con publicidad de n8n) |

```text
Buenos días, {{ $json.nombre }}:

Estas solicitudes están recibidas y pendientes de turnar. Su plazo es de {{ $json.plazo_dias }} días hábiles.

{{ $json.concatenated_linea }}

Oficialía de partes · Dirección de Trámites de Villa Ejemplo
```

Ejecuta el workflow y mira la bandeja (`http://localhost:8025`) o su API:

```console
$ curl -s localhost:8025/api/v1/messages | jq -r '.messages[] | "\(.To[0].Address)  \(.Subject)"'
urbano@villa-ejemplo.example  Solicitudes por turnar en Desarrollo Urbano: 1
tesoreria@villa-ejemplo.example  Solicitudes por turnar en Tesorería: 1
obras@villa-ejemplo.example  Solicitudes por turnar en Obras Públicas: 2
agua@villa-ejemplo.example  Solicitudes por turnar en Agua Potable: 2
alumbrado@villa-ejemplo.example  Solicitudes por turnar en Alumbrado Público: 1
```

```anatomia
curl -s localhost:8025/api/v1/messages | jq -r '.messages[] | "\(.To[0].Address)  \(.Subject)"'
localhost:8025/api/v1/messages → la API de Mailpit: lista los mensajes guardados
-r → salida cruda (*raw*): imprime el texto sin las comillas del JSON
.messages[] → recorre cada mensaje de la lista
"\(.To[0].Address)  \(.Subject)" → una cadena con interpolación: `\( … )` inserta el valor de su interior; aquí, el primer destinatario y el asunto
```

El de Agua Potable:

```text
De: oficialia@villa-ejemplo.example
Para: agua@villa-ejemplo.example
Asunto: Solicitudes por turnar en Agua Potable: 2

Buenos días, Agua Potable:

Estas solicitudes están recibidas y pendientes de turnar. Su plazo es de 5 días hábiles.

OP-2026-0005 · Fuga de agua · El Mirador (alta)
OP-2026-0009 · Sin servicio de agua · El Mirador (alta)

Oficialía de partes · Dirección de Trámites de Villa Ejemplo
```

Siete solicitudes, cinco correos: uno por área, no uno por solicitud. Agrupar antes de enviar es lo que separa un aviso útil del *spam* que el personal acaba filtrando.

### Paso 8 — El workflow ya no tiene secretos

Guarda y comprueba que la clave no aparece en el JSON del workflow:

```console
$ podman exec n8n-lab n8n export:workflow --id=$(podman exec n8n-lab n8n list:workflow 2>/dev/null | awk -F'|' '$2 == "Aviso diario a las áreas" {print $1}') 2>/dev/null | jq '[.. | strings | select(contains("villa-2026"))] | length'
0
```

```anatomia
podman exec n8n-lab n8n export:workflow --id=$(podman exec n8n-lab n8n list:workflow 2>/dev/null | awk -F'|' '$2 == "Aviso diario a las áreas" {print $1}') 2>/dev/null | jq '[.. | strings | select(contains("villa-2026"))] | length'
$(podman exec n8n-lab n8n list:workflow 2>/dev/null → `$( … )` ejecuta lo de adentro y pone su salida aquí; `list:workflow` imprime una línea `id|nombre` por workflow
awk -F'|' '$2 == "Aviso diario a las áreas" {print $1}' → `-F'|'` parte cada línea en el `|`; si la columna 2 es ese nombre, imprime la columna 1 (el id)
jq '[.. | strings | select(contains("villa-2026"))] | length' → `..` baja por todo el JSON; `strings` deja solo los valores de texto; `select(contains(…))` solo los que contienen la llave; `length` cuenta cuántos hay (debe dar 0)
```

Este JSON ya se puede guardar en git o mandar a otra persona. En la instancia del cliente se crea la credencial con **su** clave y el workflow funciona sin tocarlo.

## Verifica

```console
$ bash exercises/06-credenciales-correo/check.sh
```

El check reinicia la API, **vacía la bandeja** de Mailpit, ejecuta tu workflow y cuenta los correos.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Pasa los workflows del 03, el 04 y el 05 a la credencial **API Villa Ejemplo** y comprueba con el comando del paso 8 que ya no llevan la clave.
2. ⭐⭐ La API cambia de clave: recrea `n8n-lab-api` con `-e API_KEY=villa-2027`. ¿Qué le pasa al aviso? Arréglalo tocando **un solo** sitio.
3. ⭐⭐⭐ Si un área no tiene pendientes, no recibe nada, y el área no sabe si es que no hay trabajo o que el aviso falló. Haz que **todas** las áreas reciban su correo; las que no tienen pendientes, con «Hoy no tienen solicitudes pendientes de turnar». Pruébalo turnando antes `OP-2026-0012`, la única de Desarrollo Urbano.
4. ⭐⭐ Cambia el correo a formato HTML, con las solicitudes en una lista con viñetas.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** En cada HTTP Request: **Authentication** → *Generic Credential Type*, y quita la cabecera de **Send Headers**.
- **2.** Mira el error de **Pedir áreas** en el editor. ¿Dónde vive la clave ahora?
- **3.** En el Merge, **Output Type**: hay opciones además de *Keep Matches*. Luego, una expresión con `? :` según `$json.count_folio`.
- **4.** **Email Format** *HTML*; para la lista, concatena con otro separador o construye el HTML con una expresión: `{{ $json.concatenated_linea.split('\n').map(l => '<li>' + l + '</li>').join('') }}`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Mailpit se queda para los siguientes ejercicios. Para pararlo todo:

```console
$ podman stop n8n-lab n8n-lab-api n8n-lab-mail
n8n-lab
n8n-lab-api
n8n-lab-mail
```

## Resumen

| Pieza | Para qué |
|---|---|
| Credencial *Header Auth* | Una clave de API en una cabecera, fuera de los workflows |
| Credencial *SMTP* | El servidor de correo; con uno real, cuenta de servicio y TLS |
| `n8n export:credentials --decrypted` | Lo que puede leer quien entra al servidor: protege el acceso |
| Summarize *Concatenate* | Juntar en un texto un campo de varios *items* |
| Merge *Combine* → *Matching Fields* | Juntar dos listas por un campo común, como un `JOIN` |
| Send Email | Enviar un correo por *item*; agrupa antes para no mandar de más |
| Mailpit | Probar envíos sin enviar nada de verdad |
