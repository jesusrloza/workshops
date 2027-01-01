# Soluciones · 09

**Los workflows de la guía** están en [`avisar-fallos.json`](avisar-fallos.json) y [`captura.json`](captura.json). Es **Captura de ventanilla** del 08, con el mismo id, así que lo sustituye. Lleva el *Error workflow*, la salida de error con **Rechazada** y **Juntar resultados**, y la `Idempotency-Key`. Para importarlos y publicarlos:

```console
$ bash scripts/importa-solucion.sh 09
Successfully imported 1 workflow.
  publicado: Avisar fallos
Successfully imported 1 workflow.
  publicado: Captura de ventanilla
```

**1. Manual frente a programado.** Con la base parada, la sincronización falla al ejecutarla desde la terminal, pero **no** llega correo: las ejecuciones manuales y de la CLI no llaman al Error workflow. Con un **Schedule Trigger** cada minuto, publicada, el correo llega en menos de un minuto y medio:

```text
Falló el workflow «Sincronizar cada minuto (prueba)» (ejecución 164, modo trigger).

Nodo: Guardar en la base
Error: The DNS server returned an error, perhaps the server is offline
```

Moraleja para las pruebas: el aviso se comprueba con el disparador de verdad, no con el botón. Al terminar, despublícala y arranca la base (`podman start n8n-lab-db`).

**2. Que la caída avise.** [`retos/2-api-caida-avisa.json`](retos/2-api-caida-avisa.json), en la ruta `captura-avisa`. En la rama de error, antes de **Rechazada**, un **If** «¿La API respondió?» con `{{ $json.error.status }}` *Number → exists*. La rama *true* (un 4xx de la fila) va a **Rechazada**, y la *false* (sin respuesta) a un **Stop and Error**:

```console
$ podman stop n8n-lab-api
n8n-lab-api
$ curl -s -w ' %{http_code}\n' -F archivo=@exercises/09-errores/captura-corregida.csv localhost:5678/webhook/captura-avisa
{"message":"Error in workflow"} 500
$ podman start n8n-lab-api
n8n-lab-api
```

Y en el correo de soporte:

```text
Nodo: Parar y avisar
Error: The DNS server returned an error, perhaps the server is offline
```

Con la fila mala (`XYZ`) sigue saliendo el acuse con su rechazo, porque la API sí respondió.

**3. Un sub-workflow.** Tres archivos:

- [`retos/3-registrar-solicitudes.json`](retos/3-registrar-solicitudes.json): **Registrar solicitudes**. Empieza con **When Executed by Another Workflow** (*Accept all data*) y sigue con **Normalizar**, **Quitar duplicados**, **Registrar en la API** (con la clave y la salida de error), **Datos del acuse** / **Rechazada** y **Juntar resultados**. Lo que sale del último nodo es lo que recibe quien llama.
- [`retos/3-captura-sub.json`](retos/3-captura-sub.json): `POST /captura-sub` → **Leer CSV** → **Execute Workflow** (**Registrar solicitudes**, *Run once with all items*) → **Acuse en CSV** → **Responder acuse**.
- [`retos/3-solicitud-sub.json`](retos/3-solicitud-sub.json): `POST /solicitud` con JSON → Edit Fields en modo JSON (`{{ $json.body }}`) → el mismo **Execute Workflow** → **Respond With** *First Incoming Item*.

Al publicar el que llama antes que el sub-workflow, n8n se niega:

```text
Cannot publish workflow: Node "Registrar solicitudes" references workflow RegistrarSub0093 ("Registrar solicitudes") which is not published. Please publish all referenced sub-workflows first.
```

Con los tres publicados, Marta entra por la ventanilla y después por el formulario, escrita de otra manera:

```console
$ curl -s -F archivo=@exercises/09-errores/captura-con-error.csv localhost:5678/webhook/captura-sub | sed -n 2p
OP-2026-0013,2026-12-12,Marta Olvera,Poda de árbol,OBR,registrada
$ curl -s -H 'Content-Type: application/json' -d '{"nombre":" marta olvera","colonia":"Centro","tipo":"Poda de árbol","area":"obr","prioridad":"normal"}' localhost:5678/webhook/solicitud
{"folio":"OP-2026-0013","fecha":"2026-12-12","nombre":"Marta Olvera","tipo":"Poda de árbol","area":"OBR","resultado":"registrada"}
```

El mismo folio: los dos canales normalizan igual y calculan la misma clave, porque es **el mismo** código. Si cambia la regla, se cambia en un sitio. También tiene un coste: un cambio en el sub-workflow afecta a todos los que lo llaman, así que se prueba con todos.

**4. Remove Duplicates entre ejecuciones.** [`retos/4-remove-duplicates.json`](retos/4-remove-duplicates.json), en la ruta `captura-dedupe`: **¿Ya registrada?**, un **Remove Duplicates** → *Remove Items Processed in Previous Executions* con **Value to Dedupe On** igual a la clave, sin el `hash`. Reenviar un archivo que salió bien no duplica. Pero si el primer envío llega con la API caída:

```console
$ podman stop n8n-lab-api
n8n-lab-api
$ curl -s -F archivo=@exercises/09-errores/captura-corregida.csv localhost:5678/webhook/captura-dedupe | tail -n 1; echo
,2026-12-12,Ernesto Salinas,Lámpara fundida,ALU,rechazada: getaddrinfo EAI_AGAIN n8n-lab-api
$ podman start n8n-lab-api
n8n-lab-api
$ curl -s -w ' %{http_code}\n' -F archivo=@exercises/09-errores/captura-corregida.csv localhost:5678/webhook/captura-dedupe
 200
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes | jq .total
12
```

Las cuatro se rechazaron y, al reenviarlas, **ninguna** se registró: respuesta vacía, y la API sigue en 12. Remove Duplicates apunta la clave cuando el *item* **pasa por él**, antes de saber si el registro sale bien. Las cuatro quedaron como «ya vistas» sin estar registradas: se perdieron en silencio. La `Idempotency-Key` no tiene este problema porque la apunta la API al registrar.

Sin `Idempotency-Key` en la API, la forma robusta es una **tabla de control** en tu base (el 07): `clave` como clave primaria y el `folio` que devolvió la API. Se consulta antes de registrar, y se escribe **después** de que la API responda bien.
