# 07 · Errores: `Option` y `Result`

> **Objetivo:** tratar los errores como valores: leer un `Result`, saber cuándo un `unwrap` es aceptable y cuándo detiene el programa, propagar errores con `?` y crear un error propio para las líneas del log. Al final, el programa lee un archivo de log de verdad, dice qué falla en cada línea inválida y sigue con las demás.

**Tiempo:** 45 min · **Conceptos:** `Result<T, E>`, `Ok` y `Err`, `match` sobre un `Result`, `unwrap` y `expect`, pánico contra error, el operador `?`, `main` que devuelve `Result`, `Box<dyn Error>`, `ok_or`, *turbofish* (`parse::<u16>()`), errores propios con un `enum`, `map_err`, `stdout` y `stderr` (`eprintln!`)

En el 06, `desde_linea` convertía el estado con `.parse().unwrap_or(0)`: si el estado no era un número, la petición quedaba con estado 0 y nadie se enteraba. Era un atajo. Aquí lo haces bien: una línea inválida da un **error que dice qué falló**, y quien llama a la función decide qué hacer con él.

## Antes de empezar

```console
$ bash exercises/07-errores/check.sh --pre
```

## Pasos

### Paso 1 — El proyecto y un log con errores

Crea el proyecto y un log pequeño: cinco líneas buenas del generador del taller y dos malas que añades tú, una con el estado mal escrito (`2OO`, con letras O) y otra que no es una línea de log.

```console
$ cargo new lab/lector
    Creating binary (application) `lector` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ python3 referencia/genera-log.py 5 > lab/accesos.log
$ echo '10.0.0.9 - - [15/Dec/2026:10:00:09 +0000] "GET / HTTP/1.1" 2OO 512 "-" "curl/8.20"' >> lab/accesos.log
$ echo 'esto no es una línea de log' >> lab/accesos.log
$ tail -n 3 lab/accesos.log
10.0.3.171 - - [15/Dec/2026:10:00:04 +0000] "GET /static/style.css HTTP/1.1" 200 36954 "-" "Mozilla/5.0"
10.0.0.9 - - [15/Dec/2026:10:00:09 +0000] "GET / HTTP/1.1" 2OO 512 "-" "curl/8.20"
esto no es una línea de log
$ cd lab/lector
```

`>` crea el archivo (o lo vacía) y `>>` añade al final. Las comillas simples dejan pasar las dobles tal cual.

En cada paso **reemplazas** `src/main.rs` (o la parte que se indica). Cada versión completa está en [`solution/`](solution/) como `pasoN.rs`.

### Paso 2 — `Result` es otro `enum`

En el 03 viste que `parse()` «puede fallar» y por eso no devuelve un número. Lo que devuelve es un `Result`:

```rust
fn main() {
    let textos = ["404", "2OO", "70000"];
    for texto in textos {
        let estado: Result<u16, _> = texto.parse();
        println!("{texto:>5} → {estado:?}");
        match estado {
            Ok(n) => println!("      es un estado: {n}"),
            Err(e) => println!("      no es un estado: {e}"),
        }
    }
}
```

```console
$ cargo run
   Compiling lector v0.1.0 (/home/ana/rust/lab/lector)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.15s
     Running `target/debug/lector`
  404 → Ok(404)
      es un estado: 404
  2OO → Err(ParseIntError { kind: InvalidDigit })
      no es un estado: invalid digit found in string
70000 → Err(ParseIntError { kind: PosOverflow })
      no es un estado: number too large to fit in target type
```

`Result` está definido en la biblioteca estándar como el `Option` del 06, pero con **dos** genéricos:

```rust
enum Result<T, E> {
    Ok(T),
    Err(E),
}
```

- `Ok(valor)` cuando salió bien y `Err(error)` cuando no. El error es un valor más, con su tipo: aquí un `ParseIntError`, que dice **por qué** falló (un dígito inválido; un número que no cabe en un `u16`, cuyo máximo es 65535).
- En `Result<u16, _>`, el `_` le pide al compilador que deduzca el tipo del error: tú solo dices que quieres un `u16`.
- `{estado:?}` muestra el `enum` entero; `{e}` muestra el mensaje del error, pensado para personas.
- Con `match` tratas los dos casos, y si olvidas uno no compila: lo mismo que con `Option` y con tu `Clase`.

> 🔁 **Si vienes de TS o Python:** en TS, `Number("2OO")` da `NaN` sin avisar, y `JSON.parse` lanza una excepción que nada te obliga a capturar. En Python, `int("2OO")` lanza `ValueError`. En los dos, la firma de la función no dice que puede fallar. En Rust, sí: el tipo de retorno es `Result`, y no puedes usar el número sin decidir antes qué pasa si no lo hay.

### Paso 3 — `unwrap` y `expect`: el pánico

Hay una forma rápida de sacar el valor: `unwrap()`, que ya usaste en el 03. `expect` es lo mismo, pero con un mensaje tuyo:

```rust
fn main() {
    let estado: u16 = "404".parse().unwrap();
    println!("estado {estado}");
    let estado: u16 = "2OO".parse().expect("el estado debe ser un número");
    println!("estado {estado}");
}
```

```console
$ cargo run
   Compiling lector v0.1.0 (/home/ana/rust/lab/lector)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.12s
     Running `target/debug/lector`
estado 404

thread 'main' (345208) panicked at src/main.rs:4:37:
el estado debe ser un número: ParseIntError { kind: InvalidDigit }
note: run with `RUST_BACKTRACE=1` environment variable to display a backtrace
```

Con `Ok`, `unwrap` y `expect` devuelven el valor. Con `Err`, el programa entra en **pánico**: se detiene en ese punto, dice dónde (`src/main.rs:4:37`) y sale con el código 101. El segundo `println!` no llega a ejecutarse.

Un pánico **no** es una excepción: no se captura más arriba para seguir como si nada. Significa «esto no debería pasar nunca; si pasa, el programa tiene un fallo». Por eso:

| Usa `unwrap` o `expect`… | Devuelve un `Result`… |
|---|---|
| en pruebas, ejemplos y prototipos | cuando el fallo depende de algo de fuera: un archivo, la red, lo que escribe el usuario, una línea del log |
| cuando **sabes** que no puede fallar: `"404".parse::<u16>()` sobre un literal | cuando quien llama puede hacer algo útil con el error (saltar la línea, reintentar, avisar) |

Entre los dos, prefiere `expect` y escribe en el mensaje **lo que esperabas** («el estado debe ser un número»), no lo que pasó: eso ya lo dice el error.

> 🔁 **Si vienes de TS o Python:** `unwrap` es el `!` de TS (`valor!`, «confía en mí, no es `null`»), pero comprobado: si te equivocas, Rust se detiene en el sitio exacto en lugar de seguir con un `undefined`. El pánico se parece a un `assert` de Python que falla.

### Paso 4 — El operador `?`: leer el archivo

Ahora, el archivo del paso 1. Leerlo puede fallar (que no exista, que no tengas permiso), así que `fs::read_to_string` devuelve un `Result`. En lugar de un `match` en cada paso, usa `?`:

```rust
use std::env;
use std::error::Error;
use std::fs;

fn main() -> Result<(), Box<dyn Error>> {
    let ruta = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&ruta)?;
    let lineas = texto.lines().count();
    println!("{ruta}: {lineas} líneas");
    Ok(())
}
```

Pruébalo de tres formas: sin archivo, con uno que no existe y con el log:

```console
$ cargo run
   Compiling lector v0.1.0 (/home/ana/rust/lab/lector)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.10s
     Running `target/debug/lector`
Error: "falta el archivo del log"
$ cargo run -q -- ../no-existe.log
Error: Os { code: 2, kind: NotFound, message: "No such file or directory" }
$ cargo run -q -- ../accesos.log
../accesos.log: 7 líneas
```

`?` detrás de un `Result` significa: «si es `Ok`, dame el valor y sigue; si es `Err`, **sal de la función** devolviendo ese error». Es un `match` con un `return` dentro, en un solo carácter. Solo se puede usar en una función que devuelva `Result` (u `Option`), por eso `main` ahora devuelve uno.

```anatomia-codigo
let ruta = env::args().nth(1).ok_or("falta el archivo del log")?;
env::args() → los argumentos del programa, como en el 02
.nth(1) → el segundo (el primero es el nombre del programa); devuelve un `Option`, porque puede no haberlo
.ok_or("falta el archivo del log") → convierte el `Option` en `Result`: `Some(x)` pasa a `Ok(x)` y `None`, a `Err` con este mensaje
? → si es `Err`, `main` termina aquí y devuelve el error; si es `Ok`, `ruta` es el `String`
```

- `Result<(), Box<dyn Error>>`: si todo va bien, `main` devuelve `Ok(())`, el «nada» de Rust (la tupla vacía, `()`). `Box<dyn Error>` es una caja donde cabe **cualquier** error: el `&str` de `ok_or` y el `io::Error` de `read_to_string`, que son tipos distintos. `?` mete cada uno en la caja solo. Cómo funciona `dyn` lo verás en el 09; por ahora, es el tipo de error cómodo para `main`.
- Cuando `main` devuelve `Err`, Rust escribe `Error:` y el error con `{:?}` en la salida de errores, y sale con el código 1 (no 101: no es un pánico, es un error previsto).
- El error del archivo no dice **qué** archivo no existe. Lo arreglas en el paso 7.

> 🔁 **Si vienes de TS o Python:** `?` hace lo que hace una excepción al subir por las funciones, pero a la vista: cada `?` marca un punto donde la función puede terminar con un error, y la firma (`-> Result`) lo declara. Nada sube sin que lo veas.

### Paso 5 — Un error propio para las líneas

Una línea puede fallar de tres formas: que le falten campos, que el estado no sea un número o que los bytes no lo sean. Un `enum` las nombra a las tres, con el dato que ayuda a entender cada una. `desde_linea` vuelve, ahora devolviendo un `Result` con ese error:

```rust
use std::env;
use std::error::Error;
use std::fs;

#[derive(Debug)]
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

#[derive(Debug)]
enum ErrorLinea {
    Corta(usize),
    Estado(String),
    Bytes(String),
}

impl Peticion {
    fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
        let campos: Vec<&str> = linea.split_whitespace().collect();
        if campos.len() < 10 {
            return Err(ErrorLinea::Corta(campos.len()));
        }
        let estado = campos[8].parse::<u16>()?;
        let bytes = campos[9].parse::<u64>()?;
        Ok(Peticion {
            ip: campos[0].to_string(),
            metodo: campos[5].trim_start_matches('"').to_string(),
            ruta: campos[6].to_string(),
            estado,
            bytes,
        })
    }
}

fn main() -> Result<(), Box<dyn Error>> {
    let ruta = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&ruta)?;
    let mut bytes = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => {
                println!("{} {} {} → {}", p.ip, p.metodo, p.ruta, p.estado);
                bytes += p.bytes;
            }
            Err(e) => println!("línea {}: {e:?}", i + 1),
        }
    }
    println!("bytes: {bytes}");
    Ok(())
}
```

`parse::<u16>()` es lo mismo que `parse()` con el tipo dicho en el sitio: la sintaxis `::<…>` se llama *turbofish*. Equivale a `let estado: u16 = …`. `enumerate()` numera las líneas desde 0 (por eso el `i + 1`); los iteradores llegan en el 08.

```console
$ cargo run -- ../accesos.log
   Compiling lector v0.1.0 (/home/ana/rust/lab/lector)
error[E0277]: `?` couldn't convert the error to `ErrorLinea`
  --> src/main.rs:27:46
   |
27 |         let estado = campos[8].parse::<u16>()?;
   |                                --------------^ the trait `From<ParseIntError>` is not implemented for `ErrorLinea`
   |                                |
   |                                this can't be annotated with `?` because it has type `Result<_, ParseIntError>`
   |
note: `ErrorLinea` needs to implement `From<ParseIntError>`
  --> src/main.rs:15:1
   |
15 | enum ErrorLinea {
   | ^^^^^^^^^^^^^^^
   = note: the question mark operation (`?`) implicitly performs a conversion on the error value using the `From` trait

error[E0277]: `?` couldn't convert the error to `ErrorLinea`
  --> src/main.rs:28:45
   |
28 |         let bytes = campos[9].parse::<u64>()?;
   |                               --------------^ the trait `From<ParseIntError>` is not implemented for `ErrorLinea`
   |                               |
   |                               this can't be annotated with `?` because it has type `Result<_, ParseIntError>`
   |
note: `ErrorLinea` needs to implement `From<ParseIntError>`
  --> src/main.rs:15:1
   |
15 | enum ErrorLinea {
   | ^^^^^^^^^^^^^^^
   = note: the question mark operation (`?`) implicitly performs a conversion on the error value using the `From` trait

For more information about this error, try `rustc --explain E0277`.
error: could not compile `lector` (bin "lector") due to 2 previous errors
```

Léelo de arriba abajo: `?` intenta **convertir** el error. `parse` da un `ParseIntError` y la función promete devolver un `ErrorLinea`; el compilador no sabe pasar de uno a otro. La última nota lo explica: `?` convierte con el trait `From`. En `main` funcionaba porque `Box<dyn Error>` sabe recibir cualquier error; tu `ErrorLinea`, no.

Hay dos formas de arreglarlo: decirle a Rust cómo convertir (`impl From<ParseIntError> for ErrorLinea`, en el 09) o convertir tú cada error en el sitio. Ahora, la segunda: además, así cada error dice **qué campo** falló, cosa que el `ParseIntError` no sabe.

### Paso 6 — `map_err`: cada error, con su contexto

Cambia las dos líneas de `parse` por estas:

```rust
        let estado = campos[8]
            .parse::<u16>()
            .map_err(|_| ErrorLinea::Estado(campos[8].to_string()))?;
        let bytes = campos[9]
            .parse::<u64>()
            .map_err(|_| ErrorLinea::Bytes(campos[9].to_string()))?;
```

Añade, debajo del `enum`, un `impl` con un método que describa cada error (como `Clase::descripcion` en el 06):

```rust
impl ErrorLinea {
    fn descripcion(&self) -> String {
        match self {
            ErrorLinea::Corta(n) => format!("faltan campos (tiene {n} de 10)"),
            ErrorLinea::Estado(texto) => format!("el estado no es un número: {texto}"),
            ErrorLinea::Bytes(texto) => format!("los bytes no son un número: {texto}"),
        }
    }
}
```

Y en `main`, el brazo `Err`, para usarlo:

```rust
            Err(e) => println!("línea {}: {}", i + 1, e.descripcion()),
```

```console
$ cargo run -- ../accesos.log
   Compiling lector v0.1.0 (/home/ana/rust/lab/lector)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.13s
     Running `target/debug/lector ../accesos.log`
10.0.0.51 GET /static/app.js → 500
10.0.3.208 POST / → 200
10.0.3.167 GET /static/app.js → 200
10.0.2.46 GET / → 301
10.0.3.171 GET /static/style.css → 200
línea 6: el estado no es un número: 2OO
línea 7: faltan campos (tiene 7 de 10)
bytes: 196433
```

```anatomia-codigo
.map_err(|_| ErrorLinea::Estado(campos[8].to_string()))?;
.map_err( → si el `Result` es `Err`, cambia el error por otro; si es `Ok`, no lo toca
|_| → una función sin nombre (una *closure*, en el 08) que recibe el error original; `_` porque no lo usa
ErrorLinea::Estado(campos[8].to_string()) → el error nuevo: la variante `Estado` con el texto que no se pudo convertir
? → ahora el error ya es un `ErrorLinea`, el que promete la función, y `?` lo devuelve tal cual
```

Las dos líneas malas ya no detienen nada: `desde_linea` devuelve su error, `main` lo describe y sigue con la siguiente. Y una línea con el estado `2OO` ya no se cuela como «estado 0», como pasaba con el atajo del 06.

> 💡 ¿Por qué `descripcion` y no `{e:?}`? Pruébalo: con el `{:?}` del paso 5 el programa funciona, pero el compilador avisa `field '0' is never read` en cada variante: el `Debug` derivado no cuenta como uso. Un método que lee los datos es la solución honesta; en el 09, el trait `Display` hará que `{e}` funcione con tus errores igual que con `ParseIntError`.

### Paso 7 — Contexto para el error del archivo y `stderr`

Dos detalles más en `main`: que el error del archivo diga qué archivo era, y que los errores vayan a la salida de errores. Cambia `main` por este:

```rust
fn main() -> Result<(), Box<dyn Error>> {
    let ruta = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&ruta).map_err(|e| format!("{ruta}: {e}"))?;
    let mut validas = 0;
    let mut bytes = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => {
                println!("{} {} {} → {}", p.ip, p.metodo, p.ruta, p.estado);
                validas += 1;
                bytes += p.bytes;
            }
            Err(e) => eprintln!("línea {}: {}", i + 1, e.descripcion()),
        }
    }
    println!("válidas: {validas}, bytes: {bytes}");
    Ok(())
}
```

El archivo completo está en [`solution/main.rs`](solution/main.rs).

```console
$ cargo run -q -- ../no-existe.log
Error: "../no-existe.log: No such file or directory (os error 2)"
$ cargo run -q -- ../accesos.log 2>/dev/null
10.0.0.51 GET /static/app.js → 500
10.0.3.208 POST / → 200
10.0.3.167 GET /static/app.js → 200
10.0.2.46 GET / → 301
10.0.3.171 GET /static/style.css → 200
válidas: 5, bytes: 196433
$ cargo run -q -- ../accesos.log >/dev/null
línea 6: el estado no es un número: 2OO
línea 7: faltan campos (tiene 7 de 10)
```

- `map_err(|e| format!("{ruta}: {e}"))` cambia el `io::Error` por un `String` con la ruta y el mensaje del error. Aquí la *closure* sí usa el error que recibe (`e`). `?` mete el `String` en la `Box<dyn Error>`.
- `eprintln!` es `println!` hacia la **salida de errores** (`stderr`). Con `2>/dev/null` desaparecen los avisos y queda el resultado limpio; con `>/dev/null`, solo los avisos. Así otro programa puede leer tu salida sin mezclarla con los problemas.

El resultado es la regla de este ejercicio: **en una biblioteca, devuelve errores; decide qué hacer con ellos lo más arriba posible**. `desde_linea` no imprime ni se detiene: dice qué falló. Es `main` quien decide saltar la línea, contarla y avisar.

> 🔁 **Si vienes de TS o Python:** `eprintln!` es `console.error` o `print(..., file=sys.stderr)`. Y `map_err` con contexto es lo que en Python haces con `raise ErrorNuevo(...) from e`.

## Verifica

```console
$ cd ../..
$ bash exercises/07-errores/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Los tipos ya están definidos (`ErrorLinea` y una `Peticion` más corta): escribe el cuerpo de las funciones hasta que `cargo test` pase.

```console
$ cp -r exercises/07-errores/retos lab/retos-07
$ cd lab/retos-07
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_ruta ... FAILED
test tests::reto2_estado ... FAILED
test tests::reto3_bytes ... FAILED
test tests::reto4_desde_linea ... FAILED
test tests::reto5_bytes_totales ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

Abre `lab/retos-07/src/lib.rs`:

1. ⭐ `ruta`: el séptimo campo de una línea, o `None` si no lo hay. Con `get` y `?`, sin `if` ni `match`.
2. ⭐ `estado`: el texto como `u16`, o `ErrorLinea::Estado` con el texto.
3. ⭐⭐ `bytes`: como `estado`, pero `-` (una respuesta sin cuerpo) cuenta como 0.
4. ⭐⭐ `Peticion::desde_linea`, con los retos 2 y 3 y `?`. Un estado fuera de 100 a 599 (como `999`) también es `ErrorLinea::Estado`.
5. ⭐⭐⭐ `bytes_totales`: suma los bytes de todas las líneas; la primera inválida lo detiene todo y devuelve su número de línea junto con el error.

<details>
<summary>Pistas</summary>

- **1.** `campos.get(6)` devuelve un `Option<&&str>`. `?` también funciona con `Option`, en una función que devuelve `Option`: con `None`, sale devolviendo `None`.
- **2.** Es el `map_err` del paso 6, sin el `?`: el `Result` que da `map_err` ya es lo que devuelve la función.
- **3.** Antes de `parse`, un `if texto == "-"` con `return Ok(0);`.
- **4.** `estado(campos[8])?` ya da un `ErrorLinea`: no hace falta `map_err`. Para el rango, `(100..=599).contains(&estado)`.
- **5.** El `for (i, linea) in texto.lines().enumerate()` del paso 5 y un `map_err` que convierta el error en la tupla `(i + 1, e)`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/lector lab/retos-07
```

O consérvalos y borra solo lo compilado con `cargo clean` dentro de cada uno. El log `lab/accesos.log` lo vuelves a generar en el 08.
