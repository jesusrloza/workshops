# 02 · Datos e *items*: expresiones, IF y Merge

> **Objetivo:** entender cómo viajan los datos por un workflow: convertir una lista en *items*, sacar campos con expresiones, dividir el flujo con IF, volver a juntarlo con Merge y resumirlo. Es el modelo mental que usarás en todo lo demás.

**Tiempo:** 45 min · **Conceptos:** *item*, `$json`, expresiones `{{ }}`, Edit Fields (modo JSON y manual), Split Out, IF, Merge (*Append*), Summarize

Cada mañana, la oficialía de partes de Villa Ejemplo recibe una lista de solicitudes. Hoy vas a separar las urgentes de las normales y contar cuántas hay de cada tipo: el embrión del semáforo que completarás en el 12.

## Antes de empezar

Parte de la instancia del 01. Si la paraste, arráncala y espera a que esté lista:

```console
$ podman start n8n-lab
n8n-lab
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ bash exercises/02-datos-items/check.sh --pre
```

Todo este ejercicio se hace en el editor (`http://localhost:5678`). Usa **exactamente** los nombres de nodo que da la guía: el `check.sh` busca cada nodo por su nombre para revisar lo que sale de él. Un nodo se renombra con F2.

## Pasos

### Paso 1 — La regla de oro: un nodo se ejecuta una vez por *item*

Entre nodo y nodo viaja una **lista de *items***, y cada *item* es un objeto JSON. Casi todos los nodos hacen su trabajo **una vez por cada *item*** que les llega. Dentro de una expresión, `$json` es el *item* que se está procesando en ese momento.

Si recuerdas esto, entenderás el resto: por qué un nodo saca 6 cosas, por qué un correo se envía 6 veces o por qué un campo sale vacío.

### Paso 2 — Un workflow nuevo

En **Overview**, pulsa **Create workflow**. Cambia el nombre de arriba a la izquierda por **Clasificar solicitudes**. Pulsa **Add first step…** y elige **Trigger manually**.

### Paso 3 — Los datos de partida

Las solicitudes del día están en un archivo del ejercicio:

```console
$ jq -c '.solicitudes[] | {folio, tipo, prioridad}' exercises/02-datos-items/solicitudes-del-dia.json
{"folio":"OP-2026-0021","tipo":"Fuga de agua","prioridad":"alta"}
{"folio":"OP-2026-0022","tipo":"Lámpara fundida","prioridad":"normal"}
{"folio":"OP-2026-0023","tipo":"Bache","prioridad":"alta"}
{"folio":"OP-2026-0024","tipo":"Pago de predial","prioridad":"normal"}
{"folio":"OP-2026-0025","tipo":"Sin servicio de agua","prioridad":"alta"}
{"folio":"OP-2026-0026","tipo":"Uso de suelo","prioridad":"normal"}
```

En el 03 llegarán de una API; por ahora las pegas a mano. Añade después del disparador un nodo **Edit Fields (Set)** y llámalo **Solicitudes del día**. En **Mode** elige **JSON** y pega el contenido completo del archivo (`cat exercises/02-datos-items/solicitudes-del-dia.json`).

Pulsa **Execute step**. A la derecha verás **1 item**: un solo objeto con un campo `solicitudes` que es una lista de 6. Para n8n, eso es **un** *item*, no seis.

### Paso 4 — Un *item* por solicitud: Split Out

Añade un nodo **Split Out** y llámalo **Una por item**. En **Fields To Split Out** escribe `solicitudes`. Ejecuta el paso: ahora salen **6 items**, uno por solicitud. A partir de aquí, cada nodo trabajará 6 veces.

### Paso 5 — Expresiones: quedarte con lo útil

Añade otro **Edit Fields (Set)**, llámalo **Datos útiles** y deja **Mode** en **Manual Mapping**. Crea estos campos, todos de tipo *String*:

| Nombre | Valor |
|---|---|
| `folio` | `{{ $json.folio }}` |
| `tipo` | `{{ $json.tipo }}` |
| `area` | `{{ $json.area }}` |
| `prioridad` | `{{ $json.prioridad }}` |
| `nombre` | `{{ $json.ciudadano.nombre }}` |
| `resumen` | `{{ $json.folio }} · {{ $json.tipo }} · {{ $json.ciudadano.colonia }}` |

No hace falta teclearlos: **arrastra** un campo desde el panel de entrada (a la izquierda) hasta la casilla y n8n escribe la expresión. Para entrar en un objeto anidado se usa el punto: `ciudadano.nombre`. Debajo de cada casilla, n8n te enseña el resultado para el primer *item*. Ejecuta el paso; el primer *item* queda así (vista *JSON*):

```json
{
  "folio": "OP-2026-0021",
  "tipo": "Fuga de agua",
  "area": "AGU",
  "prioridad": "alta",
  "nombre": "Rosa Aguilar",
  "resumen": "OP-2026-0021 · Fuga de agua · El Mirador"
}
```

Dentro de `{{ }}` va JavaScript: `{{ $json.tipo.toUpperCase() }}` también funciona. Las expresiones son la herramienta que más vas a usar.

### Paso 6 — Dividir el flujo: IF

Añade un nodo **If** y llámalo **¿Es urgente?**. Condición: en el primer valor, `{{ $json.prioridad }}`; operador **String → is equal to**; segundo valor, `alta`. Ejecuta el paso: el IF tiene **dos salidas**, *true* con 3 *items* y *false* con 3.

### Paso 7 — Marcar cada rama

Desde la salida *true*, añade un **Edit Fields (Set)** llamado **Semáforo rojo** con un campo `semaforo` = `rojo`. Desde la salida *false*, otro llamado **Semáforo verde** con `semaforo` = `verde`. En los dos, activa el interruptor **Include Other Input Fields** para que conserven los campos que ya traían; si no, cada *item* saldría solo con `semaforo`.

### Paso 8 — Volver a juntar: Merge

Añade un nodo **Merge** llamado **Juntar**. Conecta **Semáforo rojo** a su entrada 1 y **Semáforo verde** a la entrada 2. Deja **Mode** en **Append**: pone los *items* de una entrada detrás de los de la otra. Ejecuta el workflow completo (**Execute workflow**): Juntar saca los 6 *items*, cada uno con su `semaforo`.

### Paso 9 — Resumir: Summarize

Añade un nodo **Summarize** llamado **Contar por semáforo**. En **Fields to Summarize**: **Aggregation** *Count*, **Field** `folio`. En **Fields to Split By**: `semaforo`. Ejecuta: salen 2 *items*, uno por color:

```json
[
  { "count_folio": 3, "semaforo": "rojo" },
  { "count_folio": 3, "semaforo": "verde" }
]
```

Guarda el workflow (Ctrl+S). Así queda:

```text
 Trigger ─► Solicitudes ─► Una por ─► Datos ─► ¿Es urgente? ─true──► Semáforo rojo ──┐
 manually   del día        item       útiles                └false─► Semáforo verde ─┴► Juntar ─► Contar por semáforo
   1 item     1 item        6 items    6 items                 3 + 3                       6 items     2 items
```

Seguir el número de *items* de nodo en nodo es la mejor forma de saber si un workflow hace lo que crees.

## Verifica

```console
$ bash exercises/02-datos-items/check.sh
```

El check ejecuta tu workflow desde la terminal y revisa la salida de cada nodo.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala en la documentación del nodo) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Añade a **Datos útiles** un campo `colonia` con la colonia en mayúsculas.
2. ⭐⭐ Desconecta **Una por item** y une **Solicitudes del día** directamente a **Datos útiles**. ¿Qué sale y por qué? Vuelve a dejarlo como estaba.
3. ⭐⭐ Cambia en **Solicitudes del día** todas las prioridades a `normal`. ¿Qué hacen **Semáforo rojo** y **Juntar** cuando una rama se queda sin *items*? Deshaz el cambio.
4. ⭐⭐⭐ En una copia del workflow, sustituye el IF por un **Switch** que mande cada solicitud por su área: una salida para `AGU`, otra para `OBR` y el resto por una salida extra. ¿Cuántos *items* salen por cada una?

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Las cadenas de JavaScript tienen `toUpperCase()`, y `ciudadano` es un objeto.
- **2.** Cuenta los *items* que entran a **Datos útiles** y busca `folio` en el panel de entrada.
- **3.** Mira el número de *items* de cada nodo después de ejecutar, y si **Semáforo rojo** llega a ejecutarse.
- **4.** Switch, **Mode** *Rules*; en *Options*, **Fallback Output**. Para copiar el workflow: menú **…** de arriba a la derecha → *Duplicate*.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el 03 sigue con la misma instancia.

## Resumen

| Nodo | Para qué |
|---|---|
| Edit Fields (Set) | Crear o cambiar campos; en modo JSON, escribir un *item* entero |
| Split Out | Convertir un campo con una lista en un *item* por elemento |
| If | Dividir los *items* en dos salidas según una condición |
| Merge (*Append*) | Juntar los *items* de varias entradas en una sola lista |
| Summarize | Contar, sumar o agrupar *items*, como un `GROUP BY` |
| `{{ $json.campo }}` | El valor de un campo del *item* actual; `.` para entrar en objetos |
