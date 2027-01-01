# 🦀 Fundamentos de Rust

> Rust de lo básico a lo avanzado, para quien ya programa en otro lenguaje (los ejemplos comparan con TypeScript y Python). Instalas Rust, aprendes el lenguaje apoyándote en lo que ya sabes y terminas reescribiendo en Rust un script real de Python, comprobando que da la misma salida y midiendo la diferencia.

**Estado:** disponible, del 00 al 12. Es el primero de una serie de tres talleres (ver «La serie» en [00 · Conceptos](docs/md/00-conceptos.md) y el [ROADMAP](../docs/ROADMAP.md)).

## Requisitos

- Saber programar en algún lenguaje (TS, JS o Python son los que se usan para comparar).
- Soltura básica con la terminal.
- Linux, macOS o Windows con WSL. `curl` y un compilador de C para el enlazador (el ejercicio 01 dice cómo instalarlos).
- ~2 GB de disco para Rust y sus herramientas. Sin cuentas ni servicios de pago.

## Cómo usarlo

```console
$ cd rust
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual
```

Cada ejercicio tiene un `check.sh` que verifica tu trabajo, y `check.sh --pre` que te dice si puedes empezarlo. Los proyectos que creas van en `lab/`, que Git ignora; `bash scripts/cleanup.sh` los borra todos.

## Ruta de aprendizaje

| # | Ejercicio | Aprenderás | Estado |
|---|---|---|---|
| 00 | [Conceptos](docs/md/00-conceptos.md) | qué es Rust, por qué se migra, qué cuesta, el mapa de TS/Python a Rust | ✅ |
| 01 | [Instalación](exercises/01-instalacion/README.md) | rustup, toolchains, componentes, editor y documentación offline, en cualquier sistema | ✅ |
| 02 | [Hola, Cargo](exercises/02-hola-cargo/README.md) | `cargo new/run/check/build`, leer errores, `fmt`, `clippy`, *debug* contra *release* | ✅ |
| 03 | [Variables y tipos](exercises/03-variables-tipos/README.md) | `let`/`mut`, enteros con tamaño y desbordamiento, conversiones, `&str`/`String`, tuplas, arrays | ✅ |
| 04 | [Funciones y control de flujo](exercises/04-funciones/README.md) | todo es una expresión: `if`, `match` básico, `loop`/`while`/`for`, bloques que devuelven valor | ✅ |
| 05 | [Ownership y borrowing](exercises/05-ownership/README.md) | mover, clonar, prestar (`&`, `&mut`), vistas (`&str`) y leer al *borrow checker* | ✅ |
| 06 | [Structs, enums y `match`](exercises/06-structs-enums/README.md) | la línea de log como `struct`, el estado HTTP como `enum`; uniones de TS con superpoderes | ✅ |
| 07 | [Errores: `Option` y `Result`](exercises/07-errores/README.md) | adiós a `null` y a las excepciones: `?`, errores propios, cuándo vale `unwrap` | ✅ |
| 08 | [Colecciones e iteradores](exercises/08-colecciones/README.md) | `Vec`, `HashMap`, `HashSet`, *closures*, `map`/`filter`/`collect`; la misma salida que el script de Python | ✅ |
| 09 | [Traits y genéricos](exercises/09-traits/README.md) | `Display`, `Error`, `From` y lo que hace `?`, `derive`, genéricos con condiciones, `impl Trait`; interfaces de TS y `Protocol` de Python | ✅ |
| 10 | [Módulos, crates y pruebas](exercises/10-modulos/README.md) | `lib.rs` + `main.rs`, `pub` y `mod`, `cargo test`, *doc tests*, dependencias (`clap`), `Cargo.lock` y trabajo offline | ✅ |
| 11 | [La migración](exercises/11-migracion/README.md) | prueba diferencial con casos raros, semántica frente a sintaxis, diferencias conocidas, `regex`, medir *debug*/*release* y memoria, leer por partes con `BufRead` | ✅ |
| 12 | [Reto final](exercises/12-reto-final/README.md) | una función nueva (`--clases`) en las dos versiones, guiada por pruebas: especificación, regresión, rojo y verde | ✅ |

## Convenciones

- Los comandos con `$` se escriben en la terminal, desde `rust/`, salvo cuando el paso dice que entres al proyecto (`cd lab/NOMBRE`). Debajo va la salida **real**; tus números de versión, tiempos y direcciones serán otros.
- El código Rust se escribe en `src/main.rs` del proyecto, con tu editor. Cada versión intermedia está en `solution/pasoN.rs`.
- Los bloques de **anatomía** explican un comando o una línea de código pieza a pieza: en la guía HTML cada pieza va subrayada en color y numerada.
- Avisos: 💡 consejo, ⚠️ cuidado, 🔁 la equivalencia en TS o Python, 🐚 explicación de la shell (plegable).
- Retos con dificultad (⭐ a ⭐⭐⭐) y pistas. Desde el 03, los retos son **funciones con pruebas**: `cargo test` dice cuándo están bien.

## Para quien edita el taller

- Las páginas HTML se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- Prueba de punta a punta: `python3 scripts/test-workshop.py --dry-run` (y sin `--dry-run` para ejecutarla). Este taller solo crea archivos en `rust/lab/` y no necesita una VM. Lo que el alumno escribe en el editor lo copia el probador desde `solution/` (`[test.before_step]` en `workshop.toml`).
- `referencia/` tiene el script de Python que se migra y el generador de logs sintéticos.
