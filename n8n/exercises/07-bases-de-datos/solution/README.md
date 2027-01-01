# Soluciones · 07

**Los workflows de la guía** están en [`sincronizar.json`](sincronizar.json) (con el *upsert* del paso 5) y [`resumen.json`](resumen.json) (con los parámetros del paso 7). La credencial **Base de la dirección** está en [`credenciales.json`](credenciales.json), en claro: es de laboratorio. Para importarlo todo (la base y su esquema tienen que existir ya, pasos 1 y 2):

```console
$ bash scripts/importa-solucion.sh 07
Successfully imported 1 credential.
Successfully imported 1 workflow.
  publicado: Resumen por área
Successfully imported 1 workflow.
```

**1. Validar el área.** [`retos/1-valida-area.json`](retos/1-valida-area.json), con la ruta `resumen-valida` para que conviva con el de la guía. El webhook pasa a **Respond** *Using 'Respond to Webhook' Node*. Un **If** con `{{ $json.query.area }}` *matches regex* `^[A-Z]{3}$`: la rama *true* va a **Contar por estado** y a un **Respond to Webhook** con **Respond With** *All Incoming Items*; la *false*, a otro con código 400:

```console
$ curl -s -w ' %{http_code}\n' 'localhost:5678/webhook/resumen-valida?area=AGU'
[{"estado":"recibida","total":2},{"estado":"turnada","total":1}] 200
$ curl -s -w ' %{http_code}\n' 'localhost:5678/webhook/resumen-valida'
{"error":"Área no válida: tres letras mayúsculas, p. ej. ?area=AGU"} 400
$ curl -s -w ' %{http_code}\n' 'localhost:5678/webhook/resumen-valida?area=agu'
{"error":"Área no válida: tres letras mayúsculas, p. ej. ?area=AGU"} 400
```

Validar es **además** de los parámetros, no en su lugar: el `$1` evita la inyección, y la validación da un error útil a quien se equivoca. Un área que no existe (`ZZZ`) responde 200 con el cuerpo vacío, porque la consulta no devuelve filas y no llega nada al Respond; si quieres un 404, compara con `/api/areas` o activa **Always Output Data** en el nodo Postgres.

**2. Un usuario de solo lectura.**

```console
$ podman exec n8n-lab-db psql -U villa -d tramites -c "CREATE ROLE n8n_lectura LOGIN PASSWORD 'lectura-2026'" -c "GRANT SELECT ON solicitudes TO n8n_lectura"
CREATE ROLE
GRANT
$ podman exec -e PGPASSWORD=lectura-2026 n8n-lab-db psql -h localhost -U n8n_lectura -d tramites -c "UPDATE solicitudes SET estado = 'atendida'"
ERROR:  permission denied for table solicitudes
```

Crea la credencial **Base, solo lectura** con ese usuario y úsala en **Contar por estado**. Con la consulta insegura del paso 6, el ataque del `UPDATE` termina en *Error in workflow*, y en **Executions**, *permission denied for table solicitudes*. Son dos defensas independientes: los parámetros cierran la puerta, y el usuario de solo lectura limita lo que pasa si algún día alguien la deja abierta. Una credencial por **uso**, no una para todo.

**3. Solo lo que cambió.** [`retos/3-solo-cambios.json`](retos/3-solo-cambios.json):

- **Columnas de la tabla** ya no pone `sincronizado`.
- **Leer la base** es un Postgres *Select* de `solicitudes` con **Return All**. Sale del mismo disparador que **Pedir solicitudes**. Lleva **Always Output Data** activado: con la tabla vacía, sin esa opción no saldría ningún *item* y **Comparar** no se ejecutaría.
- **Comparar**, un **Compare Datasets**: **Input A Field** `folio`, **Input B Field** `folio`, **When There Are Differences** *Use Input A Version* y, en *Options*, **Fields to Skip Comparing** `sincronizado`.
- Las salidas *In A only* (nuevas) y *Different* (cambiadas) van a **Marca de tiempo**, un Edit Fields que añade `sincronizado = {{ $now.toISO() }}`, y de ahí al *upsert*.

Lo que sale de **Comparar** en tres ejecuciones (A solo, iguales, distintas, B solo):

| Situación | Salidas | Filas escritas |
|---|---|---|
| Nada cambió | 0 · 12 · 0 · 0 | 0 |
| `OP-2026-0012` turnada en la API | 0 · 11 · 1 · 0 | 1 |
| Tabla vacía | 12 · 0 · 0 · 0 | 12 |

*In B only* son folios que están en la base y ya no en la API. Qué hacer con ellos (borrarlos, marcarlos) es otra pregunta para el cliente; `n8n_app`, de todos modos, no puede borrar.

**4. Respaldo y restauración.**

```console
$ podman exec n8n-lab-db pg_dump -U villa tramites > respaldo.sql
$ grep -cE '^OP-2026' respaldo.sql
12
$ podman exec n8n-lab-db createdb -U villa tramites_prueba
$ podman exec -i n8n-lab-db psql -q -U villa -d tramites_prueba < respaldo.sql
$ podman exec n8n-lab-db psql -U villa -d tramites_prueba -c 'SELECT count(*) FROM solicitudes'
 count 
-------
    12
(1 row)

$ podman exec n8n-lab-db dropdb -U villa tramites_prueba
```

`pg_dump` guarda una base, **no** los usuarios: aquí funciona porque `n8n_app` ya existe en el mismo servidor. Para llevarla a otro, también `pg_dumpall --roles-only`. Y un respaldo que nunca se ha restaurado no es un respaldo: por eso el reto pide restaurarlo.
