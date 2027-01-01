# Cheat sheet

> Los comandos del taller en una página.

## La instancia

| Comando | Para qué |
|---|---|
| `podman run -d --name n8n-lab -p 127.0.0.1:5678:5678 -v n8n-lab-datos:/home/node/.n8n docker.io/n8nio/n8n:3.5.6` | Levantar n8n con sus datos en un volumen |
| `curl localhost:5678/healthz/readiness` | ¿Está listo? |
| `podman logs n8n-lab` | Registros de n8n |
| `podman stop n8n-lab` / `podman start n8n-lab` | Pararlo y volver a arrancarlo, sin perder nada |

## La CLI de n8n

| Comando | Para qué |
|---|---|
| `podman exec n8n-lab n8n import:workflow --input=ARCHIVO` | Importar un workflow |
| `podman exec n8n-lab n8n list:workflow` | Listar workflows: `id\|nombre` |
| `podman exec -e N8N_RUNNERS_BROKER_PORT=5690 n8n-lab n8n execute --id ID` | Ejecutar un workflow |
| `podman exec n8n-lab n8n export:workflow --id=ID --pretty` | Exportarlo como JSON (`--all` para todos) |

## El laboratorio

| Comando | Para qué |
|---|---|
| `podman start n8n-lab-api n8n-lab n8n-lab-mail n8n-lab-db` | Arrancar todo después de pararlo |
| `podman restart n8n-lab-api` | La API vuelve a sus datos de partida |
| `curl -H 'X-API-Key: villa-2026' localhost:8080/api/solicitudes` | Consultar la API desde tu máquina (`/api/areas`, `/api/dias-inhabiles`) |
| `curl localhost:8025/api/v1/messages` | Los correos que recibió Mailpit (bandeja web en `http://localhost:8025`) |
| `podman exec n8n-lab-db psql -U villa -d tramites -c 'SQL'` | Consultar la base de la dependencia (el 07) |
| `curl -F archivo=@ARCHIVO localhost:5678/webhook/RUTA` | Subir un archivo a un webhook, como un formulario (el 08) |
| `curl -s -o ARCHIVO localhost:5678/webhook/RUTA` | Descargar el archivo que devuelve un webhook |
| `bash scripts/importa-solucion.sh NN` | Importar (y publicar) la solución de un ejercicio |
| `podman exec n8n-lab-ia ollama pull qwen2.5:3b` | Bajar un modelo a Ollama (el 10) |
| `podman exec n8n-lab-ia ollama list` | Los modelos que ya tienes |

## Expresiones y Code

| Expresión | Qué da |
|---|---|
| `{{ $json.campo }}` | Un campo del *item* actual |
| `{{ $('Nodo').all() }}` | Todos los *items* que sacó otro nodo |
| `{{ $pageCount }}`, `{{ $response.body }}` | En la paginación de HTTP Request: páginas pedidas y última respuesta |
| `{{ $json.texto.trim().toLowerCase().toTitleCase() }}` | Normalizar un nombre antes de comparar (el 08) |
| `{{ 'texto'.hash('sha256') }}` | Un resumen corto de un texto: claves de idempotencia (el 09) |
| `{{ $json.error.message }}` | En la salida de error de un nodo: qué falló (el 09) |
| `$input.all()` / `return [{ json: … }]` | En Code (*for All Items*): entrada y salida |
| `$json` / `return { json: … }` | En Code (*for Each Item*) |
