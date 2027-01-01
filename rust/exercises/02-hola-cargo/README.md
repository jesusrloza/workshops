# 02 · Hola, Cargo

> **Objetivo:** crear, compilar y ejecutar un proyecto con Cargo; leer un error del compilador; formatear y pasar el linter; y comparar un binario de depuración con uno de *release*.

**Tiempo:** 30 min · **Conceptos:** `cargo new`, `Cargo.toml`, `src/main.rs`, `cargo run`/`check`/`build`, `target/`, macros (`println!`), *format strings*, `cargo fmt`, `cargo clippy`, perfiles `dev` y `release`

## Antes de empezar

```console
$ bash exercises/02-hola-cargo/check.sh --pre
```

Comprueba que `cargo` está en el `PATH` y que no queda un `lab/hola` de un intento anterior. Todos los comandos se escriben desde la carpeta del taller, `rust/`, salvo cuando el paso dice que entres al proyecto.

## Pasos

### Paso 1 — Crea el proyecto

```console
$ cargo new lab/hola
    Creating binary (application) `hola` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
```

`cargo new` crea una carpeta con un proyecto listo para compilar. Los proyectos del taller van en `lab/`, que Git ignora: es tu espacio de trabajo.

```console
$ find lab/hola -not -path '*/.git*'
lab/hola
lab/hola/src
lab/hola/Cargo.toml
lab/hola/src/main.rs
$ cat lab/hola/Cargo.toml
[package]
name = "hola"
version = "0.1.0"
edition = "2024"

[dependencies]
$ cat lab/hola/src/main.rs
fn main() {
    println!("Hello, world!");
}
```

| Archivo | Qué es | En TS / Python |
|---|---|---|
| `Cargo.toml` | el manifiesto: nombre, versión, edición y dependencias | `package.json` / `pyproject.toml` |
| `src/main.rs` | el punto de entrada de un **binario**: Cargo busca ahí la función `main` | `index.ts` / `__main__.py` |
| `.gitignore` | ya ignora `target/`, donde irá lo compilado | `node_modules/`, `__pycache__/` |

La **edición** (`2024`) no es la versión del compilador: es un conjunto de reglas del lenguaje que el proyecto elige. Un compilador nuevo compila proyectos de cualquier edición, y crates de ediciones distintas se usan entre sí sin problema.

> 💡 `cargo new` también inicializa un repositorio de Git en la carpeta (hay un `.git` oculto). Si no lo quieres: `cargo new --vcs none`.

### Paso 2 — Compila y ejecuta

```console
$ cd lab/hola
$ cargo run
   Compiling hola v0.1.0 (/home/ana/rust/lab/hola)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.08s
     Running `target/debug/hola`
Hello, world!
```

`cargo run` hace dos cosas: **compila** (`Compiling`) y **ejecuta** el binario (`Running`). De paso creó `Cargo.lock`, que fija la versión exacta de cada dependencia (como `package-lock.json` o `uv.lock`); en un binario se sube a Git. Vuelve a lanzarlo: como nada cambió, no recompila.

```console
$ cargo run
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.00s
     Running `target/debug/hola`
Hello, world!
```

> 🔁 **Si vienes de TS o Python:** en Python el intérprete lee tu código cada vez que lo ejecutas; en TS, `tsc` lo traduce a JavaScript y Node lo interpreta. Rust compila **antes** a código máquina: el resultado es un ejecutable que el procesador corre directamente, sin intérprete ni runtime instalado.

### Paso 3 — El binario, por dentro

Lo compilado está en `target/debug/`. Es un ejecutable normal: córrelo sin Cargo.

```console
$ ./target/debug/hola
Hello, world!
$ file target/debug/hola
target/debug/hola: ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), dynamically linked, interpreter /lib64/ld-linux-x86-64.so.2, for GNU/Linux 3.2.0, BuildID[sha1]=9b22fcba3d2aeec522d22f8852741786dcd0ffd9, with debug_info, not stripped
$ ldd target/debug/hola
	linux-vdso.so.1 (0x00007b4e0df3e000)
	libgcc_s.so.1 => /usr/lib/x86_64-linux-gnu/libgcc_s.so.1 (0x00007b4e0de9d000)
	libc.so.6 => /usr/lib/x86_64-linux-gnu/libc.so.6 (0x00007b4e0dc00000)
	/lib64/ld-linux-x86-64.so.2 (0x00007b4e0df41000)
```

`ldd` lista las bibliotecas que el binario necesita al arrancar: solo la libc del sistema. Todo tu código y la biblioteca estándar de Rust van **dentro** del ejecutable. Para llevarlo a otra máquina Linux basta con copiar el archivo; no hay que instalar Rust allí. En el reto 5 lo harás 100 % estático, sin depender ni de la libc.

### Paso 4 — `println!` y las *format strings*

Abre `src/main.rs` en tu editor (desde `rust/`: `code lab/hola`, o el que uses) y cámbialo por esto:

```rust
fn main() {
    let taller = "Rust";
    let ejercicio = 2;
    println!("¡Hola, {taller}!");
    println!("Vas en el ejercicio {ejercicio} de {}", 12);
    println!("Depuración: {:?}", (taller, ejercicio));
}
```

```console
$ cargo run
   Compiling hola v0.1.0 (/home/ana/rust/lab/hola)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.05s
     Running `target/debug/hola`
¡Hola, Rust!
Vas en el ejercicio 2 de 12
Depuración: ("Rust", 2)
```

- `let` declara una variable. No escribiste ningún tipo: el compilador los **infiere** (`&str` y `i32`). Con rust-analyzer los ves en gris en el editor.
- `println!` lleva `!` porque es una **macro**, no una función: se expande en tiempo de compilación, y por eso el compilador puede comprobar que cada `{}` tiene su valor.
- `{taller}` mete una variable por su nombre, como una *f-string* de Python o un *template literal* de TS. `{}` toma el siguiente argumento y `{:?}` usa el formato de **depuración** (`Debug`), que sirve para casi cualquier tipo, incluidas tuplas como `(taller, ejercicio)`.

> 🔁 **Si vienes de TS o Python:** `{x}` ≈ `` `${x}` `` ≈ `f"{x}"`; `{:?}` ≈ `console.log(obj)` ≈ `repr(obj)`. Y `{:.2}`, `{:>8}` o `{:08.3}` funcionan como en las f-strings de Python.

### Paso 5 — Tu primer error del compilador

Equivócate a propósito: escribe mal el nombre de la variable.

```rust
fn main() {
    let taller = "Rust";
    println!("¡Hola, {tallr}!");
}
```

Esta vez usa `cargo check`, que revisa el código **sin** generar el binario (más rápido):

```console
$ cargo check
    Checking hola v0.1.0 (/home/ana/rust/lab/hola)
error[E0425]: cannot find value `tallr` in this scope
 --> src/main.rs:3:23
  |
3 |     println!("¡Hola, {tallr}!");
  |                       ^^^^^ not found in this scope
  |
help: a local variable with a similar name exists
  |
3 |     println!("¡Hola, {taller}!");
  |                           +

For more information about this error, try `rustc --explain E0425`.
error: could not compile `hola` (bin "hola") due to 1 previous error
```

Léelo de arriba abajo, siempre igual: **qué** pasa (`error[E0425]` y una frase), **dónde** (`src/main.rs:3:23`, línea 3, columna 23, con el trozo subrayado) y **cómo arreglarlo** (`help:`, aquí con el cambio exacto). Los mensajes de error de Rust son famosos por eso: tómalos como un compañero que revisa tu código, no como un regaño.

> 🔁 **Si vienes de TS o Python:** en Python este error solo aparecería al **ejecutar** esa línea (un `NameError`), quizá en producción. `cargo check` es como `tsc --noEmit` o `mypy`, pero no es opcional: si no pasa, no hay binario.

### Paso 6 — Formato automático: `cargo fmt`

Escribe el programa con un formato descuidado:

```rust
fn main() {
  let taller="Rust";
  let ejercicio=2;
    if ejercicio == 2 { println!("¡Hola, {taller}!"); }
  println!("Vas en el ejercicio {} de {}", ejercicio, 12);
}
```

`cargo fmt --check` te dice qué cambiaría, sin tocar nada (útil en CI):

```console
$ cargo fmt --check
Diff in /home/ana/rust/lab/hola/src/main.rs:1:
 fn main() {
-  let taller="Rust";
-  let ejercicio=2;
-    if ejercicio == 2 { println!("¡Hola, {taller}!"); }
-  println!("Vas en el ejercicio {} de {}", ejercicio, 12);
+    let taller = "Rust";
+    let ejercicio = 2;
+    if ejercicio == 2 {
+        println!("¡Hola, {taller}!");
+    }
+    println!("Vas en el ejercicio {} de {}", ejercicio, 12);
 }
 
$ cargo fmt
```

`cargo fmt` reescribe los archivos con **el** estilo de Rust. No hay que discutir estilos en el equipo: todo el ecosistema usa el mismo.

### Paso 7 — Argumentos de la línea de comandos

Ahora un programa útil: saludar a quien le pases como argumento.

```rust
use std::env;

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.len() == 0 {
        println!("¡Hola, mundo!");
    } else {
        println!("¡Hola, {}!", args[0]);
    }
}
```

- `use std::env;` trae el módulo `env` de la biblioteca estándar, como un `import`.
- `env::args()` da los argumentos uno a uno; el primero es el nombre del programa, por eso `.skip(1)`. `.collect()` los junta en un `Vec<String>`, una lista que crece. Aquí sí hay que escribir el tipo: `collect` puede construir muchas colecciones y necesita saber cuál quieres.
- `if` no lleva paréntesis, pero las llaves son obligatorias.

Con `cargo run`, lo que va después de `--` es para tu programa, no para Cargo:

```console
$ cargo run -- Ana
   Compiling hola v0.1.0 (/home/ana/rust/lab/hola)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.06s
     Running `target/debug/hola Ana`
¡Hola, Ana!
```

Funciona, pero pásale el *linter*:

```console
$ cargo clippy
    Checking hola v0.1.0 (/home/ana/rust/lab/hola)
warning: length comparison to zero
 --> src/main.rs:5:8
  |
5 |     if args.len() == 0 {
  |        ^^^^^^^^^^^^^^^ help: using `is_empty` is clearer and more explicit: `args.is_empty()`
  |
  = help: for further information visit https://rust-lang.github.io/rust-clippy/rust-1.100.0/index.html#len_zero
  = note: `#[warn(clippy::len_zero)]` on by default

warning: `hola` (bin "hola") generated 1 warning (run `cargo clippy --fix --bin "hola" -p hola -- ` to apply 1 suggestion)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.04s
```

**Clippy** conoce cientos de patrones (más de 700 *lints*) que compilan pero tienen una forma más clara, más rápida o más correcta en Rust. Es la manera más rápida de aprender a escribir Rust «idiomático».

### Paso 8 — Haz caso a Clippy

Cambia `args.len() == 0` por `args.is_empty()` y vuelve a pasarlo:

```console
$ cargo clippy
    Checking hola v0.1.0 (/home/ana/rust/lab/hola)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.02s
```

Sin avisos. `cargo clippy --fix` habría aplicado el cambio por ti.

### Paso 9 — *Debug* contra *release*

Hasta ahora compilaste en el perfil `dev`: rápido de compilar, sin optimizar y con información de depuración. Para entregar se usa `--release`:

```console
$ cargo build --release
   Compiling hola v0.1.0 (/home/ana/rust/lab/hola)
    Finished `release` profile [optimized] target(s) in 0.10s
$ ls -lh target/debug/hola target/release/hola
-rwxrwxr-x 2 ana ana 4.4M Dec 15 10:52 target/debug/hola
-rwxrwxr-x 2 ana ana 441K Dec 15 10:52 target/release/hola
$ ./target/release/hola Ana
¡Hola, Ana!
```

| Perfil | Comando | Compila | El binario | Para |
|---|---|---|---|---|
| `dev` | `cargo build`, `cargo run` | rápido | lento, grande, con chequeos extra (lo verás en el 03) | desarrollar |
| `release` | `cargo build --release` | lento (optimiza) | rápido y pequeño | entregar y medir |

Compara cuánto tarda en arrancar con lo que tarda Python en imprimir lo mismo:

```console
$ time ./target/release/hola Ana
¡Hola, Ana!

real	0m0.001s
user	0m0.000s
sys	0m0.001s
$ time python3 -c 'print("¡Hola, Ana!")'
¡Hola, Ana!

real	0m0.010s
user	0m0.008s
sys	0m0.002s
```

Un milisegundo contra diez: Python tiene que arrancar el intérprete antes de hacer nada. En un programa tan corto, casi todo el tiempo es ese arranque. Las comparaciones de verdad, con trabajo real, llegan en el ejercicio de la migración.

> ⚠️ **Mide siempre en `--release`.** El perfil `dev` puede ser de 10 a 100 veces más lento. Mucha gente que «prueba Rust y no lo nota más rápido» midió sin `--release`.

## Verifica

Vuelve a la carpeta del taller y ejecuta el check:

```console
$ cd ../..
$ bash exercises/02-hola-cargo/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ Haz que el programa diga también cuántos argumentos recibió: `¡Hola, Ana! (1 argumento)`.
2. ⭐ Rompe el programa de otras dos formas (quita un `;`, cambia una `"` por `'`) y lee los errores. ¿Te dice cómo arreglarlo?
3. ⭐⭐ Usa `rustc --explain` con el código del error del paso 5. ¿Qué otros casos explica?
4. ⭐⭐ Haz el binario de *release* más pequeño con una sección `[profile.release]` en `Cargo.toml`. ¿Hasta dónde baja?
5. ⭐⭐⭐ Compila un binario **100 % estático** (que `ldd` diga `statically linked`) para poder copiarlo a cualquier Linux, incluida una imagen de contenedor vacía (`FROM scratch`).

<details>
<summary>Pistas</summary>

- **1.** `args.len()`. Si quieres el plural bien puesto, un `if` también es una expresión: `let s = if … { "" } else { "s" };`.
- **4.** Busca en la documentación de Cargo las claves `strip`, `opt-level`, `lto` y `panic` de los perfiles.
- **5.** El target `x86_64-unknown-linux-musl` (`rustup target add`, y `cargo build --target`).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

El proyecto no estorba al siguiente ejercicio, pero `target/` crece rápido (aquí, unos 6 MB; en proyectos con dependencias, cientos). Para repetir el ejercicio desde cero, borra el proyecto:

```console
$ rm -rf lab/hola
```

Si prefieres conservar tu código, `cargo clean` (dentro del proyecto) borra solo `target/`.
