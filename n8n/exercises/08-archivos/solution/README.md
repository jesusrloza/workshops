# Soluciones · 08

**Los workflows de la guía** están en [`captura.json`](captura.json), [`reporte.json`](reporte.json) y [`oficio.json`](oficio.json). Usan las credenciales del 06 y del 07. Para importarlos y publicarlos:

```console
$ bash scripts/importa-solucion.sh 08
Successfully imported 1 workflow.
  publicado: Captura de ventanilla
Successfully imported 1 workflow.
  publicado: Leer oficio
Successfully imported 1 workflow.
  publicado: Reporte en Excel
```

**1. Reporte por área.** [`retos/1-reporte-por-area.json`](retos/1-reporte-por-area.json), en la ruta `reporte-area`, para que conviva con el de la guía:

- En **Leer la base**, **Select Rows**: columna `area`, valor `{{ $json.query.area }}`. El nodo manda el valor como parámetro, igual que el `$1` del 07.
- En **Hoja de cálculo**, **File Name** `{{ "reporte-" + $("GET /reporte").first().json.query.area + ".xlsx" }}`.
- Respond to Webhook **no** manda el nombre del archivo por su cuenta. Para que el navegador (o `curl -OJ`) lo use, añade en *Options* → **Response Headers** `Content-Disposition` = `attachment; filename="{{ $binary.data.fileName }}"`.

```console
$ cd /tmp && curl -s -OJ -w '%{filename_effective}\n' 'localhost:5678/webhook/reporte-area?area=AGU'
reporte-AGU.xlsx
```

**2. Latin-1.** Sin decirle a n8n la codificación, los acentos se pierden **y se registran así** en la API:

```console
$ iconv -f utf-8 -t latin1 exercises/08-archivos/captura-ventanilla.csv > /tmp/captura-latin1.csv
$ curl -s -F archivo=@/tmp/captura-latin1.csv localhost:5678/webhook/captura | sed -n 2,3p
OP-2026-0013,2026-12-12,Rosa Elena V锟絲quez,Banqueta rota,OBR
OP-2026-0014,2026-12-12,Tom锟絪 Aguilar,Fuga de agua,AGU
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes/OP-2026-0013 | jq -c .ciudadano
{"nombre":"Rosa Elena V�zquez","colonia":"Centro"}
```

La `á` en Latin-1 es un solo byte que no es UTF-8 válido. n8n lo cambia por `�` (el carácter de reemplazo), y `toTitleCase()` lo estropea más. Se arregla en **Leer CSV** → *Options* → **Encoding** *Latin1*, y entonces sale `Rosa Elena Vázquez`. No hay forma fiable de **adivinar** la codificación de un archivo: se acuerda con quien lo genera, y se escribe en el manual de operación.

**3. Oficio sin folio.** [`retos/3-oficio-sin-folio.json`](retos/3-oficio-sin-folio.json), en la ruta `oficio-valida`: un **If** con `{{ $json.folio }}` *is not empty*, la rama *true* al **Responder** de siempre y la *false* a otro Respond to Webhook con **Response Code** 422. Para probarlo, [`oficio-sin-folio.pdf`](oficio-sin-folio.pdf):

```console
$ curl -s -w ' %{http_code}\n' -F archivo=@exercises/08-archivos/solution/oficio-sin-folio.pdf localhost:5678/webhook/oficio-valida
{"error":"El oficio no menciona ningún folio"} 422
$ curl -s -w ' %{http_code}\n' -F archivo=@exercises/08-archivos/oficio-mirador.pdf localhost:5678/webhook/oficio-valida
{"folio":"OP-2026-0005","paginas":1,"inicio":"Villa Ejemplo, a 10 de diciembre de 2026 Oficialía de Partes Dirección de Trámit"} 200
```

**4. Acuse imprimible.** [`retos/4-acuse-imprimible.json`](retos/4-acuse-imprimible.json), en la ruta `captura-html`. Después de **Datos del acuse**:

- **Juntar**: **Aggregate** → *All Item Data*, en el campo `acuse`. Un solo *item* con la lista.
- **Acuse en HTML**: nodo **HTML** → *Generate HTML Template*, con una página completa (estilos para imprimir incluidos). Las filas salen de una expresión: `{{ $json.acuse.map(s => `<tr><td>${s.folio}</td>…</tr>`).join('\n') }}`.
- **Responder acuse**: **Respond With** *Text*, `{{ $json.html }}`, con la cabecera `Content-Type: text/html; charset=utf-8`.

```console
$ curl -s -F archivo=@exercises/08-archivos/captura-ventanilla.csv localhost:5678/webhook/captura-html | grep '<tr><td>OP' | head -n 2
<tr><td>OP-2026-0013</td><td>Rosa Elena Vázquez</td><td>Banqueta rota</td><td>OBR</td></tr>
<tr><td>OP-2026-0014</td><td>Tomás Aguilar</td><td>Fuga de agua</td><td>AGU</td></tr>
```

Ábrelo en el navegador e imprime → **Guardar como PDF**. Para PDF automáticos (sin que nadie pulse *Imprimir*), se usa un servicio aparte que convierte HTML a PDF, como Gotenberg (un contenedor), llamado con HTTP Request. Ojo: el nombre lo escribe el ciudadano y va dentro del HTML. La plantilla escapa `&`, `<` y `>` en `nombre`, por lo que se vio en el reto 4 del 06.
