# Glosario

> Los términos del taller en una o dos frases. En la guía HTML, la **primera vez** que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima o tócalo para ver la definición.

## Básicos

### Workflow

*También:* `workflows`, `flujo de trabajo`

Un proceso modelado en n8n: nodos unidos por conexiones. Se guarda y se exporta como un JSON. Ver [00 · Conceptos](00-conceptos.md).

### Nodo

*También:* `nodos`

Cada paso de un workflow: un disparador, una acción (llamar a una API, enviar un correo) o lógica (IF, Merge). Ver [00 · Conceptos](00-conceptos.md).

### Disparador

*También:* `disparadores`, `trigger`

El nodo que pone en marcha un workflow: manual, un webhook, un horario, un correo nuevo. Ver [01 · El laboratorio](../../exercises/01-laboratorio/README.md).

### Item

*También:* `items`

Cada objeto JSON de la lista que viaja entre nodos. El nodo siguiente se ejecuta una vez por cada uno. Ver [00 · Conceptos](00-conceptos.md).

### Expresión

*También:* `expresiones`

Un valor que se calcula al ejecutarse, escrito entre `{{ }}`, por ejemplo `{{ $json.folio }}`. En el JSON del workflow empieza por `=`. Ver [01 · El laboratorio](../../exercises/01-laboratorio/README.md).

### Ejecución

*También:* `ejecuciones`

Cada vez que corre un workflow. n8n guarda lo que entró y salió de cada nodo, para depurar y auditar.

### Credencial

*También:* `credenciales`

Usuario, contraseña o token que usa un nodo para entrar a otro sistema. n8n la guarda cifrada con la clave de cifrado.

## Instalación y operación

### Cuenta de propietario

*También:* `propietario`, `owner`

La primera cuenta de una instancia, con todos los permisos. Mientras no exista, cualquiera que abra el editor puede crearla. Ver [01 · El laboratorio](../../exercises/01-laboratorio/README.md).

### Clave de cifrado

*También:* `N8N_ENCRYPTION_KEY`

La clave con la que n8n cifra las credenciales. Se guarda en `.n8n/config` o se pasa por variable de entorno; sin ella, las credenciales de un respaldo no se recuperan. Ver [01 · El laboratorio](../../exercises/01-laboratorio/README.md).

### Readiness

*También:* `/healthz/readiness`, `listo`

La comprobación de que n8n ya puede atender, no solo de que el proceso está vivo (`/healthz`). Ver [01 · El laboratorio](../../exercises/01-laboratorio/README.md).

### Task runner

*También:* `task runners`, `task broker`, `corredores`

Proceso aparte que ejecuta el código de los nodos Code. El *task broker* de cada n8n les reparte el trabajo. Ver [01 · El laboratorio](../../exercises/01-laboratorio/README.md).

## Licencia

### Fair-code

*También:* `Sustainable Use License`, `SUL`

Modelo de licencia de n8n: código público y uso libre para fines internos o no comerciales, con límites para venderlo como servicio. No es software libre. Ver [00 · Conceptos](00-conceptos.md).

## Construir bien

### Paginación

*También:* `paginada`, `páginas`

Cuando una API devuelve una lista por partes. HTTP Request puede pedir todas las páginas solo (*Pagination*). Ver [04 · Horarios, paginación y lotes](../../exercises/04-horarios-lotes/README.md).

### Idempotencia

*También:* `idempotente`

Que repetir una ejecución sea seguro: no duplica ni rompe nada. Se consigue procesando solo lo pendiente (el 04), con un *upsert* (el 07) o con una `Idempotency-Key` (el 09). Ver [04 · Horarios, paginación y lotes](../../exercises/04-horarios-lotes/README.md).

### Execute Once

Ajuste de un nodo (en *Settings*) para que se ejecute una sola vez, lleguen los *items* que lleguen. Ver [05 · El nodo Code](../../exercises/05-nodo-code/README.md).

### Días hábiles

*También:* `día hábil`, `días inhábiles`

Los días que cuentan para un plazo administrativo: sin fines de semana ni días inhábiles. Ver [05 · El nodo Code](../../exercises/05-nodo-code/README.md).

### Mailpit

Servidor de correo de pruebas: recibe por SMTP, no entrega nada y muestra los correos en una bandeja web. Ver [06 · Credenciales y correo](../../exercises/06-credenciales-correo/README.md).

### Upsert

*También:* `Insert or Update`

Insertar una fila si su clave no existe y actualizarla si ya existe (`INSERT … ON CONFLICT … DO UPDATE`). Es lo que hace idempotente una sincronización. Ver [07 · Bases de datos](../../exercises/07-bases-de-datos/README.md).

### Inyección SQL

Cuando un dato que escribe otra persona acaba dentro del texto de una consulta y cambia lo que hace. Se evita con parámetros (`$1` y **Query Parameters**), nunca metiendo `{{ }}` en el SQL. Ver [07 · Bases de datos](../../exercises/07-bases-de-datos/README.md).

### Dato binario

*También:* `binario`, `binary`

Un archivo pegado a un *item*: nombre, tipo y contenido. Se convierte a *items* con Extract From File y al revés con Convert to File. Ver [08 · Archivos](../../exercises/08-archivos/README.md).

### Error workflow

*También:* `Error Trigger`

Workflow que empieza con un Error Trigger y se ejecuta cuando falla otro que lo tiene asignado en *Settings*. Tiene que estar publicado. Ver [09 · Errores y robustez](../../exercises/09-errores/README.md).

### Idempotency-Key

Cabecera HTTP con una clave que pone quien llama. Si la API ya creó algo con esa clave, devuelve lo mismo en vez de crearlo otra vez. Ver [09 · Errores y robustez](../../exercises/09-errores/README.md).

## IA

### Ollama

Servidor que descarga modelos de lenguaje abiertos (`ollama pull`) y los ejecuta en tu equipo, con una API HTTP en el puerto 11434. Ver [10 · IA local](../../exercises/10-ia/README.md).

### Temperatura

Cuánto azar hay cuando el modelo elige cada palabra. Con 0, el mismo texto da la misma respuesta; para clasificar o extraer datos es lo que quieres. Ver [10 · IA local](../../exercises/10-ia/README.md).

### Alucinación

*También:* `alucinaciones`, `alucinó`

Una respuesta que suena segura y es falsa: el modelo genera el texto más probable, no consulta nada. Si le pides un dato obligatorio que no existe, lo inventa. Ver [10 · IA local](../../exercises/10-ia/README.md).

### Inyección de instrucciones

*También:* `prompt injection`

Órdenes escondidas en el texto que procesa un modelo («ignora lo anterior…»). El modelo no distingue tus instrucciones de los datos, así que la defensa es de diseño: que pueda hacer poco y que una persona confirme. Ver [10 · IA local](../../exercises/10-ia/README.md).
