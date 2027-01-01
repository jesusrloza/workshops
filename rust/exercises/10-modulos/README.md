# 10 · Módulos, crates y pruebas

> **Objetivo:** convertir el programa del 09 en un proyecto de verdad: la lógica en una **biblioteca** (`lib.rs`) con sus módulos, un binario pequeño (`main.rs`) que la usa, **pruebas** unitarias y de documentación con `cargo test`, y la primera **dependencia** externa, `clap`, para leer `--top N` igual que el script de Python. Al final, el proyecto se compila también sin red.

**Tiempo:** 50 min · **Conceptos:** paquete y *crate*, `lib.rs` y `main.rs`, `pub` y la privacidad por defecto, `mod` y un módulo por archivo, `use`, `#[cfg(test)]`, `#[test]`, `assert_eq!`, *doc tests*, `cargo add`, `Cargo.lock`, `#[derive(Parser)]`, `cargo tree`, `--offline`

Hasta ahora todo vivía en `main.rs`. Eso no se puede probar por piezas ni reutilizar: en el taller siguiente (9b), el mismo núcleo servirá a una API, a Python y al navegador. El primer paso es separar **qué calcula** el programa (la biblioteca) de **cómo se usa** desde la terminal (el binario).

## Antes de empezar

```console
$ bash exercises/10-modulos/check.sh --pre
```

## Pasos

### Paso 1 — El proyecto

El proyecto se llama como el script de Python, `logstats`: en el 11 será la migración. Parte del final del 09.

```console
$ cargo new lab/logstats
    Creating binary (application) `logstats` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ cp exercises/09-traits/solution/main.rs lab/logstats/src/main.rs
$ python3 referencia/genera-log.py 1000 > lab/accesos.log
$ cd lab/logstats
$ cargo run -q -- ../accesos.log
peticiones: 1000
inválidas:  0
ips únicas: 188
bytes:      27832201
errores:    150 (15.0 %)
top 3 rutas:
       136  /static/style.css
       132  /index.html
       127  /static/app.js
```

En este ejercicio el proyecto tiene varios archivos. Cada versión completa de `src/` está en [`solution/`](solution/) como `pasoN/src/`, y la final en `solution/src/`.

### Paso 2 — Una biblioteca y un binario

Crea `src/lib.rs` y **mueve** a él todo lo que hay en `main.rs` salvo `main`: los `use`, los tipos, los `impl` y las funciones. De los `use`, `env` y `fs` no hacen falta en la biblioteca (solo los usa `main`).

`src/main.rs` queda así:

```rust
use std::env;
use std::error::Error;
use std::fs;

fn main() -> Result<(), Box<dyn Error>> {
    let archivo = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&archivo).map_err(|e| format!("{archivo}: {e}"))?;
    print!("{}", logstats::resumir(&texto, 3));
    Ok(())
}
```

```console
$ cargo run -q -- ../accesos.log
warning: struct `Peticion` is never constructed
 --> src/lib.rs:6:8
  |
6 | struct Peticion {
  |        ^^^^^^^^
  |
  = note: `#[warn(dead_code)]` (part of `#[warn(unused)]`) on by default

warning: enum `ErrorLinea` is never used
  --> src/lib.rs:14:6
   |
14 | enum ErrorLinea {
   |      ^^^^^^^^^^

warning: associated function `desde_linea` is never used
  --> src/lib.rs:33:8
   |
32 | impl Peticion {
   | ------------- associated function in this implementation
33 |     fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
   |        ^^^^^^^^^^^

warning: struct `Resumen` is never constructed
  --> src/lib.rs:53:8
   |
53 | struct Resumen {
   |        ^^^^^^^

warning: function `contar` is never used
  --> src/lib.rs:83:4
   |
83 | fn contar<T: Eq + Hash>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
   |    ^^^^^^

warning: function `mas_frecuentes` is never used
  --> src/lib.rs:91:4
   |
91 | fn mas_frecuentes<T: Ord>(cuenta: HashMap<T, usize>, n: usize) -> Vec<(T, usize)> {
   |    ^^^^^^^^^^^^^^

warning: function `resumir` is never used
  --> src/lib.rs:98:4
   |
98 | fn resumir(texto: &str, n_top: usize) -> Resumen {
   |    ^^^^^^^

error[E0603]: function `resumir` is private
  --> src/main.rs:8:28
   |
 8 |     print!("{}", logstats::resumir(&texto, 3));
   |                            ^^^^^^^ private function
   |
note: the function `resumir` is defined here
  --> src/lib.rs:98:1
   |
98 | fn resumir(texto: &str, n_top: usize) -> Resumen {
   | ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^

For more information about this error, try `rustc --explain E0603`.
error: could not compile `logstats` (bin "logstats") due to 1 previous error
```

Siete avisos y un error cuentan la misma historia:

- Un **paquete** (lo que crea `cargo new`, con su `Cargo.toml`) puede tener dos ***crates***, dos unidades que se compilan por separado: la **biblioteca** (`src/lib.rs`, que se llama como el paquete, `logstats`) y el **binario** (`src/main.rs`). El binario usa la biblioteca como si fuera de otra persona: `logstats::resumir`.
- En Rust, **todo es privado** por defecto. Desde fuera de la biblioteca, `resumir` no existe (E0603). Y como dentro nadie usa nada, todo es código muerto: de ahí los avisos.

### Paso 3 — `pub`: lo que la biblioteca ofrece

Añade `pub` delante de `fn resumir` y de `struct Resumen`:

```rust
pub struct Resumen {
```

```rust
pub fn resumir(texto: &str, n_top: usize) -> Resumen {
```

```console
$ cargo run -q -- ../accesos.log
peticiones: 1000
inválidas:  0
ips únicas: 188
bytes:      27832201
errores:    150 (15.0 %)
top 3 rutas:
       136  /static/style.css
       132  /index.html
       127  /static/app.js
```

- `Resumen` también necesita `pub`: aparece en la firma de una función pública. Sin él, el compilador avisa de que el tipo «es más privado» que la función y `main` no podría usar lo que recibe.
- Sus **campos** siguen privados: `main` solo lo muestra con `{}`, y el `Display` vive dentro de la biblioteca. Lo público es un contrato con quien te usa; cuanto menos ofrezcas, más libre eres para cambiar el resto.
- Los avisos de código muerto desaparecen: todo se usa, directa o indirectamente, desde `resumir`.

> 🔁 **Si vienes de TS o Python:** `pub` es el `export` de TS. En Python todo es público y el `_` delante del nombre es solo una convención; en Rust, la privacidad la comprueba el compilador.

### Paso 4 — Un módulo por archivo

`lib.rs` mezcla dos temas: cómo se lee **una línea** y cómo se **resume** el log. Separa el primero en su propio módulo. Crea `src/peticion.rs` y mueve a él `Peticion`, `ErrorLinea` y sus tres `impl`, con estos cambios:

```rust
//! Una línea del log de accesos, ya interpretada
use std::error::Error;
use std::fmt;

pub struct Peticion {
    pub ip: String,
    pub ruta: String,
    pub estado: u16,
    pub bytes: u64,
}

#[derive(Debug)]
pub enum ErrorLinea {
```

Y `pub` también en `pub fn desde_linea`. El principio de `lib.rs` queda así (sin `use std::error::Error`, que ya no usa):

```rust
//! Resumen de un log de accesos: la versión en Rust de `referencia/logstats.py`
mod peticion;

use peticion::Peticion;
use std::collections::{HashMap, HashSet};
use std::fmt;
use std::hash::Hash;
```

```console
$ cargo run -q -- ../accesos.log | head -n 3
peticiones: 1000
inválidas:  0
ips únicas: 188
```

```text
lab/logstats/
├── Cargo.toml
└── src/
    ├── lib.rs        ← la biblioteca: mod peticion; Resumen, contar, resumir…
    ├── peticion.rs   ← el módulo peticion: Peticion y ErrorLinea
    └── main.rs       ← el binario: lee los argumentos y llama a resumir
```

- `mod peticion;` le dice al compilador: «hay un módulo `peticion`; su código está en `src/peticion.rs`». Sin esa línea, el archivo se ignora, aunque exista.
- `use peticion::Peticion;` trae el nombre para escribir `Peticion` y no `peticion::Peticion`.
- La privacidad funciona igual entre módulos: `resumir` lee `p.ip` y llama a `desde_linea`, así que los dos necesitan `pub`. En cambio, el módulo es privado (`mod`, no `pub mod`): quien use la biblioteca no ve `Peticion`. Con `pub mod peticion;` la vería como `logstats::peticion::Peticion`.
- `//!` documenta el archivo entero (el módulo); `///`, lo que viene justo debajo.

| Escribes | Quién lo ve |
|---|---|
| nada | el módulo donde está y sus submódulos |
| `pub` | quien pueda ver el módulo que lo contiene |
| `pub(crate)` | todo el *crate*, pero nadie de fuera |

> 🔁 **Si vienes de TS o Python:** en los dos, cada archivo **ya es** un módulo y se importa con `import`. En Rust el árbol de módulos se declara: `mod peticion;` en el padre. Y `use` no carga nada; solo acorta nombres.

### Paso 5 — Pruebas unitarias

Las pruebas se escriben junto al código que prueban. Añade `PartialEq` al `derive` de `ErrorLinea` (para compararlo con `assert_eq!`) y esto al final de `src/peticion.rs`:

```rust
#[cfg(test)]
mod tests {
    use super::*;

    const LINEA: &str = r#"10.0.0.51 - - [15/Dec/2026:10:00:00 +0000] "GET /static/app.js HTTP/1.1" 500 39055 "-" "curl/8.20""#;

    #[test]
    fn lee_una_linea_buena() {
        let p = Peticion::desde_linea(LINEA).unwrap();
        assert_eq!(p.ip, "10.0.0.51");
        assert_eq!(p.ruta, "/static/app.js");
        assert_eq!(p.estado, 500);
        assert_eq!(p.bytes, 39055);
    }

    #[test]
    fn linea_corta() {
        let error = Peticion::desde_linea("basura").err();
        assert_eq!(error, Some(ErrorLinea::Corta(1)));
    }

    #[test]
    fn estado_que_no_es_un_numero() {
        let linea = LINEA.replace(" 500 ", " 5OO ");
        let error = Peticion::desde_linea(&linea).err();
        assert_eq!(error, Some(ErrorLinea::Estado("5OO".to_string())));
    }
}
```

Y al final de `src/lib.rs`, dos pruebas del resumen, entre ellas la del log vacío que arreglaste en el 09:

```rust
#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn log_vacio() {
        let resumen = resumir("", 3);
        assert_eq!(resumen.peticiones, 0);
        assert!(resumen.to_string().contains("errores:    0 (0.0 %)"));
    }

    #[test]
    fn cuenta_las_invalidas() {
        let texto = "basura\notra línea mala\n";
        assert_eq!(resumir(texto, 3).invalidas, 2);
    }
}
```

```console
$ cargo test 2>&1 | grep -E '^test |test result|Running|Doc-tests'
     Running unittests src/lib.rs (target/debug/build/logstats/59e53487a5dfcbc9/out/logstats-59e53487a5dfcbc9)
test peticion::tests::estado_que_no_es_un_numero ... ok
test peticion::tests::linea_corta ... ok
test peticion::tests::lee_una_linea_buena ... ok
test tests::log_vacio ... ok
test tests::cuenta_las_invalidas ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
     Running unittests src/main.rs (target/debug/build/logstats/7187fb91b8198cb2/out/logstats-7187fb91b8198cb2)
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
   Doc-tests logstats
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

- `#[cfg(test)]` compila lo que viene debajo **solo** con `cargo test`: las pruebas no van en el binario final.
- `mod tests` es un módulo más, **dentro** del que prueba; `use super::*` trae todo lo del padre. Como es un submódulo, ve lo privado: `resumen.peticiones` no es `pub` y la prueba lo lee.
- `#[test]` marca una función como prueba. Pasa si termina; falla si hay un pánico, y eso es lo que hacen `assert!` (la condición no se cumple), `assert_eq!` (los dos valores son distintos) y `unwrap()` (con un `Err`).
- `r#"…"#` es un texto **literal**: las comillas de dentro no hay que escaparlas.
- `cargo test` compila tres cosas: las pruebas de la biblioteca, las del binario (ninguna) y los *doc tests* (todavía ninguno, en el paso siguiente). Las pruebas corren **en paralelo**, por eso el orden cambia, y su salida (el `eprintln!` de `cuenta_las_invalidas`) se oculta salvo si fallan.
- `cargo test linea` solo ejecuta las pruebas cuyo nombre contiene `linea`.

> 🔁 **Si vienes de TS o Python:** es Jest o Vitest, o `pytest`, pero sin instalar nada: viene con `cargo`. La diferencia de costumbre: en Rust, las pruebas unitarias viven en el mismo archivo que el código, no en una carpeta aparte (esa carpeta, `tests/`, existe y es para las pruebas de integración, que usan solo lo público).

### Paso 6 — Ejemplos que se prueban solos

Añade un comentario `///` con un ejemplo encima de `contar` y de `mas_frecuentes`, y hazlas `pub`:

```rust
/// Cuenta cuántas veces aparece cada elemento.
///
/// ```
/// let cuenta = logstats::contar(["/", "/login", "/"].into_iter());
/// assert_eq!(cuenta["/"], 2);
/// assert_eq!(cuenta["/login"], 1);
/// ```
pub fn contar<T: Eq + Hash>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
```

```rust
/// Los `n` más frecuentes, del que más al que menos; si empatan, en orden.
///
/// ```
/// use std::collections::HashMap;
///
/// let cuenta = HashMap::from([("/login", 2), ("/", 2), ("/api", 5)]);
/// let top = logstats::mas_frecuentes(cuenta, 2);
/// assert_eq!(top, [("/api", 5), ("/", 2)]);
/// ```
pub fn mas_frecuentes<T: Ord>(cuenta: HashMap<T, usize>, n: usize) -> Vec<(T, usize)> {
```

```console
$ cargo test 2>&1 | grep -E '^test |test result|Doc-tests'
test peticion::tests::estado_que_no_es_un_numero ... ok
test peticion::tests::lee_una_linea_buena ... ok
test peticion::tests::linea_corta ... ok
test tests::log_vacio ... ok
test tests::cuenta_las_invalidas ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
   Doc-tests logstats
test src/lib.rs - contar (line 41) ... ok
test src/lib.rs - mas_frecuentes (line 56) ... ok
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```

- Un bloque de código dentro de un `///` es un ***doc test***: `cargo test` lo compila y lo ejecuta como si fuera un programa aparte que usa tu biblioteca. Si el ejemplo deja de ser cierto, la prueba falla: la documentación no puede quedarse vieja.
- Por eso `contar` y `mas_frecuentes` necesitan `pub`: el ejemplo es código **de fuera**, y escribe la ruta completa, `logstats::contar`.
- El mismo texto es la documentación de la biblioteca: `cargo doc --open` la genera en HTML, con los ejemplos, como la de la biblioteca estándar del 01.

### Paso 7 — Una dependencia: `clap`

Falta leer `--top N` como el script de Python. Podrías hacerlo a mano con `env::args()` (lo harás en el reto 4), pero lo normal es usar `clap`, el *crate* que usan casi todas las herramientas de terminal escritas en Rust. Añádelo:

```console
$ cargo add clap --features derive
    Updating crates.io index
      Adding clap v4.6.10 to dependencies
             Features:
             + color
             + derive
             + error-context
             + help
             + std
             + suggestions
             + usage
             - cargo
             - debug
             - deprecated
             - env
             - string
             - unicode
             - unstable-derive-ui-tests
             - unstable-doc
             - unstable-ext
             - unstable-markdown
             - unstable-styles
             - unstable-v5
             - wrap_help
    Updating crates.io index
     Locking 21 packages to highest Rust 1.100.1 compatible versions
```

```anatomia
$ cargo add clap --features derive
cargo add → añade una dependencia al `Cargo.toml` (la sección `[dependencies]`)
clap → el *crate*, tal como se llama en crates.io; sin versión, la más nueva
--features derive → activa una parte opcional del crate: aquí, el `#[derive(Parser)]` que usarás ahora
```

Cambia `src/main.rs` entero por este:

```rust
use clap::Parser;
use std::error::Error;
use std::fs;

/// Resume un log de accesos: peticiones, bytes, errores y las rutas más pedidas
#[derive(Parser)]
#[command(version)]
struct Args {
    /// El archivo del log
    archivo: String,
    /// Cuántas rutas mostrar
    #[arg(long, default_value_t = 5)]
    top: usize,
}

fn main() -> Result<(), Box<dyn Error>> {
    let args = Args::parse();
    let texto = fs::read_to_string(&args.archivo).map_err(|e| format!("{}: {e}", args.archivo))?;
    print!("{}", logstats::resumir(&texto, args.top));
    Ok(())
}
```

```console
$ cargo run -q -- --help
Resume un log de accesos: peticiones, bytes, errores y las rutas más pedidas

Usage: logstats [OPTIONS] <ARCHIVO>

Arguments:
  <ARCHIVO>  El archivo del log

Options:
      --top <TOP>  Cuántas rutas mostrar [default: 5]
  -h, --help       Print help
  -V, --version    Print version
$ cargo run -q -- ../accesos.log --top tres
error: invalid value 'tres' for '--top <TOP>': invalid digit found in string

For more information, try '--help'.
$ diff <(python3 ../../referencia/logstats.py ../accesos.log) <(cargo run -q -- ../accesos.log)
$ diff <(python3 ../../referencia/logstats.py ../accesos.log --top 3) <(cargo run -q -- ../accesos.log --top 3)
```

Las dos comparaciones, sin salida: la misma interfaz y la misma salida que Python, con y sin `--top`.

- `#[derive(Parser)]` es un `derive` como el de `Debug`, pero escrito por `clap` (una **macro procedimental**): lee tu `struct` y genera el código que interpreta los argumentos. Los nombres de los campos son los de las opciones, y los `///` son los textos de la ayuda.
- Un campo sin atributo es un argumento **posicional** y obligatorio (`archivo`); `#[arg(long)]` lo convierte en una opción `--top`, y `default_value_t` le da un valor si falta.
- El tipo del campo decide la validación: `top` es `usize`, así que `tres` se rechaza antes de llegar a tu código, con un mensaje y el código de salida 2, el habitual de los errores de uso.
- `#[command(version)]` añade `--version` con la versión de `Cargo.toml`.

> 🔁 **Si vienes de TS o Python:** `cargo add` es `npm install` o `pip install` + anotarlo en `requirements.txt`, en un paso. `clap` con `derive` se parece a `argparse` o a `commander`, pero la definición es un tipo: `args.top` ya es un número y no puede faltar.

### Paso 8 — Las dependencias, a la vista y sin red

Una dependencia trae otras. Míralas:

```console
$ cargo tree
logstats v0.1.0 (/home/ana/rust/lab/logstats)
└── clap v4.6.10
    ├── clap_builder v4.6.10
    │   ├── anstream v1.0.1
    │   │   ├── anstyle v1.0.15
    │   │   ├── anstyle-parse v1.0.1
    │   │   │   └── utf8parse v0.2.2
    │   │   ├── anstyle-query v1.1.6
    │   │   ├── colorchoice v1.0.6
    │   │   ├── is_terminal_polyfill v1.70.2
    │   │   └── utf8parse v0.2.2
    │   ├── anstyle v1.0.15
    │   ├── clap_lex v1.1.2
    │   └── strsim v0.11.1
    └── clap_derive v4.6.9 (proc-macro)
        ├── heck v0.5.0
        ├── proc-macro2 v1.0.107
        │   └── unicode-ident v1.0.27
        ├── quote v1.0.47
        │   └── proc-macro2 v1.0.107 (*)
        └── syn v3.0.10
            ├── proc-macro2 v1.0.107 (*)
            ├── quote v1.0.47 (*)
            └── unicode-ident v1.0.27
```

Pediste una y llegaron 17. `Cargo.lock` apunta 21 (los «21 packages» de `cargo add`): las otras cuatro solo se usan en Windows y `cargo tree` muestra las de tu sistema. Sus versiones exactas están en `Cargo.lock`, que `cargo` creó solo: con él, cualquier otra persona que compile tu proyecto obtiene **las mismas**. En un programa (no en una biblioteca que publiques), `Cargo.lock` se guarda en git.

Ahora compila desde cero sin red:

```console
$ cargo clean -q
$ cargo build --offline
   Compiling proc-macro2 v1.0.107
   Compiling unicode-ident v1.0.27
   Compiling quote v1.0.47
   Compiling utf8parse v0.2.2
   Compiling anstyle-query v1.1.6
   Compiling colorchoice v1.0.6
   Compiling is_terminal_polyfill v1.70.2
   Compiling anstyle v1.0.15
   Compiling heck v0.5.0
   Compiling clap_lex v1.1.2
   Compiling strsim v0.11.1
   Compiling anstyle-parse v1.0.1
   Compiling anstream v1.0.1
   Compiling clap_builder v4.6.10
   Compiling syn v3.0.10
   Compiling clap_derive v4.6.9
   Compiling clap v4.6.10
   Compiling logstats v0.1.0 (/home/ana/rust/lab/logstats)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 2.43s
```

- `cargo` guarda una copia de cada *crate* que descarga en `~/.cargo/registry`. Mientras esté ahí, `--offline` compila sin tocar la red, y falla con un mensaje claro si algo falta, en lugar de quedarse esperando.
- Para preparar un equipo antes de quedarte sin red, `cargo fetch` descarga todo lo que pide `Cargo.lock` sin compilar. Y `cargo doc --open` genera la documentación de `clap` (y de las demás dependencias) en local, como la de la biblioteca estándar.
- `cargo vendor` va más allá: copia el código de todas las dependencias dentro del proyecto, para compilar en máquinas que nunca tendrán red.

> 🔁 **Si vienes de TS o Python:** `Cargo.lock` es el `package-lock.json` o el `uv.lock`, y `~/.cargo/registry` es la caché de npm o de pip. `cargo tree` es `npm ls --all` o `pipdeptree`.

## Verifica

```console
$ cd ../..
$ bash exercises/10-modulos/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Esta vez el *crate* de los retos tiene dos módulos, `formato` y `opciones`, y dos tipos de pruebas: los ejemplos de los `///` de `formato.rs` (*doc tests*) y el módulo `tests` de `opciones.rs`. Con `--no-fail-fast`, `cargo test` sigue con los *doc tests* aunque fallen las pruebas unitarias; sin él, se detiene en el primer grupo que falla.

```console
$ cp -r exercises/10-modulos/retos lab/retos-10
$ cd lab/retos-10
$ cargo test --no-fail-fast 2>&1 | grep -E '^test |test result'
test opciones::tests::reto4_con_top ... FAILED
test opciones::tests::reto4_errores ... FAILED
test opciones::tests::reto4_sin_top ... FAILED
test result: FAILED. 0 passed; 3 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test src/formato.rs - formato::porcentaje (line 5) ... FAILED
test src/formato.rs - formato::tabla (line 48) ... FAILED
test src/formato.rs - formato::humano (line 33) ... FAILED
test src/formato.rs - formato::miles (line 18) ... FAILED
test result: FAILED. 0 passed; 4 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

En `lab/retos-10/src/`:

1. ⭐ `formato::porcentaje`: `15.0 %`, con un decimal, y `0.0 %` si el total es cero.
2. ⭐⭐ `formato::miles`: `27832201` → `27,832,201`.
3. ⭐⭐ `formato::humano`: los bytes en B, KiB, MiB o GiB, con un decimal.
4. ⭐⭐ `opciones::Opciones::desde`: lee `ARCHIVO [--top N]` a mano, con los mismos errores que piden las pruebas. Así ves todo lo que `clap` hace por ti.
5. ⭐⭐⭐ `formato::tabla`: las filas del top, con los números alineados al ancho del más largo.

<details>
<summary>Pistas</summary>

- **1.** El `if` del `pct` del 09, dentro de un `format!`.
- **2.** Recorre las cifras de `n.to_string()` con `chars().enumerate()` y pon una coma delante de la cifra `i` cuando las que quedan (`len - i`) sean múltiplo de 3 (y no sea la primera).
- **3.** Si es menos de 1024, en bytes. Si no, divide entre `1024.0` mientras pase de 1024 y queden unidades; `{valor:.1}` da el decimal.
- **4.** `args.first()` y `args.get(i + 1)` dan un `Option`; `ok_or("…")?` lo convierte en `Err` (la función devuelve `Result<_, String>`, y `?` convierte el `&str` con `From`). Para encontrar `--top`, `position` (tabla del 08).
- **5.** El ancho es el `len()` del número más largo como texto: `map` y `max`. Para alinear con un ancho que está en una variable, `{n:>ancho$}` (busca «width» en la documentación de `std::fmt`). Un `Vec<String>` o un iterador de `String` se junta con `collect::<String>()`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/retos-10 lab/accesos.log
```

**Conserva `lab/logstats`**: el 11 parte de él. Si necesitas espacio, `cargo clean` dentro de él borra lo compilado.
