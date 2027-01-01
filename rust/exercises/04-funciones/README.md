# 04 · Funciones y control de flujo

> **Objetivo:** escribir funciones con parámetros y valor de retorno, entender por qué en Rust casi todo es una **expresión** (y qué cambia un `;`), decidir con `if` y `match`, y recorrer datos con `for`, `while` y `loop`, para clasificar y sumar las peticiones de un log.

**Tiempo:** 40 min · **Conceptos:** `fn`, parámetros con tipo, `->`, expresión frente a sentencia, `if` como expresión, `match` con rangos y `_`, exhaustividad, `for … in`, desestructurar en el `for`, `while`, `loop` con `break valor`, `format!`, alinear con `{:>12}`

En el 03 trabajaste con las piezas sueltas de una línea de log. Ahora las procesas: una función que clasifica un estado HTTP, otra que muestra bytes en un formato legible y un bucle que recorre varias peticiones, cuenta los errores y suma los bytes. Es el esqueleto del resumen que hace `logstats`.

## Antes de empezar

```console
$ bash exercises/04-funciones/check.sh --pre
```

## Pasos

### Paso 1 — Crea el proyecto

```console
$ cargo new lab/funciones
    Creating binary (application) `funciones` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ cd lab/funciones
```

Como en el 03, en cada paso **reemplazas** `src/main.rs` por el código que se muestra y ejecutas `cargo run`. Cada versión está en [`solution/`](solution/) como `pasoN.rs`.

### Paso 2 — Tu primera función

```rust
fn kib(bytes: u64) -> f64 {
    bytes as f64 / 1024.0
}

fn main() {
    println!("1536 bytes = {} KiB", kib(1536));
    println!("5120 bytes = {} KiB", kib(5120));
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.17s
     Running `target/debug/funciones`
1536 bytes = 1.5 KiB
5120 bytes = 5 KiB
```

```anatomia-codigo
fn kib(bytes: u64) -> f64 {
fn → declara una función. Puede ir antes o después de `main`: el orden en el archivo no importa
kib → su nombre, en `snake_case` como las variables
(bytes: u64) → cada parámetro lleva **siempre** su tipo; en las funciones Rust no lo deduce
-> f64 → el tipo de lo que devuelve. Si no hay flecha, la función no devuelve nada (en realidad devuelve `()`, la tupla vacía)
```

Fíjate en que el cuerpo no tiene `return`: **la última expresión de un bloque, sin `;`, es su valor**, y el valor del cuerpo es lo que devuelve la función. `return` existe, pero se usa para salir **antes** de llegar al final (lo viste en el reto 5 del 03).

> 🔁 **Si vienes de TS o Python:** es `function kib(bytes: number): number { return bytes / 1024; }` y `def kib(bytes: int) -> float: return bytes / 1024`. Tres diferencias: los tipos de los parámetros son obligatorios (en TS se pueden omitir y en Python solo son anotaciones que nadie comprueba al ejecutar), el compilador **sí** verifica el tipo de retorno, y no hace falta `return` al final.

### Paso 3 — Un `;` de más

Añade un `;` al final de la línea del cálculo:

```rust
fn kib(bytes: u64) -> f64 {
    bytes as f64 / 1024.0;
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
error[E0308]: mismatched types
 --> src/main.rs:1:23
  |
1 | fn kib(bytes: u64) -> f64 {
  |    ---                ^^^ expected `f64`, found `()`
  |    |
  |    implicitly returns `()` as its body has no tail or `return` expression
2 |     bytes as f64 / 1024.0;
  |                          - help: remove this semicolon to return this value

For more information about this error, try `rustc --explain E0308`.
error: could not compile `funciones` (bin "funciones") due to 1 previous error
```

El `;` convierte la expresión en una **sentencia**: calcula el valor y lo tira. El bloque se queda sin valor final, así que devuelve `()`, y la firma prometía un `f64`. El `help:` señala justo el carácter que sobra.

| | Qué es | Tiene valor | Ejemplos |
|---|---|---|---|
| **Expresión** | algo que produce un valor | sí | `1024.0`, `bytes / 2`, `kib(5)`, un bloque `{ … }`, `if`, `match` |
| **Sentencia** | una acción | no | `let x = 5;`, cualquier expresión seguida de `;` |

Quita el `;` antes de seguir.

### Paso 4 — `if` también devuelve un valor

```rust
fn es_error(estado: u16) -> bool {
    estado >= 400
}

fn main() {
    let estado = 404;
    let etiqueta = if es_error(estado) { "ERROR" } else { "ok" };
    println!("{estado}: {etiqueta}");
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.10s
     Running `target/debug/funciones`
404: ERROR
```

Como `if` es una expresión, su resultado se guarda directamente en una variable. Las dos ramas deben dar valores del **mismo tipo**, y la condición tiene que ser un `bool`: `if 1 { … }` no compila, porque Rust no tiene valores «verdaderos» ni «falsos» como `1`, `""` o `[]`.

Tampoco hizo falta escribir el tipo de `estado`: el compilador lo deduce (`u16`) porque lo pasas a `es_error`, que pide un `u16`.

> 🔁 **Si vienes de TS o Python:** es el operador ternario `es_error(e) ? "ERROR" : "ok"` y el `"ERROR" if es_error(e) else "ok"` de Python. En Rust no hace falta un operador aparte: el `if` normal ya sirve.

### Paso 5 — `match`: el `switch` que no olvida casos

Clasifica el estado por su centena:

```rust
fn clase(estado: u16) -> &'static str {
    match estado {
        100..=199 => "informativa",
        200..=299 => "éxito",
        300..=399 => "redirección",
        400..=499 => "error del cliente",
        500..=599 => "error del servidor",
    }
}

fn main() {
    println!("200 → {}", clase(200));
    println!("404 → {}", clase(404));
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
error[E0004]: non-exhaustive patterns: `0_u16..=99_u16` and `600_u16..=u16::MAX` not covered
 --> src/main.rs:2:11
  |
2 |     match estado {
  |           ^^^^^^ patterns `0_u16..=99_u16` and `600_u16..=u16::MAX` not covered
  |
  = note: the matched value is of type `u16`
help: ensure that all possible cases are being handled by adding a match arm with a wildcard pattern, a match arm with multiple or-patterns as shown, or multiple match arms
  |
7 ~         500..=599 => "error del servidor",
8 ~         0_u16..=99_u16 | 600_u16..=u16::MAX => todo!(),
  |

For more information about this error, try `rustc --explain E0004`.
error: could not compile `funciones` (bin "funciones") due to 1 previous error
```

`match` es **exhaustivo**: el compilador comprueba que cubres todos los valores posibles. Un `u16` va de 0 a 65 535, y nadie dijo qué hacer con 42 o con 999. El error dice exactamente qué rangos faltan.

```anatomia-codigo
200..=299 => "éxito",
200..=299 → un patrón: el rango de 200 a 299, **incluido** el 299 (`..=`)
=> → separa el patrón de lo que se devuelve si coincide
"éxito" → el valor de este brazo; todos los brazos deben dar el mismo tipo
, → separa los brazos; en el último es opcional
```

El tipo de retorno `&'static str` significa «un texto que vive durante todo el programa», como los literales entre comillas. El `&` y el `'static` se explican en el 05; por ahora basta con saber que una función que devuelve un literal fijo lleva ese tipo.

### Paso 6 — El brazo `_`

Añade un brazo final que recoja todo lo demás, y prueba con un estado que no existe:

```rust
fn clase(estado: u16) -> &'static str {
    match estado {
        100..=199 => "informativa",
        200..=299 => "éxito",
        300..=399 => "redirección",
        400..=499 => "error del cliente",
        500..=599 => "error del servidor",
        _ => "desconocida",
    }
}

fn main() {
    println!("200 → {}", clase(200));
    println!("404 → {}", clase(404));
    println!("999 → {}", clase(999));
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.10s
     Running `target/debug/funciones`
200 → éxito
404 → error del cliente
999 → desconocida
```

`_` coincide con cualquier valor. Los brazos se prueban **en orden** y gana el primero que coincide, así que `_` va al final. Un `match` también acepta valores sueltos (`404 =>`), varios a la vez (`301 | 302 =>`) y textos (`"GET" =>`).

> 🔁 **Si vienes de TS o Python:** se parece al `switch` de TS, pero sin `break` (nunca «cae» al siguiente caso) y sin `default` opcional: si falta un caso, no compila. Python 3.10 tiene `match`/`case`, que tampoco avisa si se te olvida uno. En el 06 verás para qué sirve de verdad esa exhaustividad: con tus propios tipos.

### Paso 7 — `for`: recorrer las peticiones

Un log son muchas peticiones. Recorre unas cuantas, cada una como una tupla `(estado, bytes)`:

```rust
fn es_error(estado: u16) -> bool {
    estado >= 400
}

fn main() {
    let peticiones: [(u16, u64); 5] = [(200, 5120), (301, 128), (200, 2048), (404, 512), (500, 0)];
    let mut total = 0;
    let mut errores = 0;
    for (estado, bytes) in peticiones {
        total += bytes;
        if es_error(estado) {
            errores += 1;
        }
    }
    println!("peticiones: {}", peticiones.len());
    println!("bytes:      {total}");
    println!("errores:    {errores}");
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.10s
     Running `target/debug/funciones`
peticiones: 5
bytes:      7808
errores:    2
```

```anatomia-codigo
for (estado, bytes) in peticiones {
for → repite el bloque una vez por cada elemento
(estado, bytes) → un patrón: desestructura cada tupla en dos variables, como el `let (a, b) =` del 03
in peticiones → lo que se recorre: un array, un rango (`0..10`) o, más adelante, un `Vec` o un iterador
```

`if` sin `else` sirve como sentencia normal. Los acumuladores llevan `mut` porque cambian en cada vuelta.

> 🔁 **Si vienes de TS o Python:** es el `for (const [estado, bytes] of peticiones)` de TS y el `for estado, bytes in peticiones:` de Python. Para contar se usa un rango: `for i in 0..5` es `range(5)`, y `for i in 1..=5` incluye el 5. No existe el `for (let i = 0; i < n; i++)` de C y TS.

### Paso 8 — `while` y `format!`: bytes legibles

`7808` bytes se leen mal. Divide entre 1024 mientras el número sea grande y quede una unidad mayor:

```rust
fn legible(bytes: u64) -> String {
    let unidades = ["B", "KiB", "MiB", "GiB"];
    let mut valor = bytes as f64;
    let mut i = 0;
    while valor >= 1024.0 && i < unidades.len() - 1 {
        valor /= 1024.0;
        i += 1;
    }
    format!("{valor:.1} {}", unidades[i])
}

fn main() {
    for bytes in [512, 5120, 3_500_000, 95_000_000_000] {
        println!("{bytes:>12} → {}", legible(bytes));
    }
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.13s
     Running `target/debug/funciones`
         512 → 512.0 B
        5120 → 5.0 KiB
     3500000 → 3.3 MiB
 95000000000 → 88.5 GiB
```

- `while condición { … }` repite mientras la condición sea `true`. `&&` es el «y» lógico (en Python, `and`).
- `format!` funciona igual que `println!`, pero en lugar de imprimir **devuelve** un `String`. Por eso es la última expresión de la función, sin `;`.
- `{bytes:>12}` alinea a la derecha en 12 columnas; `{:<20}`, a la izquierda. Es la misma mini-sintaxis que el `f"{n:>8}"` de Python, que usa `logstats.py` para alinear su top de rutas.
- La condición `i < unidades.len() - 1` evita salirse del array: con un número gigantesco se queda en `GiB` en lugar de provocar un pánico.

### Paso 9 — `loop` y `break` con valor

`loop` repite **para siempre**, hasta que un `break` lo detiene. Y como casi todo en Rust, puede devolver un valor: el que lleve el `break`. Busca la posición del primer error:

```rust
fn es_error(estado: u16) -> bool {
    estado >= 400
}

fn main() {
    let estados: [u16; 5] = [200, 301, 200, 404, 500];
    let mut i = 0;
    let primero = loop {
        if i == estados.len() {
            break None;
        }
        if es_error(estados[i]) {
            break Some(i);
        }
        i += 1;
    };
    println!("primer error: {primero:?}");
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.13s
     Running `target/debug/funciones`
primer error: Some(3)
```

El resultado es un `Option`, como el `get()` del 03: `Some(3)` si hay un error (en la posición 3) y `None` si no hay ninguno. La primera comprobación evita leer fuera del array.

| Bucle | Cuándo |
|---|---|
| `for x in …` | recorrer algo: es el más común y el más seguro (no hay índices que se salgan) |
| `while cond` | repetir mientras se cumpla una condición |
| `loop` | repetir hasta un `break`, sobre todo si el `break` debe devolver un valor (reintentos, búsquedas) |

> 💡 En el 08 verás que esta búsqueda cabe en una línea: `estados.iter().position(|&e| es_error(e))`. Antes conviene saber escribirla a mano.

> 🔁 **Si vienes de TS o Python:** `loop` es `while (true)` y `while True:`, pero ninguno de los dos puede devolver un valor con `break`. Python tiene el `for … else`, que se usa poco; en Rust no hace falta.

### Paso 10 — Junta todo

Las tres funciones y el bucle, en un resumen como el de `logstats`:

```rust
fn es_error(estado: u16) -> bool {
    estado >= 400
}

fn clase(estado: u16) -> &'static str {
    match estado {
        100..=199 => "informativa",
        200..=299 => "éxito",
        300..=399 => "redirección",
        400..=499 => "error del cliente",
        500..=599 => "error del servidor",
        _ => "desconocida",
    }
}

fn legible(bytes: u64) -> String {
    let unidades = ["B", "KiB", "MiB", "GiB"];
    let mut valor = bytes as f64;
    let mut i = 0;
    while valor >= 1024.0 && i < unidades.len() - 1 {
        valor /= 1024.0;
        i += 1;
    }
    format!("{valor:.1} {}", unidades[i])
}

fn main() {
    let peticiones: [(u16, u64); 5] = [(200, 5120), (301, 128), (200, 2048), (404, 512), (500, 0)];
    let mut total = 0;
    let mut errores = 0;
    for (estado, bytes) in peticiones {
        total += bytes;
        if es_error(estado) {
            errores += 1;
        }
        println!("{estado}  {:<20} {:>9}", clase(estado), legible(bytes));
    }
    println!("peticiones: {}", peticiones.len());
    println!("bytes:      {}", legible(total));
    println!("errores:    {errores}");
}
```

```console
$ cargo run
   Compiling funciones v0.1.0 (/home/ana/rust/lab/funciones)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.11s
     Running `target/debug/funciones`
200  éxito                  5.0 KiB
301  redirección            128.0 B
200  éxito                  2.0 KiB
404  error del cliente      512.0 B
500  error del servidor       0.0 B
peticiones: 5
bytes:      7.6 KiB
errores:    2
```

Las columnas quedan alineadas aunque `éxito` y `redirección` lleven acentos: el relleno de `{:<20}` cuenta **caracteres**, no bytes.

## Verifica

```console
$ cd ../..
$ bash exercises/04-funciones/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Como en el 03, los retos son funciones con tests: cambia cada `todo!()` por tu código hasta que `cargo test` pase.

```console
$ cp -r exercises/04-funciones/retos lab/retos-04
$ cd lab/retos-04
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto4_digitos ... FAILED
test tests::reto2_es_lectura ... FAILED
test tests::reto3_contar_errores ... FAILED
test tests::reto1_etiqueta ... FAILED
test tests::reto5_por_clase ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

Abre `lab/retos-04/src/lib.rs`:

1. ⭐ `etiqueta`: `"ERROR"` si el estado es 400 o más; si no, `"ok"`.
2. ⭐ `es_lectura`: ¿el método solo lee? `GET` y `HEAD`, sí; cualquier otro, no.
3. ⭐⭐ `contar_errores`: cuántos estados de error hay en una lista.
4. ⭐⭐ `digitos`: cuántas cifras tiene un número (0 → 1, 5120 → 4), para alinear columnas.
5. ⭐⭐⭐ `por_clase`: cuántos éxitos (2xx), errores del cliente (4xx) y del servidor (5xx) hay, en una tupla.

<details>
<summary>Pistas</summary>

- **1.** Paso 4: un `if` que devuelve valor, sin `return`.
- **2.** Un `match` sobre el texto, con `"GET" | "HEAD"` en un brazo y `_` en otro.
- **3.** Un contador `mut`, un `for &estado in estados` y un `if`. La función devuelve el contador, sin `;`.
- **4.** Divide entre 10 con un `while` hasta que el número tenga una sola cifra. Los parámetros son inmutables: haz una copia con `let mut n = n;` (*shadowing*, 03).
- **5.** Tres contadores (`let (mut a, mut b, mut c) = (0, 0, 0);`), un `for` y un `match` con rangos. Los brazos pueden ser sentencias: `200..=299 => a += 1,`. El brazo que no hace nada es `_ => {}`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/funciones lab/retos-04
```

O consérvalos y borra solo lo compilado con `cargo clean` dentro de cada uno.
