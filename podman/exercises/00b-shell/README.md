# 00b · Shell mínima para este taller

> **Objetivo:** dominar las 10 piezas de la terminal que usa el taller: leer los bloques de comandos, tuberías, códigos de salida, variables, comillas, `sh -c`, redirecciones y comandos largos. Con esto, ningún paso de Podman te parecerá magia.

**Tiempo:** 20 min · **Conceptos:** prompt, opciones y `--help`, `|`, `grep`, `$?`, `&&`/`||`, variables, `$(…)`, comillas simples y dobles, `>`/`>>`, `sh -c`, bucles, `\`, `nano`, `/tmp`

**¿Ya te manejas con bash?** Haz al menos el **paso 6** (comillas) y el **paso 9** (dentro o fuera del contenedor), y pasa al 01. Son los dos que más errores evitan.

Casi todo se hace **sin Podman**, en tu propia terminal. Los archivos de prueba van en `/tmp/lab-shell/`.

## Antes de empezar

```console
$ bash exercises/00b-shell/check.sh --pre
```

Comprueba que nada de ejercicios anteriores estorba (puertos ocupados, contenedores con el mismo nombre) y que tienes lo que este ejercicio necesita. Si algo falla, te dice cómo arreglarlo.

## Pasos

### Paso 1 — Cómo leer los bloques de este taller

```console
$ echo hola
hola
```

- `$ ` es el **prompt**: indica que eso lo escribes tú. **No** lo teclees.
- Las líneas sin `$` son la **salida** que deberías ver (la tuya puede variar en fechas, IDs o versiones).
- `/ # ` es el prompt de una shell **dentro de un contenedor** (lo verás desde el 01).
- El botón **Copiar** de la guía HTML copia solo los comandos, sin prompt ni salida.

Cuatro atajos que te ahorrarán mucho tiempo:

| Tecla | Qué hace |
|---|---|
| **Tab** | Autocompleta comandos, rutas y nombres. Pulsa dos veces para ver las opciones |
| **↑** / **↓** | Recorre los comandos anteriores (para repetir o corregir uno) |
| **Ctrl-C** | Interrumpe el comando que está corriendo |
| **Ctrl-L** | Limpia la pantalla |

Cuando un paso diga *"en otra terminal"*, abre una pestaña nueva (Ctrl-Shift-T en la mayoría de terminales) y ve a la misma carpeta. `pwd` te dice dónde estás:

```console
$ pwd
/home/tu/…/workshops/podman
```

### Paso 2 — Comandos, opciones y cómo descubrirlas

Casi todo comando tiene esta forma:

```text
ls  -l -a  /etc
│   │      └ argumento: sobre qué actúa
│   └ opciones: cómo lo hace (-l = formato largo, -a = incluir ocultos)
└ comando
```

- Las opciones cortas se pueden juntar: `ls -la` = `ls -l -a`.
- Muchas tienen versión larga: `-a` = `--all`.
- Algunas llevan un valor: `podman logs --tail 2 lab-reloj`, `podman run -p 8080:80 …`.

**Nadie se sabe todas las opciones.** Se buscan así:

```console
$ podman ps --help | grep -i -- -q
  -q, --quiet                Print the numeric IDs of the containers only
$ man podman-run
```

- `--help` lista todas las opciones; con `| grep` filtras (paso 3). El `--` le dice a `grep` que lo que sigue no es una opción suya.
- `man` abre el manual completo: **/** busca, **n** salta al siguiente resultado, **q** sale. Cada subcomando de Podman tiene el suyo: `man podman-run`, `man podman-volume`…
- La documentación en línea: <https://docs.podman.io>.

Los retos del taller te pedirán opciones que no se enseñan en los pasos. Esta es la forma de encontrarlas.

### Paso 3 — Tuberías: la salida de uno es la entrada del siguiente

```console
$ cat /etc/os-release | grep PRETTY
PRETTY_NAME="Ubuntu 26.04.1 LTS"
$ ls /usr/bin | wc -l
1556
```

El `|` (*pipe*) conecta la salida de un comando con la entrada del siguiente. Los más usados en el taller:

| Comando | Qué hace | Ejemplo en el taller |
|---|---|---|
| `grep TEXTO` | Deja solo las líneas que contienen TEXTO (`-i`: sin distinguir mayúsculas; `-c`: cuenta; `-q`: no imprime nada, solo dice si encontró) | `curl -s localhost:8080 \| grep title` |
| `head -N` / `tail -N` | Las primeras / últimas N líneas | `podman run … curl --version \| head -1` |
| `wc -l` | Cuenta líneas | |
| `less` | Muestra la salida página a página (**q** para salir) | `podman inspect lab-reloj \| less` |

### Paso 4 — Códigos de salida, `&&` y `||`

Cada comando, al terminar, deja un **código de salida**: `0` = todo bien, cualquier otro número = algo falló. `$?` contiene el del último comando:

```console
$ grep -q root /etc/passwd
$ echo $?
0
$ grep -q noexiste /etc/passwd
$ echo $?
1
$ ls /noexiste
ls: cannot access '/noexiste': No such file or directory
$ echo $?
2
```

Con eso puedes encadenar comandos según si funcionaron:

```console
$ grep -q root /etc/passwd && echo "encontrado"
encontrado
$ grep -q noexiste /etc/passwd || echo "no está"
no está
```

- `A && B`: ejecuta B **solo si** A salió bien.
- `A || B`: ejecuta B **solo si** A falló.

Los `check.sh` del taller funcionan exactamente así: ejecutan una comprobación y miran su código de salida. En el ejercicio 02 verás que los contenedores también tienen código de salida (y que `137` y `143` significan "muerto por una señal").

### Paso 5 — Variables y `$(…)`

```console
$ echo $USER $HOME
tu /home/tu
$ nombre=mundo
$ echo "hola $nombre"
hola mundo
$ hoy=$(date +%F)
$ echo "hoy es $hoy"
hoy es 2026-12-07
$ echo "${COLOR:-azul}"
azul
```

- `nombre=mundo` crea una variable. **Sin espacios** alrededor del `=`: `nombre = mundo` intenta ejecutar un comando llamado `nombre` (`nombre: command not found`).
- `$nombre` la usa. `$USER` y `$HOME` ya existen: tu usuario y tu carpeta personal.
- `$(comando)` se sustituye por **la salida** del comando.
- `${COLOR:-azul}` = el valor de `COLOR`, o `azul` si no está definida. Lo usarás en el `compose.yaml` del ejercicio 10.

> 💡 **Tip:** estas son variables de **tu** shell. Las variables que recibe un contenedor se pasan con `-e VAR=valor` (ejercicio 05); son mundos separados.

### Paso 6 — Comillas simples vs dobles (la más importante)

```console
$ echo "hola $nombre"
hola mundo
$ echo 'hola $nombre'
hola $nombre
```

- **Dobles** `"…"`: tu shell **sustituye** `$variables` y `$(comandos)` dentro.
- **Simples** `'…'`: el texto pasa **tal cual**, sin sustituir nada.

¿Por qué importa tanto? Porque en el taller muchas veces el texto entre comillas lo ejecuta **otra** shell: la de un contenedor. `sh -c 'texto'` lanza una shell nueva que ejecuta `texto`. Mira quién sustituye `$x` en cada caso:

```console
$ x=fuera
$ sh -c "x=dentro; echo $x"
fuera
$ sh -c 'x=dentro; echo $x'
dentro
```

Con dobles, **tu** shell cambió `$x` por `fuera` *antes* de lanzar `sh`, que recibió `x=dentro; echo fuera`. Con simples, `sh` recibió `$x` intacto y lo sustituyó ella misma.

Regla para el taller: **si el comando lo debe interpretar el contenedor, usa comillas simples.**

### Paso 7 — Redirecciones: `>` y `>>`

```console
$ mkdir -p /tmp/lab-shell
$ echo uno > /tmp/lab-shell/notas.txt
$ echo dos >> /tmp/lab-shell/notas.txt
$ cat /tmp/lab-shell/notas.txt
uno
dos
```

- `> archivo`: manda la salida a un archivo, **reemplazando** lo que tuviera.
- `>> archivo`: la **añade** al final.
- `> /dev/null`: la tira a la basura (útil cuando solo te importa el código de salida). `2> /dev/null` hace lo mismo con los mensajes de error.
- `mkdir -p` crea la carpeta (y no se queja si ya existe).

> ⚠️ **Cuidado:** `/tmp` se **vacía al reiniciar** la máquina. Si dejas el taller a medias y vuelves otro día, los archivos de `/tmp` que creaste ya no estarán.

### Paso 8 — `sh -c` y bucles: el reloj

En el ejercicio 02 crearás un contenedor que imprime la hora cada 2 segundos. Su comando es un mini-script de shell:

```text
while true; do echo "tic $(date +%T)"; sleep 2; done
└─ repite ──┘  └── cuerpo, separado por ; ──────┘ └ fin
```

- `;` separa comandos en una misma línea.
- `while true; do …; done` repite para siempre (Ctrl-C para parar). `for i in 1 2 3; do …; done` repite tres veces.
- `sleep N` espera N segundos. `date +%T` da la hora (`13:16:09`).

Ahora el error que más gente comete en el 02. Compara (cada uno tarda 3 s):

```console
$ sh -c "for i in 1 2 3; do echo tic $(date +%T); sleep 1; done"
tic 13:16:09
tic 13:16:09
tic 13:16:09
$ sh -c 'for i in 1 2 3; do echo tic $(date +%T); sleep 1; done'
tic 13:16:12
tic 13:16:13
tic 13:16:14
```

¡Con dobles el reloj se **congela**! Tu shell ejecutó `$(date +%T)` **una sola vez**, antes de lanzar `sh`, y `sh` recibió una hora fija. Con simples, `sh` ejecuta `date` en cada vuelta.

Guarda la versión buena en un archivo (lo comprueba el `check.sh`):

```console
$ sh -c 'for i in 1 2 3; do echo tic $(date +%T); sleep 1; done' > /tmp/lab-shell/reloj.txt
$ cat /tmp/lab-shell/reloj.txt
tic 13:16:20
tic 13:16:21
tic 13:16:22
```

### Paso 9 — Dentro o fuera del contenedor

Junta todo con tu primer `podman run` (se explica a fondo en el 01; aquí solo importa **dónde** ocurre cada cosa):

```console
$ podman run --rm docker.io/library/alpine:3.22 cat /etc/alpine-release > /tmp/lab-shell/version.txt
$ cat /tmp/lab-shell/version.txt
3.22.8
$ podman run --rm docker.io/library/alpine:3.22 sh -c 'cat /etc/alpine-release > /tmp/version.txt'
$ ls /tmp/version.txt
ls: cannot access '/tmp/version.txt': No such file or directory
```

```anatomia
podman run --rm docker.io/library/alpine:3.22 cat /etc/alpine-release > /tmp/lab-shell/version.txt
podman run --rm docker.io/library/alpine:3.22 → **tu** máquina: arranca un contenedor de Alpine que se borra al terminar (`--rm`)
cat /etc/alpine-release → **el contenedor**: lee un archivo de su propio sistema de archivos y lo imprime
> /tmp/lab-shell/version.txt → **tu** shell otra vez: recoge lo que imprimió el contenedor y lo guarda en tu disco
```

- En el primero, el `>` está **fuera** de las comillas: lo interpreta **tu** shell, y el archivo se crea en **tu máquina** con lo que imprimió el contenedor.
- En el segundo, el `>` está **dentro** de las comillas simples: lo interpreta la shell **del contenedor**, y el archivo se crea en el `/tmp` **del contenedor**… que desaparece con él (`--rm`).

La misma regla vale para `|`, `$(…)` y `$VARIABLES`: **lo que está fuera de las comillas ocurre en tu máquina; lo que está dentro de comillas simples, en el contenedor.**

### Paso 10 — Comandos largos y editar archivos

Los comandos largos se parten en varias líneas con `\` al final:

```console
$ echo uno \
    dos \
    tres
uno dos tres
```

El `\` dice "el comando sigue en la línea de abajo". Tiene que ser **lo último** de la línea: un espacio después de `\` lo rompe. Si copias con el botón de la guía no hay problema; si lo tecleas, ojo. También puedes escribirlo todo en una sola línea, sin los `\`.

Para **editar archivos** puedes usar tu editor gráfico de siempre o, en la terminal, `nano`:

```console
$ nano /tmp/lab-shell/nota.md
```

Escribe tu nombre, guarda con **Ctrl-O** (y Enter) y sal con **Ctrl-X**. Abajo, `nano` muestra siempre los atajos (`^` = Ctrl).

## Verifica

```console
$ bash exercises/00b-shell/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Cuenta cuántas líneas de `/etc/passwd` contienen `nologin`, en un solo comando.
2. ⭐⭐ Guarda en una variable `n` cuántos archivos hay en `/etc` y muéstralo en una frase: `En /etc hay 230 archivos`.
3. ⭐⭐ Imprime `existe` si el archivo `/etc/hostname` existe y `no existe` si no, en una sola línea.
4. ⭐⭐ **Predice** antes de ejecutar qué imprimen `sh -c "echo [$y]"` y `sh -c 'echo [$y]'` después de hacer `y=1`. Luego compruébalo.
5. ⭐ Con `--help`, encuentra la opción de `podman images` que muestra **solo los IDs** de las imágenes.

<details>
<summary>Pista 1 — qué buscar</summary>

1: `grep` tiene una opción para contar. 2: `$(…)` + `ls` + `wc -l`. 3: `test -f RUTA` sale con 0 si el archivo existe (`man test`). 4: ¿quién sustituye `$y` en cada caso? 5: lo mismo que hiciste con `podman ps` en el paso 2.

</details>

<details>
<summary>Pista 2 — casi la respuesta</summary>

1: `grep -c`. 2: `n=$(ls /etc | wc -l)` y luego `echo` con comillas **dobles**. 3: `test -f … && echo … || echo …`. 4: en la segunda, `sh` busca una variable `y` que **ella** no tiene. 5: `podman images --help | grep -i -- -q`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf /tmp/lab-shell
```

`rm -rf` borra una carpeta y todo lo que tiene, **sin preguntar**. Revisa dos veces la ruta antes de pulsar Enter.

## Resumen

| Pieza | Para qué |
|---|---|
| `$ ` | Prompt: no se teclea |
| `CMD --help \| grep -i TEXTO`, `man CMD` | Encontrar opciones |
| `A \| B` | La salida de A es la entrada de B |
| `grep`, `head`, `tail`, `wc -l`, `less` | Filtrar, recortar, contar, paginar |
| `$?` | Código de salida del último comando (0 = bien) |
| `A && B` / `A \|\| B` | B solo si A funcionó / falló |
| `var=valor`, `$var`, `${var:-defecto}` | Variables |
| `$(cmd)` | La salida de un comando, como texto |
| `"…"` / `'…'` | Sustituye variables / texto literal |
| `> f` / `>> f` / `> /dev/null` | Reemplazar / añadir / tirar la salida |
| `sh -c '…'` | Ejecutar un mini-script en otra shell (p. ej. la del contenedor) |
| `while true; do …; done` | Bucle infinito (Ctrl-C para parar) |
| `\` al final de línea | El comando sigue abajo |
| `nano archivo` | Editar en la terminal (Ctrl-O guarda, Ctrl-X sale) |

## Siguiente

👉 [01 · Alpine interactivo](../01-alpine-interactivo/README.md)
