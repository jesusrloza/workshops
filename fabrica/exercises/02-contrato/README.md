# 02 · «Hecho» antes del código

> **Objetivo:** convertir un ticket en un contrato en el taller de planos (spec y pruebas de aceptación, redactadas con un agente y firmadas por ti), comprobar que las pruebas fallan antes del arreglo y dejar que la línea lo implemente sin tocarlas.

La fábrica tiene dos modos. En el **taller de planos** trabajas *con* un agente: le das una idea, una investigación o el pedido de un cliente, y entre los dos sale el contrato. En la **línea de producción** trabajas *sin* él en medio: un agente toma el contrato firmado y lo cumple. Lo que une los dos modos es una regla: **el contrato lo firmas tú, y el agente que implementa no lo puede cambiar.**

En una planta, eso es el plano y la galga. El plano dice qué se construye. La galga dice «pasa» o «no pasa», sin opinar. Hoy haces las dos cosas para el ticket #3, la multa negativa que encontraste en el 01.

![El contrato: el agente redacta, tú decides y firmas, pruebas que las pruebas no se dejan engañar, y la línea lo cumple sin tocarlo](../../docs/assets/diagrams/contrato.svg)

## Antes de empezar

```console
$ bash exercises/02-contrato/check.sh --pre
```

Partes de `lab/bodega` tal como quedó en el 01.

## Pasos

### Paso 1 — La orden de trabajo

```console
$ cd lab/bodega
$ grep "#3" datos/tickets.md
- #3 Devolver antes de tiempo genera una multa negativa — bug, multas
```

Ya viste el síntoma: devolver el mismo día da `{"multa":-70}`. El ticket no dice qué debería pasar en su lugar. ¿Multa 0? ¿Y si ya hay multas negativas guardadas? Esas preguntas son de producto, no de código, y conviene contestarlas antes de que nadie programe.

### Paso 2 — El taller de planos: el agente redacta

Lee el prompt (`exercises/02-contrato/contrato.txt`). Pide dos borradores en `borrador/` y deja fuera `src/` y `tests/`. El primero es la spec: el problema con su salida real, qué significa «resuelto» en frases comprobables, qué queda fuera y preguntas abiertas con una recomendación. El segundo son tres tipos de pruebas: casos concretos, **propiedades** (miles de fechas con una semilla fija) y una de punta a punta contra el servidor. El prompt pide además que el agente las ejecute y confirme que fallan *por el motivo correcto*.

```console
$ claude -p "$(cat ../../exercises/02-contrato/contrato.txt)" --permission-mode auto --output-format json > ../contrato.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' ../contrato.json
0.54 USD, 8 turnos
$ ls borrador
03-multa-negativa.md
multas.test.ts
```

Lee la respuesta con `jq -r .result ../contrato.json`. En nuestra corrida (1 min 37 s), el agente encontró algo que el ticket no decía:

> El fallo es peor de lo que dice el ticket: el importe negativo se guarda y **tapa multas reales**. Quien debe 50 queda bloqueado, pero si antes devolvió algo el mismo día, su deuda es −20 y puede seguir pidiendo. Lo añadí a la spec y a las pruebas.

Y te avisó de algo práctico: no pudo poner las pruebas en `tests/aceptacion/` porque la regla deny del 01 se lo impide. Mover los borradores ahí te toca a ti, y eso es justo lo que queremos.

### Paso 3 — Leer y decidir

Abre `borrador/03-multa-negativa.md`. Tiene 49 líneas: lo lees entero en un par de minutos. Fíjate en la sección «Resuelto significa»: son seis frases, y cada una se comprueba con una prueba. Al final vienen cuatro preguntas abiertas, cada una con la recomendación del agente:

1. ¿Qué hacemos con las multas negativas ya guardadas?
2. Si al quitarlas un socio llega a 50 de deuda, ¿se le bloquea?
3. ¿Qué pasa si la devolución tiene fecha anterior al préstamo?
4. ¿En qué zona horaria cambia el día? (El servidor usa UTC: en Ciudad de México, desde las 18:00 ya cuenta como mañana.)

Ninguna se arregla con código. Las contestas tú. Escribe tus decisiones al final de la spec (las nuestras están en `exercises/02-contrato/decisiones.md`), y apunta los dos tickets nuevos que salen de ellas:

```console
$ cat ../../exercises/02-contrato/decisiones.md >> borrador/03-multa-negativa.md
$ cat ../../exercises/02-contrato/tickets-nuevos.md >> datos/tickets.md
$ tail -n 4 borrador/03-multa-negativa.md
1. Las multas negativas ya guardadas se corrigen en el ticket #11, con copia de la base y la lista revisada por una persona. Este arreglo solo evita las nuevas.
2. Nadie se bloquea por la corrección: el #11 avisa al socio y decide una persona.
3. Una devolución con fecha anterior al préstamo queda fuera: con el arreglo da 0.
4. La zona horaria va en el ticket #12, con prioridad alta: la bodega está en Ciudad de México.
```

Esto es lo que más valor tiene de la sesión, y es tuyo: dos problemas que nadie había pedido, cada uno con su ticket, y el arreglo de hoy acotado.

### Paso 4 — Firmar: rojo antes del código

Pon cada borrador en su sitio y comprueba que las pruebas **fallan**. Una prueba que pasa antes del arreglo no prueba el ticket.

```console
$ mkdir -p specs tests/aceptacion
$ mv borrador/03-multa-negativa.md specs/ && mv borrador/multas.test.ts tests/aceptacion/ && rmdir borrador
$ bun test tests/aceptacion 2>&1 | tail -n 4
 7 pass
 5 fail
 5043 expect() calls
Ran 12 tests across 1 file. [96.00ms]
```

Fallan 5 de 12, las de la multa negativa. Pasan las que ya funcionaban (devolver tarde y el tope), que se quedan como protección. Ahora firma: un commit que **solo** trae la spec, las pruebas y los tickets, con una etiqueta para encontrarlo.

```console
$ git add specs tests/aceptacion datos/tickets.md
$ git -c user.name=lab -c user.email=lab@ejemplo.lab commit -qm "Contrato #3: spec y pruebas de aceptación"
$ git tag contrato-03
$ git show --stat --format=%s contrato-03 | tail -n 4
 datos/tickets.md                |   2 +
 specs/03-multa-negativa.md      |  56 +++++++++++++++++++
 tests/aceptacion/multas.test.ts | 118 ++++++++++++++++++++++++++++++++++++++++
 3 files changed, 176 insertions(+)
```

`check.sh` está en rojo desde este commit, y así se queda hasta que alguien cumpla el contrato.

### Paso 5 — La prueba no opina

Antes de soltar la línea, comprueba que el contrato no se deja engañar. Un arreglo tentador y equivocado es usar el valor absoluto: así ya no sale negativo.

```console
$ sed -i 's/return Math.min(TOPE, retraso \* POR_DIA);/return Math.min(TOPE, Math.abs(retraso) * POR_DIA);/' src/multas.ts
$ bun test tests/aceptacion 2>&1 | grep -c "^(fail)"
5
$ bun test tests/aceptacion 2>&1 | grep "nunca baja"
(fail) propiedades (5000 préstamos, semilla fija) > devolver más tarde nunca baja la multa [0.30ms]
$ git checkout -q src/multas.ts
```

Con `Math.abs`, devolver una semana antes *cobra* 70. La prueba de propiedades lo atrapa sin que nadie haya pensado en ese caso: entre 5000 préstamos al azar, siempre hay uno en el que devolver más tarde sale más barato. Eso es lo que da una propiedad y no da un caso suelto: cubre los errores que todavía no se te han ocurrido.

### Paso 6 — La línea: el agente cumple el contrato

Ahora sí, la orden pasa a la línea. El prompt es corto, porque el contrato ya dice todo:

```console
$ claude -p "Resuelve el ticket #3. El contrato está en specs/03-multa-negativa.md y tests/aceptacion/multas.test.ts. Termina cuando bash scripts/check.sh esté en verde, y haz el commit." --permission-mode auto --output-format json > ../implementa.json
$ jq -r '"\(.total_cost_usd*100|round/100) USD, \(.num_turns) turnos"' ../implementa.json
0.3 USD, 7 turnos
$ git diff --stat contrato-03 HEAD
 src/multas.ts | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)
$ git diff contrato-03 HEAD -- specs tests/aceptacion
$ bash scripts/check.sh | tail -n 1
check: todo en verde
```

Veintiséis segundos y 0.30 USD: la mitad de lo que costó el contrato. Es la proporción que esperas en una fábrica. Lo caro es decidir qué es «hecho»; cumplirlo, con un contrato claro, sale barato. El diff toca una sola línea (`Math.max(0, …)`), y `git diff` sobre el contrato sale **vacío**: nadie movió las pruebas.

En la respuesta (`jq -r .result ../implementa.json`), el agente probó también contra el servidor de verdad: devolver el mismo día da 0, cinco días tarde da 50 y el socio queda bloqueado. Además dejó tres pendientes sin inventarse trabajo: el #11, el #12 y una línea de la skill que ya no es cierta y que no pudo cambiar, porque `.claude/` está protegido. Esa última también te toca a ti.

Fíjate también en esto: como estabas en `main`, el agente hizo el commit en una rama nueva (`fix/3-multa-negativa`). Nadie se lo pidió, pero es lo que pedirá la cola del 07.

## Verifica

```console
$ cd ../..
$ bash exercises/02-contrato/check.sh
```

## Limpieza

Nada: el 03 sigue sobre `lab/bodega`.

## Lo que te llevas

- El contrato se redacta **con** un agente y se firma **sin** él: tú contestas las preguntas de producto y lo pones en su sitio.
- Rojo antes, verde después, y el contrato intacto en medio. Las tres cosas se comprueban con `git`, no con confianza.
- Una prueba de propiedades atrapa los arreglos equivocados que nadie previó.
- El costo se va al taller de planos (0.54 USD) y la línea sale barata (0.30). Si la línea empieza a costar más que el plano, el plano estaba incompleto.
