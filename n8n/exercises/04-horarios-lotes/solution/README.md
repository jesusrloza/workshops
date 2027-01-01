# Soluciones · 04

**El workflow de la guía** está en [`turnar-recibidas.json`](turnar-recibidas.json). Para importarlo y publicarlo:

```console
$ bash scripts/importa-solucion.sh 04
Successfully imported 1 workflow.
  publicado: Turnar recibidas
```

Las soluciones de los retos están en [`retos/`](retos/).

**1. Lunes a viernes.** En **Cada día a las 8:00**: **Trigger Interval** *Custom (Cron)*, expresión `0 8 * * 1-5` (minuto 0, hora 8, cualquier día del mes, cualquier mes, de lunes a viernes). Cambia también el nombre del nodo, para que diga la verdad. Los días festivos no los sabe cron: en el 05 calculas días hábiles con la lista de días inhábiles de la API.

**2. Batching.** [`retos/2-batching.json`](retos/2-batching.json): sin **De 3 en 3** ni **Esperar 1 s**; en *Options* de **Turnar**, **Batching** con **Items per Batch** 3 y **Batch Interval (ms)** 1100. **Turnar** va directo a **Resumen**.

Con 1000 ms justos falló en el laboratorio: la API cuenta «peticiones en los últimos 1000 ms», y el segundo lote puede salir a los 999 ms del primero, porque el intervalo se mide entre el inicio de un lote y el del siguiente. Deja siempre margen sobre el límite que documenta una API. Esta opción es más corta que el bucle, pero solo sirve para un nodo; Loop Over Items sirve para lotes de varios nodos (pedir, transformar, escribir).

**3. Reintentar no basta.** Con **Retry On Fail** (5 intentos, 1000 ms) el workflow sigue fallando. Los registros de la API lo explican:

```console
$ podman logs --since 1m n8n-lab-api | grep PATCH | awk '{print $1}' | cut -c12-19 | uniq -c
      7 18:24:11
      7 18:24:12
      7 18:24:13
      7 18:24:14
      7 18:24:15
```

n8n reintenta **el nodo entero**, con sus 7 *items*, no solo los que fallaron: cada segundo vuelve a mandar 7 `PATCH` y vuelve a chocar con el límite. Además, vuelve a turnar las que ya estaban turnadas: aquí no importa, porque poner «turnada» dos veces da lo mismo, pero con un `POST` que crea registros duplicaría datos. Los reintentos son útiles para fallos pasajeros (un servidor que tarda en arrancar), y mejor **dentro** de un lote pequeño: dentro del Loop, **Turnar** reintentaría solo sus 3.

**4. Urgentes cada hora.** [`retos/4-turnar-urgentes.json`](retos/4-turnar-urgentes.json): una copia con el horario *Custom (Cron)* `0 9-18 * * 1-5` y un parámetro más en la consulta, `prioridad` = `alta`. Con los datos de partida turna 3 (`OP-2026-0005`, `OP-2026-0007` y `OP-2026-0009`) y deja las 4 normales para la mañana siguiente.

Que dos workflows toquen los mismos datos es seguro aquí por la idempotencia: si coinciden a las 9:00, el segundo no encuentra nada que hacer.
