# 03 · Variables y tipos

> **Objetivo:** declarar variables inmutables y mutables, elegir el tipo numérico correcto, convertir entre tipos de forma explícita y distinguir `String`, `&str` y `char`, con los datos de una línea de log de un servidor web.

**Tiempo:** 40 min · **Conceptos:** `let`, `mut`, *shadowing*, `u8`…`u64`, `i32`, `usize`, `f64`, desbordamiento (`checked_`, `saturating_`, `wrapping_`), `as` y `From`, `&str`, `String`, `char`, UTF-8, tuplas, arrays, pánico, `get()`

Durante el taller vas a reescribir en Rust un script de Python que resume un log de accesos, con líneas como esta:

```text
10.0.0.7 - - [15/Dec/2026:10:00:01 +0000] "GET /index.html HTTP/1.1" 200 5120 "-" "curl/8.20"
```

En este ejercicio trabajas con sus piezas sueltas: el método (`GET`), la ruta, el estado (`200`) y los bytes enviados (`5120`). ¿Qué tipo le corresponde a cada una?

## Antes de empezar

```console
$ bash exercises/03-variables-tipos/check.sh --pre
```

## Pasos

### Paso 1 — Crea el proyecto

```console
$ cargo new lab/tipos
    Creating binary (application) `tipos` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ cd lab/tipos
```

En cada paso vas a **reemplazar** `src/main.rs` por el código que se muestra y ejecutar `cargo run`. Si te pierdes, cada versión está en [`solution/`](solution/) como `pasoN.rs`.

### Paso 2 — Inmutable por defecto

```rust
fn main() {
    let peticiones = 0;
    peticiones = peticiones + 1;
    println!("Peticiones: {peticiones}");
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
error[E0384]: cannot assign twice to immutable variable `peticiones`
 --> src/main.rs:3:5
  |
2 |     let peticiones = 0;
  |         ---------- first assignment to `peticiones`
3 |     peticiones = peticiones + 1;
  |     ^^^^^^^^^^^^^^^^^^^^^^^^^^^ cannot assign twice to immutable variable
  |
help: consider making this binding mutable
  |
2 |     let mut peticiones = 0;
  |         +++

For more information about this error, try `rustc --explain E0384`.
error: could not compile `tipos` (bin "tipos") due to 1 previous error
```

En Rust, `let` crea una variable **inmutable**. Para cambiarla hay que pedirlo con `mut`. Así, quien lee el código sabe de un vistazo qué puede cambiar y qué no.

> 🔁 **Si vienes de TS o Python:** `let x` de Rust es el `const x` de TS, y `let mut x` es el `let x` de TS. En Python todo es reasignable. Ojo: el `const` de TS solo impide reasignar, pero puedes cambiar el contenido del objeto (`obj.campo = 1`). En Rust, sin `mut` no puedes cambiar **nada** del valor.

### Paso 3 — `mut`

Haz caso al `help:`:

```rust
fn main() {
    let mut peticiones = 0;
    peticiones += 1;
    println!("Peticiones: {peticiones}");
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.05s
     Running `target/debug/tipos`
Peticiones: 1
```

> 💡 No existe `++`: se escribe `+= 1`.

### Paso 4 — *Shadowing*: el mismo nombre, otro valor

Del log, los bytes llegan como **texto**. Para operar con ellos hay que convertirlos en número:

```rust
fn main() {
    let bytes = "5120"; // texto, como llega en una línea del log
    let bytes: u64 = bytes.parse().unwrap(); // mismo nombre, otro tipo
    let kib = bytes / 1024;
    println!("{bytes} bytes = {kib} KiB");
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.05s
     Running `target/debug/tipos`
5120 bytes = 5 KiB
```

El segundo `let bytes` no cambia la primera variable: declara **otra** con el mismo nombre, que «tapa» (*shadows*) a la anterior. Es la forma idiomática de transformar un valor sin inventar nombres como `bytes_str` y `bytes_num`, y el resultado sigue siendo inmutable.

```anatomia-codigo
let bytes: u64 = bytes.parse().unwrap();
let bytes → una variable nueva que tapa a la anterior
: u64 → su tipo: entero sin signo de 64 bits. Aquí es obligatorio, porque `parse` sabe convertir a muchos tipos y necesita saber cuál quieres
bytes.parse() → intenta convertir el texto; puede fallar (`"abc"` no es un número), así que no devuelve un número sino un `Result`
.unwrap() → «dame el número, y si falló, detén el programa». Vale para aprender; en el 07 verás cómo manejar el error de verdad
```

Fíjate también en `bytes / 1024`: dividir dos enteros da un **entero** (5, no 5,0). En Python sería `bytes // 1024`.

### Paso 5 — Los enteros tienen tamaño… y se desbordan

```rust
fn main() {
    let estado: u16 = 404;
    println!("estado = {estado}; un u8 va de {} a {}", u8::MIN, u8::MAX);

    let intentos: u8 = "255".parse().unwrap();
    println!("checked:    {:?}", intentos.checked_add(1));
    println!("saturating: {}", intentos.saturating_add(1));
    println!("wrapping:   {}", intentos.wrapping_add(1));
    println!("con +:      {}", intentos + 1);
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.06s
     Running `target/debug/tipos`
estado = 404; un u8 va de 0 a 255
checked:    None
saturating: 255
wrapping:   0

thread 'main' (69121) panicked at src/main.rs:9:32:
attempt to add with overflow
note: run with `RUST_BACKTRACE=1` environment variable to display a backtrace
```

| Tipo | Rango | Para qué en un log |
|---|---|---|
| `u8` | 0 a 255 | un octeto de una IP |
| `u16` | 0 a 65 535 | un estado HTTP, un puerto |
| `u32` | 0 a ~4 300 millones | un contador de peticiones |
| `u64` | 0 a ~1,8 × 10¹⁹ | bytes acumulados |
| `i32`, `i64` | con signo (negativos) | diferencias, desplazamientos |
| `usize` | el tamaño de un puntero (64 bits aquí) | índices y longitudes: lo que devuelve `.len()` |

Un `u8` con 255 no tiene sitio para 256. Rust te obliga a decidir qué hacer:

- `checked_add` devuelve `None` si no cabe (un `Option`: lo verás en el 07);
- `saturating_add` se queda en el máximo;
- `wrapping_add` da la vuelta a 0, a propósito;
- y `+` a secas, en el perfil `dev`, **detiene el programa** con un *pánico*: es un error de lógica y Rust no deja que pase en silencio.

Ahora en *release*:

```console
$ cargo run --release
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `release` profile [optimized] target(s) in 0.07s
     Running `target/release/tipos`
estado = 404; un u8 va de 0 a 255
checked:    None
saturating: 255
wrapping:   0
con +:      0
```

En *release* esa comprobación se quita por velocidad y `+` da la vuelta. Por eso, cuando un desbordamiento es posible (datos que vienen de fuera, como un log), usa `checked_` o `saturating_` explícitamente.

> 🔁 **Si vienes de TS o Python:** en JavaScript todos los números son `float64`: por encima de 2⁵³ pierden precisión **en silencio** (`Number.MAX_SAFE_INTEGER + 2` da `9007199254740992`). Python usa enteros de tamaño ilimitado: nunca se desbordan, a cambio de ser más lentos y ocupar más memoria. Rust usa enteros de tamaño fijo, como el procesador, y te avisa.

> 💡 El pánico dice dónde: `src/main.rs:9:32`. Con `RUST_BACKTRACE=1 cargo run` ves además la cadena de llamadas, como el *traceback* de Python.

### Paso 6 — No hay conversiones implícitas

Calcula el promedio de bytes por petición, con un contador `u32`:

```rust
fn main() {
    let total_bytes: u64 = 15_361;
    let peticiones: u32 = 4;
    let promedio = total_bytes / peticiones;
    println!("Promedio: {promedio} bytes");
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
error[E0308]: mismatched types
 --> src/main.rs:4:34
  |
4 |     let promedio = total_bytes / peticiones;
  |                                  ^^^^^^^^^^ expected `u64`, found `u32`

error[E0277]: cannot divide `u64` by `u32`
 --> src/main.rs:4:32
  |
4 |     let promedio = total_bytes / peticiones;
  |                                ^ no implementation for `u64 / u32`
  |
  = help: the trait `Div<u32>` is not implemented for `u64`
  = help: the following other types implement trait `Div<Rhs>`:
            `&u64` implements `Div<u64>`
            `&u64` implements `Div`
            `u64` implements `Div<&u64>`
            `u64` implements `Div<NonZero<u64>>`
            `u64` implements `Div`

Some errors have detailed explanations: E0277, E0308.
For more information about an error, try `rustc --explain E0277`.
error: could not compile `tipos` (bin "tipos") due to 2 previous errors
```

Ni siquiera entre dos enteros sin signo: Rust nunca convierte tipos por su cuenta. El segundo error menciona un *trait* (`Div`): la división es una operación que cada tipo implementa, y `u64` solo sabe dividirse entre `u64`. Los traits llegan en el 09; por ahora basta con leer «no se puede dividir `u64` entre `u32`».

> 💡 `15_361` es `15361`: los `_` en los números son solo para leerlos mejor, como en Python (`15_361`) y en TS.

### Paso 7 — Conversión explícita: `From` y `as`

```rust
fn main() {
    let total_bytes: u64 = 15_361;
    let peticiones: u32 = 4;
    let entero = total_bytes / u64::from(peticiones);
    let promedio = total_bytes as f64 / peticiones as f64;
    println!("Promedio: {entero} bytes (entero), {promedio:.2} (f64)");
    println!("7 / 2 = {}, 7.0 / 2.0 = {}", 7 / 2, 7.0 / 2.0);
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.05s
     Running `target/debug/tipos`
Promedio: 3840 bytes (entero), 3840.25 (f64)
7 / 2 = 3, 7.0 / 2.0 = 3.5
```

Dos formas de convertir, con una diferencia importante:

- `u64::from(x)` solo existe cuando la conversión **nunca pierde** información (de `u32` a `u64` siempre cabe). Si no compila, es que podrías perder datos.
- `x as f64` convierte **siempre**, aunque pierda: `300 as u8` da 44, y `3.9 as u32` da 3. Úsalo cuando sepas lo que haces, como aquí, para pasar a decimales.

`f64` es el número con decimales de 64 bits, el mismo `number` de JavaScript y el `float` de Python. `{promedio:.2}` lo imprime con dos decimales.

### Paso 8 — Texto: `&str`, `String` y `char`

```rust
fn main() {
    let ruta: &str = "/año/señal";
    let mut linea = String::from("GET ");
    linea.push_str(ruta);
    println!("{linea}");
    println!("bytes: {}, caracteres: {}", ruta.len(), ruta.chars().count());

    let letra: char = 'ñ';
    println!("'{letra}' ocupa {} bytes en UTF-8", letra.len_utf8());
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.06s
     Running `target/debug/tipos`
GET /año/señal
bytes: 12, caracteres: 10
'ñ' ocupa 2 bytes en UTF-8
```

Rust tiene **dos** tipos de texto, y este es el primer gran cambio para quien viene de TS o Python:

| Tipo | Qué es | Puede crecer | Ejemplo |
|---|---|---|---|
| `&str` | una **vista** de solo lectura a un texto que vive en otro sitio (*string slice*) | no | `"GET"`: los literales son `&str` |
| `String` | un texto **propio**, en el *heap*, que puedes modificar | sí | `String::from("GET ")`, y `push_str` para añadir |
| `char` | **un** carácter Unicode (4 bytes en memoria) | — | `'ñ'`, con comillas simples |

Por qué existen dos, y qué significa el `&`, es el tema del 05 (*ownership*). Por ahora: los parámetros de una función suelen ser `&str` y lo que construyes o guardas es `String`.

El texto de Rust es **siempre UTF-8 válido**. `len()` cuenta **bytes**, no caracteres: `ñ` ocupa 2, así que `/año/señal` son 10 caracteres y 12 bytes.

> 🔁 **Si vienes de TS o Python:** `"/año/señal".length` en JavaScript da 10, pero porque cuenta unidades UTF-16 (un emoji cuenta 2). `len()` de Python da 10 porque cuenta caracteres. Rust no adivina: `len()` son bytes y `chars().count()`, caracteres.

### Paso 9 — Tuplas y arrays

```rust
fn main() {
    let peticion: (&str, &str, u16, u64) = ("GET", "/index.html", 200, 5120);
    let (metodo, ruta, estado, bytes) = peticion;
    println!("{metodo} {ruta} → {estado} ({bytes} bytes)");
    println!("el estado también es peticion.2 = {}", peticion.2);

    let estados: [u16; 4] = [200, 404, 200, 500];
    println!("primero: {}, hay {}", estados[0], estados.len());

    let i: usize = "4".parse().unwrap();
    println!("estados[{i}] = {}", estados[i]);
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.05s
     Running `target/debug/tipos`
GET /index.html → 200 (5120 bytes)
el estado también es peticion.2 = 200
primero: 200, hay 4

thread 'main' (69289) panicked at src/main.rs:11:35:
index out of bounds: the len is 4 but the index is 4
note: run with `RUST_BACKTRACE=1` environment variable to display a backtrace
```

- Una **tupla** agrupa valores de tipos distintos, en orden fijo. Se desestructura con `let (a, b, …) =`, como en TS (`const [a, b] = …`) y Python (`a, b = …`), o se lee por posición: `.0`, `.1`, `.2`.
- Un **array** `[u16; 4]` tiene **tamaño fijo**, que forma parte del tipo. La lista que crece es `Vec` (la viste en el 02, y vuelve en el 08).
- Leer fuera del array **detiene el programa**, también en *release*. Nunca lee memoria ajena: esa comprobación es la que evita toda una familia de fallos de seguridad (los *buffer overflows*).

> 🔁 **Si vienes de TS o Python:** `[1, 2][5]` en JavaScript da `undefined` y el programa sigue, con un valor que no esperabas. Python lanza `IndexError`. Rust se parece a Python, con una diferencia: el pánico no es una excepción que se captura, es «hay un error en el programa». Para lo que **puede** faltar, hay otra herramienta, en el paso siguiente.

### Paso 10 — `get()`: cuando el índice puede no existir

Cambia la última línea por estas dos:

```rust
fn main() {
    let peticion: (&str, &str, u16, u64) = ("GET", "/index.html", 200, 5120);
    let (metodo, ruta, estado, bytes) = peticion;
    println!("{metodo} {ruta} → {estado} ({bytes} bytes)");
    println!("el estado también es peticion.2 = {}", peticion.2);

    let estados: [u16; 4] = [200, 404, 200, 500];
    println!("primero: {}, hay {}", estados[0], estados.len());

    let i: usize = "4".parse().unwrap();
    println!("estados.get({i}) = {:?}", estados.get(i));
    println!("estados.get(1) = {:?}", estados.get(1));
}
```

```console
$ cargo run
   Compiling tipos v0.1.0 (/home/ana/rust/lab/tipos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.05s
     Running `target/debug/tipos`
GET /index.html → 200 (5120 bytes)
el estado también es peticion.2 = 200
primero: 200, hay 4
estados.get(4) = None
estados.get(1) = Some(404)
```

`get()` no se detiene: devuelve `Some(valor)` si el índice existe y `None` si no. Es un `Option`, el reemplazo de Rust para `null`, `undefined` y `None`. La diferencia es que el compilador **no te deja** usar el valor sin antes mirar si es `Some` o `None`. Lo verás a fondo en el 07; ya has visto tres funciones que lo devuelven (`checked_add`, `parse` envuelto en `Result`, y `get`).

## Verifica

```console
$ cd ../..
$ bash exercises/03-variables-tipos/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Los retos de este ejercicio son **funciones con tests**: copias un proyecto con los tests ya escritos y cambias cada `todo!()` por tu código hasta que `cargo test` pase. Los tests son la especificación.

```console
$ cp -r exercises/03-variables-tipos/retos lab/retos-03
$ cd lab/retos-03
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto3_suma_segura ... FAILED
test tests::reto4_caracteres ... FAILED
test tests::reto1_kib ... FAILED
test tests::reto5_porcentaje ... FAILED
test tests::reto2_es_error ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

Abre `lab/retos-03/src/lib.rs`:

1. ⭐ `kib`: convierte bytes a KiB con decimales (1536 → 1.5).
2. ⭐ `es_error`: ¿un estado HTTP es de error (400 o más)?
3. ⭐⭐ `suma_segura`: suma dos `u32` sin desbordar; si no cabe, `None`.
4. ⭐⭐ `caracteres`: cuántos caracteres (no bytes) tiene una ruta.
5. ⭐⭐⭐ `porcentaje`: porcentaje de errores redondeado a un decimal (1 de 3 → 33.3), y 0.0 si no hay peticiones.

`cargo test reto1` ejecuta solo los tests cuyo nombre contiene `reto1`.

<details>
<summary>Pistas</summary>

- **1.** Convierte a `f64` antes de dividir.
- **2.** Una comparación ya es un `bool`.
- **3.** Uno de los tres métodos del paso 5 devuelve justo un `Option`.
- **4.** Paso 8.
- **5.** Comprueba primero `total == 0` (`return 0.0;`). Para redondear a un decimal: multiplica por 10, `.round()`, divide entre 10.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/tipos lab/retos-03
```

O consérvalos y borra solo lo compilado con `cargo clean` dentro de cada uno.
