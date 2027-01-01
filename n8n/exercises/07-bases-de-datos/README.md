# 07 · Bases de datos

> **Objetivo:** guardar las solicitudes en una base de datos Postgres de la dependencia y mantenerla al día sin duplicar nada (*upsert*). También, leer de ella desde un webhook sin abrir la puerta a una **inyección SQL**, y dar a n8n un usuario de la base con lo mínimo.

**Tiempo:** 50 min · **Conceptos:** Postgres, clave primaria, usuario con permisos mínimos, credencial de Postgres, *Insert* frente a *Insert or Update* (*upsert*), idempotencia, *Execute Query*, parámetros de consulta (`$1`), inyección SQL

La API es el sistema de la oficialía, pero la Dirección quiere sus propios reportes: cuántas solicitudes hay por área, por colonia, por mes. Para eso necesita una **copia** en una base de datos que pueda consultar con SQL, y que n8n la mantenga al día.

## Antes de empezar

```console
$ podman start n8n-lab-api n8n-lab
n8n-lab-api
n8n-lab
$ podman restart n8n-lab-api
n8n-lab-api
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ podman pull docker.io/library/postgres:17.12-alpine
$ bash exercises/07-bases-de-datos/check.sh --pre
```

## Pasos

### Paso 1 — Postgres en la red del laboratorio

```console
$ podman run -d --name n8n-lab-db --network n8n-lab-red -v n8n-lab-db-datos:/var/lib/postgresql/data -e TZ=America/Mexico_City -e POSTGRES_USER=villa -e POSTGRES_PASSWORD=Base-Villa-2026 -e POSTGRES_DB=tramites docker.io/library/postgres:17.12-alpine
9615a853de552cc9552b5fc86aa3f63ec25ac2e9adc1e1fac0645046a75f3f12
$ until podman exec n8n-lab-db pg_isready -h localhost -U villa -q; do sleep 1; done
$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT version()'
                                         version                                          
------------------------------------------------------------------------------------------
 PostgreSQL 17.12 on x86_64-pc-linux-musl, compiled by gcc (Alpine 15.2.0) 15.2.0, 64-bit
(1 row)
```

```anatomia
podman run -d --name n8n-lab-db --network n8n-lab-red -v n8n-lab-db-datos:/var/lib/postgresql/data -e TZ=America/Mexico_City -e POSTGRES_USER=villa -e POSTGRES_PASSWORD=Base-Villa-2026 -e POSTGRES_DB=tramites docker.io/library/postgres:17.12-alpine
-v n8n-lab-db-datos:/var/lib/postgresql/data → el volumen donde Postgres guarda los datos: sobrevive aunque borres el contenedor
-e POSTGRES_USER=villa → la imagen crea este usuario administrador al primer arranque
-e POSTGRES_PASSWORD=Base-Villa-2026 → su contraseña (sintética, solo del laboratorio)
-e POSTGRES_DB=tramites → la base que crea al arrancar
```

```anatomia
podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT version()'
psql → el cliente de línea de comandos de Postgres, ya incluido en la imagen
-U villa → el usuario con el que entra
-d tramites → la base de datos
-c 'SELECT version()' → ejecuta esa sentencia SQL, imprime el resultado y sale
```

- **Sin `-p`:** la base no se publica en tu máquina. Solo la alcanza n8n, por la red `n8n-lab-red`, con el nombre `n8n-lab-db`. Tú entras con `podman exec … psql`.
- **`villa`** es el dueño de la base: lo usas tú para crear tablas, nunca n8n.
- **El `until … pg_isready -h localhost`:** al arrancar por primera vez, la imagen levanta un Postgres temporal solo por *socket* para crear la base, lo para y arranca el de verdad. Preguntar por TCP (`-h localhost`) espera al segundo.
- **La contraseña en `-e`** se ve con `podman inspect`. En un servidor de verdad va en un *secret* de Podman y la imagen la lee de `POSTGRES_PASSWORD_FILE` (lo verás en el bloque 4).

Esta base es **de la dependencia**, no de n8n: n8n sigue guardando sus workflows en su volumen (`n8n-lab-datos`). En el bloque 4, n8n tendrá también su propio Postgres.

### Paso 2 — La tabla y un usuario para n8n

[`esquema.sql`](esquema.sql) crea la tabla `solicitudes` y el usuario `n8n_app`:

```sql
CREATE TABLE solicitudes (
  folio        text PRIMARY KEY,               -- la clave: lo que hace posible el upsert
  fecha        date NOT NULL,
  tipo         text NOT NULL,
  area         char(3) NOT NULL,
  prioridad    text NOT NULL,
  estado       text NOT NULL,
  colonia      text,                           -- el nombre del ciudadano no se guarda aquí
  sincronizado timestamptz NOT NULL DEFAULT now()
);

CREATE ROLE n8n_app LOGIN PASSWORD 'app-2026';
GRANT SELECT, INSERT, UPDATE ON solicitudes TO n8n_app;
```

```console
$ podman exec -i n8n-lab-db psql -U villa -d tramites < exercises/07-bases-de-datos/esquema.sql
CREATE TABLE
CREATE ROLE
GRANT
```

```anatomia
podman exec -i n8n-lab-db psql -U villa -d tramites < exercises/07-bases-de-datos/esquema.sql
-i → deja abierta la entrada estándar del contenedor; sin ella, lo que se redirige no llega a `psql`
psql -U villa -d tramites → el cliente, con usuario y base ya vistos
< exercises/07-bases-de-datos/esquema.sql → la shell de **tu** máquina lee el archivo y se lo pasa a `psql`, que ejecuta cada sentencia
```

Hay dos decisiones de diseño:

- **El folio es la clave primaria.** Postgres no deja que haya dos filas con el mismo folio, y es lo que n8n usará para saber si una solicitud ya está o es nueva.
- **No se guarda el nombre del ciudadano.** Para contar solicitudes por colonia no hace falta, y lo que no se copia no se filtra. Es la minimización de datos del 00 y del 03.

`n8n_app` puede leer, insertar y actualizar, y nada más:

```console
$ podman exec -e PGPASSWORD=app-2026 n8n-lab-db psql -h localhost -U n8n_app -d tramites -c 'DELETE FROM solicitudes'
ERROR:  permission denied for table solicitudes
$ podman exec -e PGPASSWORD=app-2026 n8n-lab-db psql -h localhost -U n8n_app -d tramites -c 'DROP TABLE solicitudes'
ERROR:  must be owner of table solicitudes
```

```anatomia
podman exec -e PGPASSWORD=app-2026 n8n-lab-db psql -h localhost -U n8n_app -d tramites -c 'DELETE FROM solicitudes'
-e PGPASSWORD=app-2026 → `psql` lee la contraseña de esta variable, así no la pide
-h localhost → se conecta por red (TCP), como lo hará n8n, en lugar del socket local; lo que se prueba son los permisos de `n8n_app`
-U n8n_app → el usuario limitado que usará n8n, no el administrador
-c 'DELETE FROM solicitudes' → la sentencia que debe ser rechazada
```

Si un workflow se equivoca, o si alguien lo engaña (lo verás en el paso 6), el daño se queda en lo que `n8n_app` tiene permitido.

### Paso 3 — La credencial de la base

**Overview** → **Create credential** → **Postgres**. Llámala **Base de la dirección**:

| Campo | Valor |
|---|---|
| **Host** | `n8n-lab-db` |
| **Database** | `tramites` |
| **User** | `n8n_app` |
| **Password** | `app-2026` |
| **Port** | 5432 |
| **SSL** | Disable (en el laboratorio; con una base en otra máquina, *Require*) |

Al guardar, n8n prueba la conexión: debe decir *Connection tested successfully*.

### Paso 4 — Copiar las solicitudes: Insert

Crea un workflow llamado **Sincronizar solicitudes**:

1. **Trigger manually**.
2. **Pedir solicitudes**: HTTP Request a `http://n8n-lab-api:8080/api/solicitudes` con la credencial **API Villa Ejemplo** y el parámetro `por_pagina` = `50` (son 12; con más, la paginación del 04).
3. **Una por solicitud**: Split Out sobre `datos`. Saca 12 *items*.
4. **Columnas de la tabla**: Edit Fields **sin** *Include Other Input Fields*, con un campo por columna, del mismo nombre:

   | Campo | Valor |
   |---|---|
   | `folio`, `fecha`, `tipo`, `area`, `prioridad`, `estado` | `{{ $json.folio }}`, `{{ $json.fecha }}`… |
   | `colonia` | `{{ $json.ciudadano.colonia }}` |
   | `sincronizado` | `{{ $now.toISO() }}` |

   Si dejas pasar otros campos (`id`, `ciudadano`), Postgres se queja de columnas que no existen.
5. **Guardar en la base**: nodo **Postgres**, credencial **Base de la dirección**, **Operation** *Insert*, **Table** `solicitudes`, **Mapping Column Mode** *Map Automatically* (cada campo va a la columna de su nombre).

Ejecútalo y mira la tabla:

```console
$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT count(*) FROM solicitudes'
 count 
-------
    12
(1 row)

$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT folio, area, estado, colonia, sincronizado FROM solicitudes ORDER BY folio LIMIT 3'
    folio     | area |  estado  |  colonia   |        sincronizado        
--------------+------+----------+------------+----------------------------
 OP-2026-0001 | OBR  | atendida | Centro     | 2026-12-12 13:04:42.471-06
 OP-2026-0002 | AGU  | turnada  | Las Flores | 2026-12-12 13:04:42.473-06
 OP-2026-0003 | ALU  | recibida | San José   | 2026-12-12 13:04:42.473-06
(3 rows)
```

Ahora **ejecútalo otra vez**. El nodo Postgres se pone en rojo:

```text
duplicate key value violates unique constraint "solicitudes_pkey"
Key (folio)=(OP-2026-0001) already exists.
```

La clave primaria hizo su trabajo: no hay dos `OP-2026-0001`. Pero el workflow solo sirve **una vez**, y la sincronización tiene que correr cada día. Además, n8n manda las 12 filas en una sola orden: la que falla tumba a las demás. Si mañana llega una solicitud nueva, **tampoco** entra.

```console
$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT count(*) FROM solicitudes'
 count 
-------
    12
(1 row)
```

### Paso 5 — Insert or Update: el *upsert*

En **Guardar en la base**, cambia **Operation** a *Insert or Update*. Aparece **Columns to match on**: elige `folio`. Para cada *item*, n8n manda ahora:

```sql
INSERT INTO solicitudes (folio, fecha, …) VALUES (…)
ON CONFLICT (folio) DO UPDATE SET fecha = …, tipo = …, estado = …, sincronizado = …
```

Si el folio no está, lo inserta; si ya está, actualiza el resto de columnas. Es una operación **idempotente**: ejecutarla una o diez veces deja la tabla igual. Esa es la propiedad que necesita cualquier cosa que corra con horario o que se pueda reintentar (el 04).

Guarda y ejecútalo desde la terminal, dos veces seguidas:

```console
$ id=$(podman exec n8n-lab n8n list:workflow 2>/dev/null | awk -F'|' '$2 == "Sincronizar solicitudes" {print $1}')
$ podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id $id | grep 'Execution was'
Execution was successful:
$ podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id $id | grep 'Execution was'
Execution was successful:
$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT count(*), min(sincronizado), max(sincronizado) FROM solicitudes'
 count |            min             |            max             
-------+----------------------------+----------------------------
    12 | 2026-12-12 13:05:03.509-06 | 2026-12-12 13:05:03.515-06
(1 row)
```

Siguen siendo 12, y todas tienen la hora de la **última** ejecución: el *upsert* reescribe cada fila aunque no haya cambiado nada (el reto 3 lo afina).

Ahora cambia algo en el origen. Turna `OP-2026-0012` en la API:

```console
$ curl -s -X PATCH -H 'X-API-Key: villa-2026' -H 'Content-Type: application/json' -d '{"estado":"turnada"}' localhost:8080/api/solicitudes/OP-2026-0012 | jq -c '{folio, estado}'
{"folio":"OP-2026-0012","estado":"turnada"}
$ podman exec n8n-lab-db psql -U villa -d tramites -c "SELECT folio, estado FROM solicitudes WHERE folio = 'OP-2026-0012'"
    folio     |  estado  
--------------+----------
 OP-2026-0012 | recibida
(1 row)

$ podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id $id | grep 'Execution was'
Execution was successful:
$ podman exec n8n-lab-db psql -U villa -d tramites -c "SELECT folio, estado FROM solicitudes WHERE folio = 'OP-2026-0012'"
    folio     | estado  
--------------+---------
 OP-2026-0012 | turnada
(1 row)
```

La base es una **copia**: va un paso por detrás de la API hasta la siguiente sincronización. Cada cuánto sincronizar (cada hora, cada noche) es una pregunta para el cliente, no una decisión técnica.

### Paso 6 — Leer de la base desde un webhook (mal)

La Dirección quiere un enlace que devuelva cuántas solicitudes tiene un área en cada estado. Crea un workflow llamado **Resumen por área**:

1. **GET /resumen**: Webhook, **HTTP Method** *GET*, **Path** `resumen`, **Respond** *When Last Node Finishes*, **Response Data** *All Entries*.
2. **Contar por estado**: nodo **Postgres**, credencial **Base de la dirección**, **Operation** *Execute Query*, y en **Query** (en modo expresión), la consulta con el área pegada dentro:

   ```sql
   SELECT estado, count(*)::int AS total FROM solicitudes WHERE area = '{{ $json.query.area }}' GROUP BY estado ORDER BY estado
   ```

**Publícalo** (el 03) y pruébalo:

```console
$ curl -s 'localhost:5678/webhook/resumen?area=AGU'
[{"estado":"recibida","total":2},{"estado":"turnada","total":1}]
```

Funciona. Pero el texto de `area` lo escribe **quien llama**, y acaba dentro del SQL tal cual. Mira qué pasa si alguien manda una comilla:

```console
$ curl -s -G localhost:5678/webhook/resumen --data-urlencode "area=AGU' OR '1'='1"
[{"estado":"atendida","total":2},{"estado":"recibida","total":6},{"estado":"turnada","total":4}]
```

```anatomia
curl -s -G localhost:5678/webhook/resumen --data-urlencode "area=AGU' OR '1'='1"
-G → manda los datos como parámetros de la URL (GET) en lugar de en el cuerpo
--data-urlencode → codifica el valor (espacios, comillas, `=`) para que viaje seguro en la URL
"area=AGU' OR '1'='1" → el parámetro `area` con una comilla simple y un `OR` añadidos: la inyección SQL que se prueba
```

La consulta quedó `WHERE area = 'AGU' OR '1'='1'`, y devolvió **todas** las áreas. Eso es una **inyección SQL**. Y no se queda en leer de más:

```console
$ curl -s -G localhost:5678/webhook/resumen --data-urlencode "area=X' GROUP BY estado; UPDATE solicitudes SET estado = 'atendida'; --"
[{"success":true}]
$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT estado, count(*) FROM solicitudes GROUP BY estado ORDER BY estado'
  estado  | count 
----------+-------
 atendida |    12
(1 row)
```

Con **una petición GET**, las 12 solicitudes quedaron como atendidas. El permiso mínimo del paso 2 sí frena lo peor:

```console
$ curl -s -G localhost:5678/webhook/resumen --data-urlencode "area=X' GROUP BY estado; DROP TABLE solicitudes; --"
{"message":"Error in workflow"}
```

En **Executions** verás el motivo: *must be owner of table solicitudes*. Si n8n entrara como `villa`, la tabla ya no existiría. La base es una copia y la sincronización la repara:

```console
$ podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id $id | grep 'Execution was'
Execution was successful:
$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT estado, count(*) FROM solicitudes GROUP BY estado ORDER BY estado'
  estado  | count 
----------+-------
 atendida |     2
 recibida |     6
 turnada  |     4
(3 rows)
```

Con una base que **no** es copia de nada (la del sistema de nómina, la del padrón), eso no se repara.

### Paso 7 — Parámetros de consulta

En **Contar por estado**, cambia la consulta por una con un **marcador**, `$1`, y saca la expresión del SQL:

| Parámetro | Valor |
|---|---|
| **Query** | `SELECT estado, count(*)::int AS total FROM solicitudes WHERE area = $1 GROUP BY estado ORDER BY estado` (texto fijo, **sin** expresiones) |
| *Options* → **Query Parameters** | `{{ $json.query.area }}` |

Ahora la consulta y el dato viajan **por separado** a Postgres: el `$1` siempre es un valor, nunca SQL, lleve las comillas que lleve. Publica otra vez y repite los mismos ataques:

```console
$ curl -s 'localhost:5678/webhook/resumen?area=AGU'
[{"estado":"recibida","total":2},{"estado":"turnada","total":1}]
$ curl -s -G localhost:5678/webhook/resumen --data-urlencode "area=AGU' OR '1'='1"
[]
$ curl -s -G localhost:5678/webhook/resumen --data-urlencode "area=X' GROUP BY estado; UPDATE solicitudes SET estado = 'atendida'; --"
[]
$ podman exec n8n-lab-db psql -U villa -d tramites -c 'SELECT estado, count(*) FROM solicitudes GROUP BY estado ORDER BY estado'
  estado  | count 
----------+-------
 atendida |     2
 recibida |     6
 turnada  |     4
(3 rows)
```

Postgres buscó un área que se llama, literalmente, `AGU' OR '1'='1`, y no encontró ninguna. La regla, para este nodo y para cualquier SQL: **nunca** metas `{{ }}` dentro de una consulta; usa `$1`, `$2`… y **Query Parameters**.

## Verifica

```console
$ bash exercises/07-bases-de-datos/check.sh
```

El check reinicia la API, **vacía la tabla**, ejecuta tu sincronización dos veces, turna `OP-2026-0012` y prueba el webhook con el ataque del paso 6. Al final deja la base igual que la API.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ `GET /webhook/resumen` sin `area` da *Error in workflow*. Valida `area` como el folio del 03 (tres letras mayúsculas) y responde 400 con un mensaje claro.
2. ⭐⭐ El resumen solo **lee**, pero entra con un usuario que puede escribir. Crea `n8n_lectura`, con solo `SELECT`, y una credencial **Base, solo lectura** para **Resumen por área**. Vuelve a poner un momento la consulta del paso 6 y comprueba que el ataque del `UPDATE` ya no funciona.
3. ⭐⭐⭐ Escribe solo lo que cambió: compara lo que llega de la API con lo que ya hay en la base y manda al *upsert* solo las solicitudes nuevas o distintas, para que `sincronizado` diga cuándo cambió cada una de verdad.
4. ⭐ Respalda la base a un archivo con `pg_dump` y restáurala en una base nueva, `tramites_prueba`. ¿Cuántas filas tiene?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Un **If** con la condición *matches regex* `^[A-Z]{3}$`, y la respuesta con **Respond to Webhook**: el webhook pasa a **Respond** *Using 'Respond to Webhook' Node*.
- **2.** `CREATE ROLE … LOGIN PASSWORD …` y `GRANT SELECT ON solicitudes TO …`, como en `esquema.sql`, ejecutados como `villa`.
- **3.** El nodo **Compare Datasets**: tiene cuatro salidas (*In A only*, *Same*, *Different*, *In B only*). La B es la tabla, leída con el nodo Postgres en *Select*. Deja `sincronizado` fuera de la comparación.
- **4.** `podman exec n8n-lab-db pg_dump -U villa tramites > respaldo.sql`; para restaurar, `createdb` y `psql … < respaldo.sql` con `podman exec -i`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

La base se queda para los siguientes ejercicios. Para pararlo todo:

```console
$ podman stop n8n-lab n8n-lab-api n8n-lab-mail n8n-lab-db
n8n-lab
n8n-lab-api
n8n-lab-mail
n8n-lab-db
```

## Resumen

| Pieza | Para qué |
|---|---|
| Clave primaria (`folio`) | Que no haya dos filas iguales; es lo que usa el *upsert* |
| Usuario con permisos mínimos | Que un error o un ataque no pueda borrar ni cambiar el esquema |
| Credencial de Postgres | La conexión a la base, fuera del workflow |
| Postgres *Insert* | Solo filas nuevas; la segunda vez, *duplicate key* |
| Postgres *Insert or Update* | *Upsert*: inserta o actualiza por la clave; idempotente |
| Postgres *Execute Query* + **Query Parameters** | SQL propio con `$1`, `$2`…: el dato nunca se mezcla con el SQL |
| `{{ }}` dentro de un SQL | Inyección SQL: no lo hagas nunca |
