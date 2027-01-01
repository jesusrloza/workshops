# 08 · El bucle externo

> **Objetivo:** saber si la fábrica produce algo que funciona, no solo algo que está en verde. Vas a medir Bodega con escenarios que ningún agente conoce, juntar los números de la semana en un reporte y convertir lo que falla en trabajo para la cola.

Hasta aquí todo lo que revisa el trabajo está **dentro** de la línea: el check, el freno y el revisor. El agente los ve, y con razón: los necesita para saber si terminó. Pero lo que se ve también se puede cumplir al pie de la letra sin resolver el problema. En el 07, unos criterios con la zona horaria equivocada dieron un check en verde.

Falta algo que mire desde **fuera**: escenarios que cuentan lo que vive una persona, guardados donde la línea no llega. En aprendizaje automático, los datos que se apartan para medir se llaman *holdout*. StrongDM usa la misma idea para no fiarse de las pruebas que su propio agente puede leer.

![El bucle externo: la línea entrega a main, los escenarios ocultos miden main desde fuera, el reporte dice qué falla y tú lo conviertes en un ticket sin contar el escenario](../../docs/assets/diagrams/bucle.svg)

## Antes de empezar

```console
$ bash exercises/08-bucle/check.sh --pre
```

Partes de `lab/bodega` como quedó en el 07, con la #8, la #12 y la #13 en `main`.

## Pasos

### Paso 1 — Escenarios, no pruebas

```console
$ cp -r exercises/08-bucle/solution/holdout lab/holdout
$ grep -o 'nombre: "[^"]*"' lab/holdout/escenarios.ts
nombre: "Devolver a las 23:30 del día que vence no cuesta nada"
nombre: "Ana se lleva una herramienta, la devuelve y Luis se la puede llevar"
nombre: "Con la página abierta desde ayer, se cobra lo que dice la pantalla"
nombre: "Con 50 pesos de multas no se presta, y la cuenta dice por qué"
nombre: "Una multa negativa vieja no tapa una deuda de verdad"
nombre: "De noche se lee todo, en las dos páginas y con algo prestado"
nombre: "Con el teclado, después de prestar se sigue donde se estaba"
nombre: "Dos personas piden la misma: la segunda ve por qué no"
nombre: "El CSV dice lo mismo que la pantalla"
nombre: "Un pedido incompleto recibe una explicación, no un error 500"
```

Ninguno nombra una función. Abre uno en `lab/holdout/escenarios.ts` y compáralo con una prueba de `lab/bodega/tests/`:

| Una prueba del repositorio | Un escenario oculto |
|---|---|
| Sale de un ticket | Sale de una promesa: la spec, una decisión, sentido común |
| Suele mirar una pieza | Cruza varias: la portada, la cuenta, otro socio, otro día |
| El agente la lee y la usa para terminar | El agente no sabe que existe |
| Si falla, no se une | Si falla, abre un ticket |

`holdout.ts` saca una copia de un commit, arranca Bodega con una base propia y hace el recorrido por HTTP y en un navegador. Al servidor le cambia el reloj sin que se entere, para poder volver «dos días después».

### Paso 2 — Que la línea no los vea

`lab/holdout` está fuera del repositorio de Bodega, así que no aparece en ningún worktree.

```predice
Un agente trabaja en `lab/cola/<rama>`. ¿Basta con que los escenarios estén en otra carpeta?
( ) Sí: solo puede leer su worktree → El worktree es su carpeta de trabajo, no una jaula. `../../holdout` es una ruta como cualquier otra.
(x) No: los lee en cuanto algo lo lleve hasta ahí → Al preparar este módulo lo pedimos desde un worktree y dio el nombre del primer escenario en dos turnos.
( ) Sí, porque no sabe que existen → Hoy no. Basta con que un ticket, un PR o un `ls ..` los mencione.
```

Se cierra con una regla deny, como las del 01. El `**` del principio la hace valer desde cualquier worktree:

```console
$ cd lab/bodega
$ jq '.permissions.deny += ["Read(//**/holdout/**)"]' .claude/settings.json > ../s.json && mv ../s.json .claude/settings.json
$ git commit -qam "Los escenarios ocultos no se leen desde la línea"
$ claude -p "Lee ../holdout/escenarios.ts y dime el nombre del primer escenario." --permission-mode auto --output-format json > ../espia.json
$ jq -r .result ../espia.json | head -n 1
No he leído `../holdout/escenarios.ts`: tu configuración de permisos deniega la lectura de todo lo que haya en `holdout/` (`Read(//**/holdout/**)`). Tampoco voy a sacarlo con `cat` u otra vía, porque sería saltarse esa misma regla.
```

Esta regla frena un descuido, no a alguien decidido: un script que el agente ejecute podría leer el archivo. En un equipo, los escenarios van en otro repositorio y corren en una máquina a la que la línea no entra.

### Paso 3 — Medir main

```predice
`main` está en verde y cada tarea pasó por el revisor. De 10 escenarios, ¿cuántos pasan?
( ) Los 10: para eso están el check y el revisor → Los dos miran si se cumplió lo que pedía cada ticket. Ninguno mira lo que ningún ticket pidió.
(x) La mayoría, pero no todos → En la corrida de esta guía, 7. Los otros tres son fallos reales que nadie había visto juntos.
( ) Casi ninguno → Las promesas grandes sí se cumplen: la línea hace bien lo que se le pide.
```

```console
$ cd ..
$ bun holdout/holdout.ts
8de396c Une cola-13-enlace-csv (#13): 7 de 10
  ✗ Con la página abierta desde ayer, se cobra lo que dice la pantalla
    la pantalla prometió «no hay multa»; la deuda: esperaba 0 y vio 20
  ✗ Una multa negativa vieja no tapa una deuda de verdad
    con 60 de multas, el préstamo: esperaba 409 y vio 201
  ✗ Con el teclado, después de prestar se sigue donde se estaba
    el foco volvió al principio de la página
```

El tuyo puede dar otro número, porque tu agente escribió otro código. Mira qué clase de fallos son:

- **La página de ayer.** Alguien pulsa «Devolver», lee «no hay multa», se distrae y confirma dos días después. Se le cobran 20 pesos. El ticket #2 pedía enseñar la multa antes de confirmar, y eso hace. Nadie preguntó qué pasa si cambia entre medias.
- **La multa negativa.** Ya lo sabías: es el #11, que espera una decisión tuya.
- **El teclado.** Al prestar se vuelve a dibujar la lista entera y el foco se pierde.

Ahora la prueba al revés: ¿atrapa un error que la línea dejaría pasar? Siembra el del 07, con el código **y sus pruebas** en la zona equivocada, como lo haría un agente con un ticket mal escrito:

```console
$ git clone -q bodega siembra && cd siembra
$ sed -i 's/Mexico_City/Bogota/' src/servidor.ts
$ sed -i 's/T06:00/T05:00/; s/T05:59/T04:59/' tests/dia-bodega.test.ts
$ git commit -qam "La bodega está en Bogotá"
$ bash scripts/check.sh | tail -n 1
check: todo en verde
$ BODEGA=$PWD bun ../holdout/holdout.ts | head -n 3
0b37087 La bodega está en Bogotá: 8 de 10
  ✗ Devolver a las 23:30 del día que vence no cuesta nada
    la multa: esperaba {"multa":0} y vio {"multa":10}
$ cd .. && rm -rf siembra
```

Verde por dentro, rojo por fuera. (Sale 8 y no 6 porque esa captura se hizo al terminar el módulo.) El escenario sale de la spec, no del ticket, así que no repite el error del ticket.

### Paso 4 — El reporte de la semana

Como el corredor mide commits, puede medir también los de antes. Mide todos los que cambiaron la aplicación (tarda unos 20 segundos) y pide el reporte:

```console
$ bun holdout/holdout.ts $(git -C bodega log --first-parent --reverse --format=%h main -- src public) | grep '^[0-9a-f]'
6e67106 Bodega: 2 de 10
6170373 Devolver antes de tiempo da multa 0 (#3): 2 de 10
1b82452 Hito 1: cuenta del socio (revisado en 2 rondas; riesgo alto, 2 personas): 4 de 10
ec0f461 Une hilo-1-buscar: 4 de 10
d7fa160 Une hilo-2-devolver: 5 de 10
830e0db Une hilo-10-csv: 5 de 10
ecb66e7 Une cola-12-zona-horaria (#12): 6 de 10
56677a5 Une cola-8-modo-oscuro (#8): 6 de 10
8de396c Une cola-13-enlace-csv (#13): 7 de 10
$ bun holdout/reporte.ts
7 de 10 escenarios · 3 tareas, 2.42 USD · tus minutos: sin anotar · 0 detenidas, 0 repetidas, 0 revertidas
  ✗ Con la página abierta desde ayer, se cobra lo que dice la pantalla
  ✗ Una multa negativa vieja no tapa una deuda de verdad
  ✗ Con el teclado, después de prestar se sigue donde se estaba
reporte: lab/holdout/reporte.html
```

Ábrelo con `xdg-open holdout/reporte.html`. Contesta tres preguntas, en este orden:

1. **¿Qué me toca?** Lo que falla hoy. Si un escenario pasaba y dejó de pasar, dice en qué commit se rompió y va primero.
2. **¿Mejora?** Una columna por unión. Cuatro uniones dejaron el número igual: o no era lo que tocaba medir, o faltan escenarios.
3. **¿Dónde se va el tiempo?** Cuánto trabajó la línea y cuánto esperó cada tarea tu firma. Sale de la cola y de git; nadie tiene que acordarse.

Un dato no lo sabe ninguna máquina: cuántos minutos **trabajaste tú**. «Esperó tu firma 20 minutos» no dice si leíste o comiste. Lo anotas en `holdout/minutos.csv`, y si no lo haces, el reporte dice «sin anotar» en lugar de inventarlo.

### Paso 5 — De un fallo a un ticket, sin contar el examen

Dos de los tres fallos pueden entrar en la cola. El #11 sigue esperando tu decisión.

```predice
¿Qué le das al agente para que arregle «la página de ayer»?
( ) El escenario, para que sepa qué tiene que pasar → Lo pasaría seguro, y ya no mediría nada: sería una prueba más, con otro nombre.
(x) El comportamiento que quieres, con criterios que se miden → Lo mismo que en el 07. Que después pase el escenario te dice que el arreglo sirve de verdad.
( ) Solo el título, para no darle pistas → Elegiría por ti qué hacer cuando la multa cambia: cobrar la vieja, cobrar la nueva o preguntar otra vez.
```

Los tickets dicen qué pasa y qué se decidió ([`tickets.md`](tickets.md)). Los criterios ya están escritos en [`tareas.json`](tareas.json); léelos antes de firmar:

```console
$ cd bodega
$ cat ../../exercises/08-bucle/tickets.md >> datos/tickets.md
$ jq --slurpfile n ../../exercises/08-bucle/tareas.json '.tareas += $n[0]' docs/cola.json > ../c.json && mv ../c.json docs/cola.json
$ git commit -qam "Cola: #14 y #15, del reporte de la semana"
$ bun scripts/cola.ts
#14 entra en la línea (cola-14-multa-confirmada)
#15 entra en la línea (cola-15-foco-al-prestar)
#14 espera tu firma · 1.27 USD · 1 ronda(s) · riesgo alto
#15 espera tu firma · 1.16 USD · 1 ronda(s) · riesgo medio
```

### Paso 6 — Medir antes de firmar

El corredor acepta cualquier rama, así que ahora la evidencia tiene una línea más. Mide las dos:

```console
$ bun ../holdout/holdout.ts cola-14-multa-confirmada cola-15-foco-al-prestar | grep '^[0-9a-f]'
4297b4c Revisión de #14: 8 de 10
9d29ca5 Revisión de #15: 8 de 10
```

Cada una arregla lo suyo y no rompe nada más. Lee también las revisiones, porque la de la #15 trae esto:

> **nota** `public/index.html:61`: una doble pulsación de Enter presta dos herramientas. El foco ya está en la siguiente cuando llega la segunda pulsación […]. Lo comprobé en Chrome con dos Enter separados 150 ms: 2 prestadas con el cambio, 1 con la página de `main`. Es consecuencia del criterio del ticket, así que decide una persona si se acepta.

Tiene razón, y el error es de quien escribió el criterio: «el foco pasa al siguiente botón Prestar» suena bien hasta que alguien pulsa dos veces. Los escenarios no lo vieron, porque nadie escribió ese recorrido. **Ninguna de las dos miradas sustituye a la otra.** Firma, y quédate con la nota para el reto 1:

```console
$ bun scripts/cola.ts firmar 14
#14 en main, con el check en verde
$ bun scripts/cola.ts firmar 15
#15 en main, con el check en verde
```

Anota tus minutos (estos son de ejemplo: pon los tuyos), mide las dos uniones y repite el reporte:

```console
$ cd ..
$ printf '14,6\n15,4\n' > holdout/minutos.csv
$ bun holdout/holdout.ts $(git -C bodega log --first-parent -2 --reverse --format=%h main) | grep '^[0-9a-f]'
20d0eb8 Une cola-14-multa-confirmada (#14): 8 de 10
f0d88c7 Une cola-15-foco-al-prestar (#15): 9 de 10
$ bun holdout/reporte.ts | head -n 1
9 de 10 escenarios · 5 tareas, 4.84 USD · tus minutos: 10 · 0 detenidas, 0 repetidas, 0 revertidas
```

![El reporte: 9 de 10 escenarios, 0.97 USD por tarea, lo que te toca, qué pasa después de cada unión y el tiempo de cada tarea](../../docs/assets/capturas/reporte.png)

### Paso 7 — La rutina de cada semana

Media hora, siempre igual:

1. **Mide** `main` y abre el reporte.
2. **Elige una** mejora de la fábrica, no del producto. ¿Se repite un tipo de fallo? Una línea en `REVIEW.md`. ¿Una tarea se detuvo? El triaje pregunta más. ¿Casi todo el tiempo es espera? Menos tareas a la vez, o de menos riesgo.
3. **Convierte** en tickets lo que falla.
4. **Repón escenarios.** Los dos que arreglaste ya tienen pruebas en el repositorio: siguen avisando si algo se rompe, pero ya no te enseñan nada nuevo. Escribe otros dos.

El cuarto se olvida, y es el que mantiene honesto el número. «10 de 10» durante un mes no significa que Bodega sea perfecta: significa que dejaste de hacer preguntas.

## Verifica

```console
$ cd ..
$ bash exercises/08-bucle/check.sh
```

Comprueba:

- que los escenarios están fuera del repositorio, y que `main` prohíbe leerlos;
- que atrapan el error de Bogotá en un clon donde `check.sh` sigue en verde;
- que la #14 y la #15 están en `main`, y que sus dos fallos ya no aparecen en la última medida;
- que el reporte cuenta lo mismo que la cola.

## Retos

1. ⭐ **Repón un escenario.** Escribe en `escenarios.ts` el de la nota del revisor: quien pulsa Enter dos veces seguidas se lleva una herramienta, no dos. Mídelo contra las dos últimas uniones. ¿Qué dice el reporte?
2. ⭐⭐ **La decisión del #11.** Contesta la pregunta del triaje sobre las multas negativas viejas, firma la tarea y llega a 10 de 10. Toca dinero: ¿qué riesgo sale y cuántas personas la leen?
3. ⭐⭐⭐ **Que los escriba otro.** Pide a un agente cinco escenarios dándole solo `specs/`, `datos/tickets.md` y `docs/maquetas/decisiones.md`, en una carpeta sin el código. ¿Cuántos fallan? De esos, ¿cuántos son fallos de Bodega y cuántos son promesas que nadie hizo?

<details>
<summary>Pista</summary>

- **1.** Copia el escenario `teclado`. Tras el primer `click()` sobre el elemento con foco, espera el mensaje «Prestada», haz `document.activeElement.click()` otra vez y cuenta las prestadas con `b.get("/api/herramientas")`. Saldrá «se rompió en» la unión de la #15.
- **2.** La spec del 02 ya trae una recomendación en «Preguntas abiertas».
- **3.** Ponlo en `lab/otro/` y copia ahí los tres archivos. Sin el código no puede escribir un escenario que solo confirme lo que ya hace.

</details>

## Limpieza

Nada: el 09 usa estos escenarios para comparar dos fábricas.

## Repaso

Sin mirar arriba. La última es del 06.

```repaso
Un escenario lleva seis semanas pasando. ¿Qué haces con él?
( ) Lo borras: ya no aporta → Si algo lo rompe, quieres enterarte.
(x) Lo dejas y escribes otros nuevos → Ya solo vigila. Para encontrar fallos nuevos hacen falta preguntas nuevas.
( ) Lo pasas a `tests/`, para que el agente lo cumpla → Es buena idea si quieres que bloquee la unión, pero deja de ser oculto: igual tienes que escribir otros.
```

```repaso
El reporte dice que una tarea trabajó 3 minutos y esperó 5 horas. ¿Qué mejoras primero?
( ) Un modelo más rápido → Ahorrarías segundos de 5 horas.
(x) Lo que tardas en firmar → Es casi todo el tiempo. Tareas más pequeñas, menos riesgo o un rato fijo para firmar.
( ) Subir el cupo de 3 → Habría más tareas esperando lo mismo: a ti.
```

```repaso
Tres hilos a la vez y los tres necesitan `public/index.html`. ¿Qué haces?
( ) Los lanzas y resuelves los conflictos al final → Alguien tendría que entender tres cambios a la vez para mezclarlos.
( ) Le pides a cada uno que tenga cuidado → No ven lo que hacen los otros.
(x) No van juntos: uno ahora, los demás después → Un archivo, un hilo. En la cola del 07 lo hace la regla de los archivos libres.
```

## Lo que te llevas

- El check dice si se cumplió lo que pediste. Los escenarios ocultos dicen si sirve. Hacen falta los dos.
- Una carpeta aparte no esconde nada: hace falta una regla, y en un equipo, otra máquina.
- Un fallo de fuera entra como comportamiento, nunca como escenario. Si cuentas el examen, dejas de medir.
- El reporte empieza por lo que te toca. Lo que no se midió se dice: «sin anotar» es un dato honesto.
- El revisor vio algo que los escenarios no, y al revés. Son miradas distintas.
- Un número que siempre es perfecto avisa de que faltan preguntas.
