# #3 Devolver antes de tiempo genera una multa negativa

## Problema

Devolver antes del vencimiento da una multa de −10 pesos por cada día de adelanto. Con el servidor recién arrancado:

```console
$ BODEGA_DB=:memory: PORT=3999 BODEGA_HOY=2026-12-01 bun src/servidor.ts &
$ curl -s localhost:3999/api/prestamos -d '{"herramienta":1,"socio":1}'
{"id":1,"herramienta":1,"socio":1,"desde":"2026-12-01","vence":"2026-12-08","devuelto":null}
$ curl -s localhost:3999/api/devoluciones -d '{"prestamo":1}'
{"multa":-70}
```

Ese −70 se guarda y se suma a la deuda del socio, así que tapa multas reales. Un socio que devuelve otra herramienta 5 días tarde debe 50 y queda bloqueado. Si antes devolvió una el mismo día, su deuda es −20 y puede seguir pidiendo.

## A quién afecta

- **A los socios que devuelven antes:** ven una multa negativa y acumulan un saldo que nadie decidió darles.
- **A la bodega:** no bloquea a quien debería y su cuenta de multas pendientes sale más baja de lo real.

## Resuelto significa

1. Devolver antes del vencimiento, incluido el mismo día del préstamo, da multa 0.
2. Devolver el día que vence sigue dando 0.
3. Devolver tarde sigue costando 10 por día, con un tope de 100 por préstamo.
4. Para cualquier fecha de devolución desde el día del préstamo, la multa está entre 0 y 100, y nunca baja si se devuelve más tarde.
5. Devolver antes no reduce la deuda: 5 días tarde en otro préstamo bloquean igual.
6. La API responde 200 con `"multa": 0` y la herramienta queda libre.

Lo comprueban las pruebas de `tests/aceptacion/multas.test.ts`, junto con `bash scripts/check.sh`.

## Fuera

- Premiar las devoluciones anticipadas.
- Cambiar los 10 por día, el tope o la deuda que bloquea.
- Pagar multas y desbloquear socios (#6).
- Devolver desde la página (#2).

## Preguntas abiertas

1. **¿Qué hacemos con las multas negativas ya guardadas?** El arreglo solo evita las nuevas: las viejas seguirán tapando deuda.
   *Recomendación:* ponerlas a 0 en una tarea aparte, después del arreglo, con una copia de la base y una persona revisando la lista.
2. **Si al quitarlas un socio llega a 50 de deuda, ¿se le bloquea?**
   *Recomendación:* no de forma automática. El error fue nuestro: avisarle y que decida una persona.
3. **¿Qué pasa si la devolución tiene fecha anterior al préstamo?** Solo ocurre si el reloj o `BODEGA_HOY` están mal. Hoy se acepta.
   *Recomendación:* dejarlo fuera de este ticket. Con el arreglo daría 0, sin perjudicar a nadie.
4. **¿En qué zona horaria cambia el día?** El servidor usa UTC. Si la bodega está en Ciudad de México, desde las 18:00 ya cuenta como mañana, y quien devuelve esa tarde, en plazo, paga 10.
   *Recomendación:* ticket aparte, y pronto, porque cobra de más. Falta confirmar dónde está la bodega.

## Decisiones (las firma una persona)

1. Las multas negativas ya guardadas se corrigen en el ticket #11, con copia de la base y la lista revisada por una persona. Este arreglo solo evita las nuevas.
2. Nadie se bloquea por la corrección: el #11 avisa al socio y decide una persona.
3. Una devolución con fecha anterior al préstamo queda fuera: con el arreglo da 0.
4. La zona horaria va en el ticket #12, con prioridad alta: la bodega está en Ciudad de México.
