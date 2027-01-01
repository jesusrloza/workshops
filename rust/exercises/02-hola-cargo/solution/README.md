# Soluciones · 02

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. Para ponerte al día desde `lab/hola`: `cp ../../exercises/02-hola-cargo/solution/main.rs src/main.rs`.

**1.**
```rust
use std::env;

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let n = args.len();
    let s = if n == 1 { "" } else { "s" };
    if args.is_empty() {
        println!("¡Hola, mundo! ({n} argumentos)");
    } else {
        println!("¡Hola, {}! ({n} argumento{s})", args[0]);
    }
}
```
```console
$ cargo run -q -- Ana
¡Hola, Ana! (1 argumento)
$ cargo run -q -- Ana Luis
¡Hola, Ana! (2 argumentos)
```
`-q` (*quiet*) oculta los mensajes de Cargo y deja solo la salida del programa. El `if … { "" } else { "s" }` devuelve un valor: en Rust `if` es una expresión, como el ternario `cond ? a : b` de TS o `a if cond else b` de Python.

**2.** Sin el `;` de `let taller = "Rust"`:
```text
error: expected `;`, found `println`
 --> src/main.rs:2:24
  |
2 |     let taller = "Rust"
  |                        ^ help: add `;` here
3 |     println!("{taller}");
  |     ------- unexpected token
```
Con `'Rust'`:
```text
error: character literal may only contain one codepoint
 --> src/main.rs:2:18
  |
2 |     let taller = 'Rust';
  |                  ^^^^^^
  |
help: if you meant to write a string literal, use double quotes
  |
2 -     let taller = 'Rust';
2 +     let taller = "Rust";
  |
```
En Rust `'a'` es un `char` (un solo carácter) y `"a"` es texto; en TS y Python dan igual. Las dos veces, el `help:` trae el arreglo exacto.

**3.**
```console
$ rustc --explain E0425 | head -5
An unresolved name was used.

Erroneous code examples:

```
```
También cubre nombres de módulos o funciones que no existen y el uso de `Self` fuera de su lugar. Cada código de error tiene su página, con ejemplos que fallan y su versión corregida.

**4.** Añade al final de `Cargo.toml`:
```toml
[profile.release]
strip = true        # quita los símbolos de depuración
opt-level = "z"     # optimiza para tamaño en lugar de velocidad
lto = true          # optimiza entre crates al enlazar (compila más lento)
panic = "abort"     # sin el código que «desenrolla» la pila tras un pánico
```
```console
$ cargo build --release
    Finished `release` profile [optimized] target(s) in 1.45s
$ ls -lh target/release/hola
-rwxrwxr-x 2 ana ana 279K Dec 15 10:55 target/release/hola
```
De 441 K a 279 K. `opt-level = "z"` cambia velocidad por tamaño: tiene sentido en herramientas pequeñas o en WebAssembly. En un servidor suele interesar más `opt-level = 3`, el valor por defecto.

**5.**
```console
$ rustup target add x86_64-unknown-linux-musl
info: downloading component rust-std
$ cargo build --release --target x86_64-unknown-linux-musl
    Finished `release` profile [optimized] target(s) in 1.43s
$ file target/x86_64-unknown-linux-musl/release/hola
target/x86_64-unknown-linux-musl/release/hola: ELF 64-bit LSB pie executable, x86-64, version 1 (SYSV), static-pie linked, BuildID[sha1]=e1fbe08022a95541b67de421cb970a27b207beb3, stripped
$ ldd target/x86_64-unknown-linux-musl/release/hola
	statically linked
$ ls -lh target/x86_64-unknown-linux-musl/release/hola
-rwxrwxr-x 2 ana ana 373K Dec 15 10:56 target/x86_64-unknown-linux-musl/release/hola
```
(Con el perfil del reto 4 en `Cargo.toml`.) musl es otra libc, pensada para enlazarse dentro del binario. El resultado corre en cualquier Linux x86-64 y cabe en una imagen `FROM scratch` de unos 400 KB, donde una imagen con Python ocupa más de 100 MB. Lo usarás con Podman en el segundo taller de la serie.
