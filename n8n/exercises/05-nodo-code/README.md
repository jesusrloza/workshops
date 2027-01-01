# 05 · El nodo Code, y cuándo no usarlo

> **Objetivo:** escribir JavaScript dentro de un workflow para lo que los nodos normales no resuelven bien: aquí, calcular en **días hábiles** la fecha en que vence cada solicitud. Por el camino, controlar cuántas veces se ejecuta un nodo y decidir cuándo el código sobra.

**Tiempo:** 50 min · **Conceptos:** nodo Code, modos *Run Once for All Items* y *for Each Item*, `$input.all()`, `$('Nodo')`, *Execute Once*, días hábiles, código mantenible

Las dependencias cuentan los plazos en **días hábiles**: sin sábados, domingos ni días inhábiles. Cada área tiene su plazo (Agua Potable, 5 días; Desarrollo Urbano, 20) y la API publica la lista de días inhábiles. Saber cuándo vence cada solicitud es la base del semáforo de plazos del 12.

## Antes de empezar

```console
$ podman start n8n-lab-api n8n-lab
n8n-lab-api
n8n-lab
$ podman restart n8n-lab-api
n8n-lab-api
$ until curl -fsS localhost:5678/healthz/readiness 2>/dev/null; do sleep 2; done; echo
{"status":"ok"}
$ bash exercises/05-nodo-code/check.sh --pre
```

## Pasos

### Paso 1 — Los datos que hacen falta

```console
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/dias-inhabiles | jq -c '.[]'
{"fecha":"2026-12-12","motivo":"Asueto municipal"}
{"fecha":"2026-12-24","motivo":"Asueto"}
{"fecha":"2026-12-25","motivo":"Navidad"}
{"fecha":"2026-12-31","motivo":"Asueto"}
{"fecha":"2027-01-01","motivo":"Año Nuevo"}
$ curl -s -H 'X-API-Key: villa-2026' localhost:8080/api/areas | jq -c '.[] | {clave, plazo_dias}'
{"clave":"OBR","plazo_dias":15}
{"clave":"AGU","plazo_dias":5}
{"clave":"ALU","plazo_dias":10}
{"clave":"TES","plazo_dias":10}
{"clave":"DUR","plazo_dias":20}
```

Para cada solicitud hay que tomar su `fecha`, buscar el plazo de su área y avanzar ese número de días saltando los que no cuentan. Con nodos normales sería un laberinto de IF y bucles; con diez líneas de código, no.

### Paso 2 — Tres peticiones seguidas

Crea un workflow llamado **Calcular vencimientos**: un **Trigger manually** y, en fila, tres **HTTP Request** con la cabecera `X-API-Key` = `villa-2026`:

| Nodo | URL |
|---|---|
| **Pedir áreas** | `http://n8n-lab-api:8080/api/areas` |
| **Pedir días inhábiles** | `http://n8n-lab-api:8080/api/dias-inhabiles` |
| **Pedir solicitudes** | `http://n8n-lab-api:8080/api/solicitudes`, con el parámetro de consulta `por_pagina` = `50` |

Después, un **Split Out** llamado **Una por solicitud** sobre `datos`.

### Paso 3 — La regla del 02, otra vez

Ejecuta el workflow y mira el número de *items* de cada nodo:

| Nodo | *Items* |
|---|---|
| Pedir áreas | 5 |
| Pedir días inhábiles | 25 |
| Pedir solicitudes | 25 |
| Una por solicitud | **300** |

**Pedir días inhábiles** recibió 5 *items* (las áreas) y se ejecutó **5 veces**; **Pedir solicitudes** recibió 25 y se ejecutó 25. Para 12 solicitudes, n8n hizo 31 llamadas a la API y fabricó 300 *items*. Los registros de la API lo confirman:

```console
$ podman logs --since 5m n8n-lab-api | awk '{print $3}' | sed 's/?.*//' | sort | uniq -c
```

```anatomia
podman logs --since 5m n8n-lab-api | awk '{print $3}' | sed 's/?.*//' | sort | uniq -c
--since 5m → solo los registros de los últimos 5 minutos
awk '{print $3}' → imprime la tercera columna de cada línea (fecha, método, **ruta**)
sed 's/?.*//' → borra desde el `?` hasta el final de la línea, o sea los parámetros de consulta
sort → ordena; deja juntas las rutas iguales
uniq -c → junta las líneas iguales y antepone cuántas veces se repitió cada una (`-c`, *count*)
```

Con la API de un cliente, ese error se paga en lentitud, en límites agotados o en registros duplicados.

### Paso 4 — Execute Once

En **Pedir días inhábiles** y en **Pedir solicitudes**, abre **Settings** y activa **Execute Once**: el nodo se ejecuta una sola vez, con el primer *item* que le llega, sin importar cuántos sean. Ejecuta de nuevo: 5, 5, 1 y **12**.

Cuando encadenas peticiones que no dependen de los *items* anteriores, *Execute Once* es lo que quieres. Otra forma es colgar cada petición directamente del disparador; aquí la fila es más fácil de leer.

### Paso 5 — El nodo Code

Añade un nodo **Code** llamado **Calcular vencimiento**, con **Mode** *Run Once for All Items* y **Language** *JavaScript*. Borra el ejemplo y escribe esto (está también en [`solution/calcular-vencimiento.js`](solution/calcular-vencimiento.js)):

```js
// Fecha de vencimiento de cada solicitud en días hábiles: sin sábados, domingos ni días inhábiles.
// Modo: Run Once for All Items (se ejecuta una vez y recibe todos los items).

// Una vez para todos: los días inhábiles y el plazo de cada área
const inhabiles = new Set($('Pedir días inhábiles').all().map((d) => d.json.fecha));
const plazos = {};
for (const area of $('Pedir áreas').all()) {
  plazos[area.json.clave] = area.json.plazo_dias;
}

function sumaDiasHabiles(fecha, dias) {
  const d = new Date(fecha + 'T12:00:00Z'); // mediodía UTC: el cambio de zona horaria no mueve el día
  while (dias > 0) {
    d.setUTCDate(d.getUTCDate() + 1);
    const iso = d.toISOString().slice(0, 10);
    const finDeSemana = d.getUTCDay() === 0 || d.getUTCDay() === 6;
    if (!finDeSemana && !inhabiles.has(iso)) dias--;
  }
  return d.toISOString().slice(0, 10);
}

// Un item de salida por cada item de entrada
return $input.all().map(({ json: s }) => ({
  json: {
    folio: s.folio,
    area: s.area,
    fecha: s.fecha,
    plazo_dias: plazos[s.area],
    vence: sumaDiasHabiles(s.fecha, plazos[s.area]),
  },
}));
```

Lo que tienes que saber del nodo Code:

| Pieza | Qué es |
|---|---|
| `$input.all()` | Todos los *items* que entran al nodo, como una lista de `{ json: … }` |
| `$('Nombre del nodo').all()` | Los *items* que sacó **otro** nodo del workflow, aunque no esté conectado justo antes |
| `return [{ json: … }, …]` | Lo que devuelves son los *items* de salida: una lista de objetos con `json` |
| *Run Once for All Items* | El código corre una vez con todos los *items*: lo bueno para preparar una tabla (aquí, `plazos`) y usarla con todos |
| *Run Once for Each Item* | Corre una vez por *item*; dentro, `$json` es el *item* actual y devuelves **un** objeto |

### Paso 6 — Comprobar el resultado

Ejecuta el workflow. **Calcular vencimiento** saca 12 *items*. Comprueba algunos a mano con un calendario:

| Folio | Fecha | Área (plazo) | Vence | Por qué |
|---|---|---|---|---|
| OP-2026-0002 | 2026-12-01 (martes) | AGU (5) | 2026-12-08 | Salta el sábado 5 y el domingo 6 |
| OP-2026-0009 | 2026-12-05 (sábado) | AGU (5) | 2026-12-11 | Empieza a contar el lunes 7 |
| OP-2026-0006 | 2026-12-03 (jueves) | DUR (20) | 2027-01-06 | Salta los días 12, 24, 25 y 31, y el 1 de enero |
| OP-2026-0012 | 2026-12-08 (martes) | DUR (20) | 2027-01-11 | Cambia de año |

Las fechas de vencimiento salen de **datos de la API**, no del código: si el cabildo declara un día inhábil nuevo, basta con añadirlo a la lista. Esa separación entre reglas (código) y datos (la lista) es lo que hace que un cliente pueda mantener lo que le entregas.

### Paso 7 — Cuándo no usar Code

El nodo Code es potente, y por eso tienta usarlo para todo. No lo hagas:

- **Para mover o renombrar campos**, usa Edit Fields: cualquiera ve qué hace sin leer código.
- **Para filtrar, ramificar o juntar**, usa If, Switch, Filter y Merge: el lienzo muestra el flujo y cuántos *items* pasan por cada sitio.
- **Usa Code** para algoritmos (un cálculo de fechas, validar una CURP, un formato raro) y para transformaciones que con nodos serían un laberinto.

Piensa en quien abra el workflow dentro de un año, tal vez alguien de la dependencia sin tu experiencia: un workflow de veinte nodos legibles se mantiene mejor que uno con un solo Code de doscientas líneas. Si escribes código, que sea corto, con nombres claros y un comentario que diga **por qué**.

## Verifica

```console
$ bash exercises/05-nodo-code/check.sh
```

El check reinicia la API a sus datos de partida, ejecuta tu workflow y compara las 12 fechas con las calculadas aparte.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas algo nuevo · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Añade a cada *item* el campo `dias_naturales`: cuántos días de calendario hay entre `fecha` y `vence`.
2. ⭐⭐ Reescribe **Calcular vencimiento** en modo *Run Once for Each Item*. ¿Qué cambia en el código? ¿Qué se repite 12 veces que antes se hacía una?
3. ⭐⭐ Alguien te entrega este nodo Code. Sustitúyelo por un nodo que no sea Code:

   ```js
   return $input.all().map((i) => ({ json: { folio: i.json.folio, ciudadano: i.json.ciudadano.nombre } }));
   ```

4. ⭐⭐⭐ Haz el mismo cálculo con el nodo Code en **Python**. La imagen de n8n no trae Python: necesitas los **corredores externos** (*task runners*) en la imagen `docker.io/n8nio/runners:3.5.6`.

<details>
<summary>Pista 1 — qué buscar</summary>

- **1.** Resta dos `Date` y divide entre los milisegundos de un día (`86400000`).
- **2.** En ese modo, `$json` es el *item* actual y se devuelve `{ json: … }`, no una lista.
- **3.** Edit Fields, sin **Include Other Input Fields**.
- **4.** Busca «task runners external mode» en la documentación de n8n: n8n arranca con `N8N_RUNNERS_MODE=external` y un *token* compartido, y el contenedor de los corredores se conecta a su *task broker* (el puerto 5679 del 01).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: el 06 sigue con la misma instancia.

## Resumen

| Pieza | Para qué |
|---|---|
| Code, *Run Once for All Items* | Calcular algo con todos los *items* a la vez; `$input.all()` y `return [ … ]` |
| Code, *Run Once for Each Item* | Lo mismo por *item*; `$json` y `return { json: … }` |
| `$('Nodo').all()` | Usar la salida de cualquier nodo anterior |
| **Settings** → **Execute Once** | Que un nodo se ejecute una sola vez, lleguen los *items* que lleguen |
| Reglas en código, datos en la API | Que el cliente pueda cambiar un día inhábil sin tocar el workflow |
