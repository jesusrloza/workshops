# 08 · Archivos

> **Objetivo:** trabajar con los archivos que circulan en cualquier oficina. Recibir un **CSV** de la ventanilla, quitarle los duplicados y registrarlo; devolver un acuse en CSV; generar un reporte en **Excel** desde la base del 07; y sacar el texto de un **PDF** para encontrar el folio que menciona.

**Tiempo:** 50 min · **Conceptos:** datos binarios, subir archivos a un webhook (`multipart/form-data`), Extract From File (CSV, PDF), Remove Duplicates, normalizar antes de comparar, Convert to File (CSV, XLSX), responder con un archivo

Hasta ahora todo eran *items* JSON. Un archivo es otra cosa: n8n lo lleva como **dato binario**, pegado al *item*, con su nombre, su tipo y su contenido. Para trabajar con lo que hay dentro, hay que **extraerlo** a JSON; para entregar un archivo, hay que **convertir** los *items* a binario.

## Antes de empezar

El reporte lee la base del 07, así que también arranca `n8n-lab-db`:

```console
$ podman start n8n-lab-api n8n-lab n8n-lab-db
n8n-lab-api
n8n-lab
n8n-lab-db
$ podman restart n8n-lab-api
n8n-lab-api
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ bash exercises/08-archivos/check.sh --pre
```

## Pasos

### Paso 1 — La captura de la ventanilla

En la ventanilla, el personal captura en una hoja de cálculo las solicitudes que llegan en papel y al final del día la exporta a CSV:

```console
$ cat exercises/08-archivos/captura-ventanilla.csv
nombre,colonia,tipo,area,prioridad
Rosa Elena Vázquez,Centro,Banqueta rota,OBR,normal
Tomás Aguilar,El Mirador,Fuga de agua,AGU,alta
Rosa Elena Vázquez,Centro,Banqueta rota,OBR,normal
Graciela Núñez,San José,Lámpara fundida,ALU,normal
tomás aguilar ,El Mirador,Fuga de agua,AGU,alta
Héctor Ibáñez,Las Flores,Licencia de construcción,DUR,normal
```

Son seis filas pero **cuatro** solicitudes. La de Rosa Elena está dos veces, idéntica. La de Tomás también, pero la segunda vez se capturó en minúsculas y con un espacio al final. Pasa todos los días.

### Paso 2 — Recibir el archivo

Crea un workflow llamado **Captura de ventanilla**:

1. **POST /captura**: Webhook, **HTTP Method** *POST*, **Path** `captura`, **Respond** *Using 'Respond to Webhook' Node*.
2. **Leer CSV**: **Extract From File** → *Extract From CSV*, con **Input Binary Field** `archivo`.

El archivo se sube como en un formulario web (`multipart/form-data`), en un campo llamado `archivo`. n8n guarda cada archivo de la petición como un dato binario con el nombre de su campo. Para verlo en el editor, pulsa **Listen for test event** en el webhook y, en otra terminal, envía el archivo a la URL de prueba:

```bash
curl -F archivo=@exercises/08-archivos/captura-ventanilla.csv localhost:5678/webhook-test/captura
```

En la salida del webhook, la pestaña **Binary** muestra `archivo` (`captura-ventanilla.csv`, `text/csv`). **Leer CSV** lo convierte en 6 *items*, uno por fila, con las columnas del encabezado como campos.

### Paso 3 — Quitar los duplicados (y por qué hay que normalizar antes)

Añade **Quitar duplicados**: **Remove Duplicates** → *Remove Items Repeated Within Current Input*, **Compare** *Selected Fields*, **Fields To Compare** `nombre,colonia,tipo`.

Ejecuta: salen **5**, no 4. Se fue la segunda Rosa Elena, pero `tomás aguilar ` sigue ahí. Para la máquina, `Tomás Aguilar` y `tomás aguilar ` son textos distintos.

Por eso, **antes** de comparar, se normaliza. Pon entre **Leer CSV** y **Quitar duplicados** un Edit Fields llamado **Normalizar**:

| Campo | Valor |
|---|---|
| `nombre` | `{{ $json.nombre.trim().replace(/\s+/g, ' ').toLowerCase().toTitleCase() }}` |
| `colonia` | `{{ $json.colonia.trim() }}` |
| `tipo` | `{{ $json.tipo.trim() }}` |
| `area` | `{{ $json.area.trim().toUpperCase() }}` |
| `prioridad` | `{{ $json.prioridad.trim().toLowerCase() }}` |

`trim()` quita los espacios de los extremos, `replace(/\s+/g, ' ')` deja uno solo entre palabras y `toTitleCase()` (una función de n8n) pone mayúscula inicial en cada palabra. Ahora **Quitar duplicados** saca 4. La normalización también deja los datos limpios para la API: un nombre se guarda igual lo capture quien lo capture.

### Paso 4 — Registrar y devolver un acuse en CSV

Sigue el workflow:

1. **Registrar en la API**: HTTP Request *POST* a `http://n8n-lab-api:8080/api/solicitudes`, credencial **API Villa Ejemplo**, **Send Body** *JSON* con `{{ JSON.stringify($json) }}`. Un POST por *item*: 4 folios nuevos.
2. **Datos del acuse**: Edit Fields con `folio`, `fecha`, `nombre` (`{{ $json.ciudadano.nombre }}`), `tipo` y `area`.
3. **Acuse en CSV**: **Convert to File** → *Convert to CSV*, **Put Output File in Field** `data` y, en *Options*, **File Name** `acuse.csv`. Junta **todos** los *items* en **un** archivo.
4. **Responder acuse**: Respond to Webhook, **Respond With** *Binary File* (toma el campo `data`).

Publícalo y envía el archivo a la URL de producción:

```console
$ curl -s -F archivo=@exercises/08-archivos/captura-ventanilla.csv localhost:5678/webhook/captura; echo
﻿folio,fecha,nombre,tipo,area
OP-2026-0013,2026-12-12,Rosa Elena Vázquez,Banqueta rota,OBR
OP-2026-0014,2026-12-12,Tomás Aguilar,Fuga de agua,AGU
OP-2026-0015,2026-12-12,Graciela Núñez,Lámpara fundida,ALU
OP-2026-0016,2026-12-12,Héctor Ibáñez,Licencia de construcción,DUR
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
16
```

```anatomia
curl -s -F archivo=@exercises/08-archivos/captura-ventanilla.csv localhost:5678/webhook/captura; echo
-F → envía un formulario multipart (`multipart/form-data`), la forma en que un navegador sube archivos
archivo=@exercises/08-archivos/captura-ventanilla.csv → el campo `archivo`; la `@` hace que `curl` suba el **contenido** de ese archivo, en lugar del texto
; echo → imprime un salto de línea al final
```

La ventanilla recibe de vuelta el folio de cada solicitud para escribirlo en el papel. El primer carácter del archivo es invisible: es la marca **BOM** de UTF-8, que n8n añade para que Excel muestre bien los acentos al abrir el CSV.

Ahora haz lo que pasará algún día: alguien no ve el acuse y **vuelve a enviar** el mismo archivo.

```console
$ curl -s -F archivo=@exercises/08-archivos/captura-ventanilla.csv localhost:5678/webhook/captura | tail -n 2; echo
OP-2026-0019,2026-12-12,Graciela Núñez,Lámpara fundida,ALU
OP-2026-0020,2026-12-12,Héctor Ibáñez,Licencia de construcción,DUR
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
20
```

Cuatro solicitudes duplicadas, con folios nuevos. **Remove Duplicates** solo mira dentro de **esta** ejecución; no sabe qué llegó ayer. Hacer que reenviar sea inofensivo es parte del 09.

### Paso 5 — Un reporte en Excel

Crea un workflow llamado **Reporte en Excel**:

1. **GET /reporte**: Webhook *GET*, **Path** `reporte`, **Respond** *Using 'Respond to Webhook' Node*.
2. **Leer la base**: Postgres, credencial **Base de la dirección**, **Operation** *Select*, **Table** `solicitudes`, **Return All** activado y **Sort** por `folio`.
3. **Hoja de cálculo**: **Convert to File** → *Convert to XLSX*, con **File Name** `reporte-solicitudes.xlsx` y **Sheet Name** `Solicitudes`.
4. **Responder Excel**: Respond to Webhook, **Respond With** *Binary File*.

Publícalo y descárgalo:

```console
$ curl -s -o /tmp/reporte.xlsx localhost:5678/webhook/reporte
$ file /tmp/reporte.xlsx
/tmp/reporte.xlsx: Microsoft Excel 2007+
$ python3 -c "import zipfile, re; x = zipfile.ZipFile('/tmp/reporte.xlsx').read('xl/worksheets/sheet1.xml').decode(); print(len(re.findall('<row ', x)), 'filas')"
13 filas
```

```anatomia
python3 -c "import zipfile, re; x = zipfile.ZipFile('/tmp/reporte.xlsx').read('xl/worksheets/sheet1.xml').decode(); print(len(re.findall('<row ', x)), 'filas')"
python3 -c → ejecuta el texto que sigue como programa, sin crear un archivo
zipfile.ZipFile('/tmp/reporte.xlsx').read('xl/worksheets/sheet1.xml').decode() → un `.xlsx` es un ZIP de XML; lee la hoja 1 y la convierte de bytes a texto
re.findall('<row ', x) → busca todas las apariciones de `<row `: cada una es una fila de la hoja
```

Un `.xlsx` es un ZIP con XML dentro: `file` lo reconoce y el `python3` cuenta las filas de la hoja. Ábrelo con LibreOffice o Excel si los tienes.

Hay 13 filas (encabezado y 12 solicitudes), pero la API tiene 20. El reporte lee la **copia** del 07, que no sabe nada de la captura. Sincroniza y vuelve a pedirlo:

```console
$ id=$(podman exec n8n-lab n8n list:workflow 2>/dev/null | awk -F'|' '$2 == "Sincronizar solicitudes" {print $1}')
$ podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id $id | grep 'Execution was'
Execution was successful:
$ curl -s -o /tmp/reporte.xlsx localhost:5678/webhook/reporte
$ python3 -c "import zipfile, re; x = zipfile.ZipFile('/tmp/reporte.xlsx').read('xl/worksheets/sheet1.xml').decode(); print(len(re.findall('<row ', x)), 'filas')"
21 filas
```

Cuando un cliente pregunta «¿por qué el reporte no cuadra?», casi siempre la respuesta es esta: cada cuánto se actualiza la copia.

### Paso 6 — Leer un oficio en PDF

A la oficialía también llegan oficios en PDF que mencionan un folio. Crea un workflow llamado **Leer oficio**:

1. **POST /oficio**: Webhook *POST*, **Path** `oficio`, **Respond** *Using 'Respond to Webhook' Node*.
2. **Texto del PDF**: **Extract From File** → *Extract From PDF*, **Input Binary Field** `archivo`. Saca `text` (todo el texto), `numpages`, `info` y `metadata`.
3. **Buscar folio**: Edit Fields con:

   | Campo | Valor |
   |---|---|
   | `folio` | `{{ $json.text.match(/OP-\d{4}-\d{4}/)?.[0] ?? null }}` |
   | `paginas` (*Number*) | `{{ $json.numpages }}` |
   | `inicio` | `{{ $json.text.replace(/\s+/g, ' ').slice(0, 80) }}` |

4. **Responder**: Respond to Webhook, **Respond With** *First Incoming Item*.

```console
$ curl -s -F archivo=@exercises/08-archivos/oficio-mirador.pdf localhost:5678/webhook/oficio | jq .
{
  "folio": "OP-2026-0005",
  "paginas": 1,
  "inicio": "Villa Ejemplo, a 10 de diciembre de 2026 Oficialía de Partes Dirección de Trámit"
}
```

Con el folio, el oficio se puede anexar a su expediente o avisar al área (el 06).

Esto funciona porque el PDF **tiene texto**. Uno **escaneado** es una imagen dentro de un PDF: `text` sale vacío y hace falta OCR (reconocimiento de texto), que no viene en n8n; en el bloque 3 se verá con un modelo local. n8n tampoco **genera** PDF: el reto 4 resuelve el acuse imprimible con HTML.

## Verifica

```console
$ bash exercises/08-archivos/check.sh
```

El check reinicia la API, envía la captura una vez y comprueba el acuse, el registro, el Excel (contra las filas de la base) y el folio del PDF. Al terminar, reinicia la API otra vez.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Que `GET /webhook/reporte?area=AGU` dé solo las solicitudes de esa área, en un archivo llamado `reporte-AGU.xlsx`.
2. ⭐⭐ La computadora de la ventanilla es vieja y exporta en Latin-1, no en UTF-8. Simúlalo con `iconv -f utf-8 -t latin1 exercises/08-archivos/captura-ventanilla.csv > /tmp/captura-latin1.csv` y envíalo. ¿Qué nombres quedan registrados? Arréglalo sin tocar el archivo.
3. ⭐ Si el PDF no menciona ningún folio, responde 422 con `{"error": "El oficio no menciona ningún folio"}` en vez de `{"folio": null}`.
4. ⭐⭐⭐ Un acuse **imprimible**: una página HTML con el encabezado de la dirección, la fecha y una tabla con los folios, que el navegador puede guardar como PDF.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** En **Leer la base**, **Select Rows** con la columna `area` igual a `{{ $json.query.area }}`. El nodo arma esa condición con parámetros, como el `$1` del 07. El nombre del archivo, con una expresión que lea el *query* del webhook: `$('GET /reporte').first().json.query.area`.
- **2.** Mira los nombres en el acuse. Luego, las *Options* de **Leer CSV**.
- **3.** Un **If** con `folio` *is empty* y un segundo **Respond to Webhook** con **Response Code** 422.
- **4.** **Aggregate** (*All Item Data*) para juntar los folios en un *item*, el nodo **HTML** (*Generate HTML Template*) y **Respond With** *Text* con la cabecera `Content-Type: text/html; charset=utf-8`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -f /tmp/reporte.xlsx
```

Las 20 solicitudes de la API se quedan hasta que la reinicies (`podman restart n8n-lab-api`); la base, hasta la siguiente sincronización.

## Resumen

| Pieza | Para qué |
|---|---|
| Dato binario | Un archivo pegado a un *item*: nombre, tipo y contenido |
| `curl -F campo=@archivo` | Subir un archivo a un webhook, como un formulario web |
| Extract From File (CSV, XLSX, PDF…) | Del archivo a *items* JSON |
| Remove Duplicates | Quitar repetidos **dentro de una ejecución**; normaliza antes |
| Convert to File (CSV, XLSX…) | De los *items* a **un** archivo |
| Respond to Webhook → *Binary File* | Devolver el archivo a quien llamó |
| PDF escaneado | Sin texto: hace falta OCR |
