# Soluciones · 06

**El workflow de la guía** está en [`aviso-diario.json`](aviso-diario.json), y las dos credenciales, en [`credenciales.json`](credenciales.json): datos en claro (sintéticos), que n8n cifra al importarlos. Para importarlo todo:

```console
$ bash scripts/importa-solucion.sh 06
Successfully imported 2 credentials.
Successfully imported 1 workflow.
```

En un proyecto real, un archivo de credenciales en claro **nunca** va al repositorio: aquí está porque la clave es de un laboratorio.

**1. Todos a la credencial.** En cada HTTP Request de «Consultar folio», «Recibir solicitud», «Turnar recibidas» y «Calcular vencimientos»: **Authentication** *Generic Credential Type* → *Header Auth* → **API Villa Ejemplo**, y desactiva **Send Headers**. Después, para cada uno:

```console
$ podman exec n8n-lab n8n export:workflow --id=ID 2>/dev/null | jq '[.. | strings | select(contains("villa-2026"))] | length'
0
```

Los que tienen webhook u horario hay que **publicarlos** otra vez para que el cambio entre en servicio (el 03).

**2. Rotar la clave.**

```console
$ podman rm -f n8n-lab-api
$ podman run -d --name n8n-lab-api --network n8n-lab-red -p 127.0.0.1:8080:8080 -v ./lab/api:/api:ro,Z -e API_KEY=villa-2027 --entrypoint node docker.io/n8nio/n8n:3.5.6 /api/server.js
```

El aviso falla en **Pedir áreas** con *Authorization failed - please check your credentials*. Se arregla cambiando el **Value** de la credencial **API Villa Ejemplo** a `villa-2027`: todos los workflows que la usan funcionan otra vez, sin tocar ninguno. Eso es lo que compras al usar credenciales: una clave se rota en un sitio. Vuelve a dejarlo como estaba (el `podman run` del 03 y `villa-2026` en la credencial).

**3. Todas las áreas.** [`retos/3-todas-las-areas.json`](retos/3-todas-las-areas.json). En **Con su área**, **Output Type** *Enrich Input 2*: salen **todas** las áreas de la entrada 2, con los datos del grupo cuando lo hay. En **Enviar aviso**:

- **Subject:** `Solicitudes por turnar en {{ $json.nombre }}: {{ $json.count_folio ?? 0 }}`
- **Text:** `{{ $json.count_folio ? "Estas solicitudes están recibidas y pendientes de turnar. Su plazo es de " + $json.plazo_dias + " días hábiles.\n\n" + $json.concatenated_linea : "Hoy no tienen solicitudes pendientes de turnar." }}`, entre el saludo y la firma.

Con `OP-2026-0012` turnada, Desarrollo Urbano recibe:

```text
Buenos días, Desarrollo Urbano:

Hoy no tienen solicitudes pendientes de turnar.

Oficialía de partes · Dirección de Trámites de Villa Ejemplo
```

Un aviso que llega siempre también sirve de **señal de vida**: si un día no llega, alguien pregunta. Con el aviso de la guía, el silencio significa dos cosas distintas.

**4. HTML.** [`retos/4-html.json`](retos/4-html.json): **Email Format** *HTML* y en **HTML**:

```html
<p>Buenos días, {{ $json.nombre }}:</p>
<p>Estas solicitudes están recibidas y pendientes de turnar. Su plazo es de <strong>{{ $json.plazo_dias }} días hábiles</strong>.</p>
<ul>{{ $json.concatenated_linea.split("\n").map(l => "<li>" + l + "</li>").join("") }}</ul>
<p>Oficialía de partes · Dirección de Trámites de Villa Ejemplo</p>
```

Ojo: los textos van tal cual dentro del HTML. Si un ciudadano escribe `<a href="…">` en su nombre o su colonia (llegan del formulario del 03), ese HTML acaba en el correo de un funcionario. Con datos que escribe el público, escapa `<`, `>` y `&`, o valida la entrada en el webhook como hiciste con el folio.
