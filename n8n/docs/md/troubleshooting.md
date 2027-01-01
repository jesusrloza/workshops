# Troubleshooting

> Problemas frecuentes y cómo resolverlos. Antes de nada: `bash scripts/doctor.sh` y `bash exercises/NN-*/check.sh --pre`.

## `curl` a la API devuelve HTML o «n8n is starting up»

n8n está vivo pero todavía no listo: `/healthz` ya responde y `/healthz/readiness` aún da 503. Espera al segundo:

```console
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
```

## `n8n Task Broker's port 5679 is already in use`

Lanzaste la CLI de n8n (`n8n execute`, por ejemplo) dentro del contenedor donde ya corre n8n. Dale otro puerto para su *task broker*: `podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute …`.

## `Mismatching encryption keys`

La clave de `N8N_ENCRYPTION_KEY` no es la que está guardada en el volumen (`/home/node/.n8n/config`). Usa la clave original; si la perdiste, las credenciales guardadas no se pueden recuperar.

## El editor vuelve a pedir crear la cuenta de propietario

El contenedor arrancó con un volumen nuevo o sin volumen: revisa el `-v n8n-lab-datos:/home/node/.n8n` del `podman run`.

## «Failed to start Python task runner»

Es un aviso: la imagen de n8n no trae Python. Solo importa si usas el nodo Code en Python (el 05).

## «rootless netns: kill network process: permission denied» al parar o borrar

Aparece al parar o borrar el último contenedor de la red `n8n-lab-red`. Podman intenta parar el proceso que mantiene la red de los contenedores rootless y no puede, pero el contenedor **sí** se para o se borra: compruébalo con `podman ps -a`. Es inofensivo; se ve también en Redes Linux.

## Desde n8n, `localhost` no llega a la API

Dentro del contenedor de n8n, `localhost` es el propio contenedor. Usa el nombre del otro contenedor (`http://n8n-lab-api:8080`) y comprueba que los dos están en la misma red: `podman inspect -f '{{.NetworkSettings.Networks}}' n8n-lab`.

## El webhook de producción da 404 «is not registered»

El workflow no está publicado, o acabas de publicarlo: n8n tarda unos segundos en registrar el webhook. Desde la CLI (`n8n publish:workflow`), un cambio puede tardar hasta 15 s en aplicarse. Recuerda que guardar no publica.

## Un cambio en el workflow no se nota en la URL de producción

Lo guardaste pero no lo publicaste. La URL de producción atiende la versión **publicada**: pulsa **Publish** otra vez.

## El webhook contesta `{"message":"Error in workflow"}` con un 500

Un nodo falló antes de llegar a un Respond to Webhook. Busca la ejecución en la pestaña **Executions** del workflow; si el fallo es una respuesta de error de otra API, mira **Never Error** en el HTTP Request (03, reto 2).

## El Error workflow no se ejecuta

Mira `podman logs n8n-lab`. Si dice *is not active and cannot be executed*, publica el Error workflow. Además, solo se dispara cuando el fallo viene de un disparador (webhook, horario): las ejecuciones manuales y las de la CLI no avisan. Ver el 09.

## «Please publish all referenced sub-workflows first»

Un workflow que llama a otro con **Execute Workflow** no se puede publicar si el sub-workflow no está publicado. Publica primero el sub-workflow.

## Un workflow importado con webhook da 404 aunque esté publicado

Si el JSON se escribió a mano, al nodo Webhook le falta `webhookId`. Sin él, n8n registra una ruta con el id del workflow y el nombre del nodo, y no la del parámetro **Path**. Los que crea el editor ya lo llevan.

## Postgres: `duplicate key value violates unique constraint`

Insertas una fila cuya clave ya existe. Si es una sincronización, usa *Insert or Update* (el 07).

## «Model output doesn't fit required format»

El modelo devolvió algo que no cabe en el formato que pide el nodo de IA (a veces solo `{}`), y n8n ya le pidió una vez que lo corrigiera. Pasa más con modelos pequeños y con textos raros, como uno con instrucciones escondidas. No se arregla reintentando: activa *On Error → Continue (using error output)* y manda esos *items* a revisión manual. Ver el 10, paso 6.
