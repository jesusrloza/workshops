# 06 · Structs, enums y `match`

> **Objetivo:** crear tus propios tipos: una `struct` para la petición de una línea de log, con métodos, y un `enum` para la clase de su estado HTTP; usar `match` para tratar cada caso y ver cómo el compilador te avisa cuando añades uno nuevo. Al final conviertes líneas reales del log en peticiones, y descubres que `Option` es un `enum` más.

**Tiempo:** 45 min · **Conceptos:** `struct`, campos, `#[derive(Debug)]`, `{:?}` y `{:#?}`, `impl`, métodos con `&self`, funciones asociadas y `Self`, `enum`, variantes con datos, `match` sobre un `enum`, patrones que capturan (`otro =>`), exhaustividad, `Option` como `enum`, cadenas *raw* (`r#"…"#`)

Hasta ahora una petición eran variables sueltas o una tupla `(u16, u64)`, en la que nadie sabe qué es `.1`. Con una `struct`, cada dato tiene nombre y tipo, y con un `enum`, el compilador conoce **todas** las formas que puede tener un valor.

## Antes de empezar

```console
$ bash exercises/06-structs-enums/check.sh --pre
```

## Pasos

### Paso 1 — Crea el proyecto

```console
$ cargo new lab/registro
    Creating binary (application) `registro` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ cd lab/registro
```

En cada paso **reemplazas** `src/main.rs` (o la parte que se indica). Cada versión completa está en [`solution/`](solution/) como `pasoN.rs`.

### Paso 2 — Una `struct` para la petición

```rust
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

fn main() {
    let p = Peticion {
        ip: String::from("10.0.0.7"),
        metodo: String::from("GET"),
        ruta: String::from("/index.html"),
        estado: 200,
        bytes: 5120,
    };
    println!("{} pidió {}", p.ip, p.ruta);
    println!("{} → {} ({} bytes)", p.metodo, p.estado, p.bytes);
    println!("{p:?}");
}
```

```console
$ cargo run
   Compiling registro v0.1.0 (/home/ana/rust/lab/registro)
error[E0277]: `Peticion` doesn't implement `Debug`
  --> src/main.rs:19:15
   |
19 |     println!("{p:?}");
   |               ^^^^^ `Peticion` cannot be formatted using `{:?}` because it doesn't implement `Debug`
   |
   = help: the trait `Debug` is not implemented for `Peticion`
help: consider annotating `Peticion` with `#[derive(Debug)]`
   |
 1 + #[derive(Debug)]
 2 | struct Peticion {
   |

For more information about this error, try `rustc --explain E0277`.
error: could not compile `registro` (bin "registro") due to 1 previous error
```

La `struct` define un tipo nuevo con campos con nombre. Se crea con `Peticion { campo: valor, … }`, dando **todos** los campos, y se lee con `p.campo`.

Los campos de texto son `String` y no `&str`: la petición es **dueña** de sus datos, como aprendiste en el 05. Una `struct` con `&str` tendría que demostrar que el texto prestado vive más que ella, con *lifetimes* escritos a mano; cuando una `struct` guarda algo, lo normal es que sea suyo.

`{:?}` no funciona con un tipo nuevo: Rust no sabe cómo mostrarlo hasta que se lo pides. Lo pide un *trait*, `Debug`, como el `Div` del 03.

### Paso 3 — `#[derive(Debug)]`

Haz caso al `help:` y añade la línea encima de la `struct`, y otro `println!` con `{p:#?}`:

```rust
#[derive(Debug)]
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

fn main() {
    let p = Peticion {
        ip: String::from("10.0.0.7"),
        metodo: String::from("GET"),
        ruta: String::from("/index.html"),
        estado: 200,
        bytes: 5120,
    };
    println!("{} pidió {}", p.ip, p.ruta);
    println!("{} → {} ({} bytes)", p.metodo, p.estado, p.bytes);
    println!("{p:?}");
    println!("{p:#?}");
}
```

```console
$ cargo run
   Compiling registro v0.1.0 (/home/ana/rust/lab/registro)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.10s
     Running `target/debug/registro`
10.0.0.7 pidió /index.html
GET → 200 (5120 bytes)
Peticion { ip: "10.0.0.7", metodo: "GET", ruta: "/index.html", estado: 200, bytes: 5120 }
Peticion {
    ip: "10.0.0.7",
    metodo: "GET",
    ruta: "/index.html",
    estado: 200,
    bytes: 5120,
}
```

`#[derive(Debug)]` es un **atributo**: le pide al compilador que escriba por ti el código que muestra la `struct`. `{:?}` la muestra en una línea y `{:#?}` en varias, con sangría, para depurar estructuras grandes. Hay más traits que se derivan así (`Clone`, `PartialEq`…): los verás en los retos y en el 09.

> 🔁 **Si vienes de TS o Python:** una `struct` es como una `interface` o un `type` de TS con objetos que la cumplen, o una `@dataclass` de Python. La diferencia: no puedes añadir campos sobre la marcha (`p.nuevo = 1`), ni dejar uno sin dar. `#[derive(Debug)]` es el `__repr__` que `@dataclass` genera solo.

### Paso 4 — Métodos: `impl`

Añade un bloque `impl` debajo de la `struct`, con una función para crear peticiones y dos métodos, y cambia `main`:

```rust
#[derive(Debug)]
struct Peticion {
    ip: String,
    metodo: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

impl Peticion {
    fn nueva(ip: &str, metodo: &str, ruta: &str, estado: u16, bytes: u64) -> Self {
        Peticion {
            ip: ip.to_string(),
            metodo: metodo.to_string(),
            ruta: ruta.to_string(),
            estado,
            bytes,
        }
    }

    fn es_error(&self) -> bool {
        self.estado >= 400
    }

    fn kib(&self) -> f64 {
        self.bytes as f64 / 1024.0
    }
}

fn main() {
    let p = Peticion::nueva("10.0.0.9", "GET", "/no-existe", 404, 1536);
    println!("{} {} {} → {}", p.ip, p.metodo, p.ruta, p.estado);
    println!("¿error? {}, {} KiB", p.es_error(), p.kib());
    println!("{p:?}");
}
```

```console
$ cargo run
   Compiling registro v0.1.0 (/home/ana/rust/lab/registro)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.12s
     Running `target/debug/registro`
10.0.0.9 GET /no-existe → 404
¿error? true, 1.5 KiB
Peticion { ip: "10.0.0.9", metodo: "GET", ruta: "/no-existe", estado: 404, bytes: 1536 }
```

Dentro de `impl Peticion` hay dos tipos de funciones:

- **Funciones asociadas**, sin `self`: se llaman con `Peticion::nueva(…)`, como `String::from(…)`. `Self` es otro nombre para el tipo del `impl`. Rust no tiene constructores: `nueva` (o `new`, en inglés) es solo una convención. Recibe `&str` y copia con `to_string()` lo que guarda: el patrón del 05.
- **Métodos**, con `&self`: se llaman con `p.es_error()`, y dentro, `self` es la petición.

`estado,` es la forma corta de `estado: estado,`, cuando la variable se llama igual que el campo (como en los objetos de TS).

```anatomia-codigo
fn es_error(&self) -> bool {
fn es_error → un método: una función dentro del `impl`
&self → la petición sobre la que se llama, **prestada** para leer: `p.es_error()` equivale a `Peticion::es_error(&p)`
-> bool → lo que devuelve, como cualquier función
```

Con `&self` el método solo lee. Si necesitara cambiar algún campo, sería `&mut self`; y con `self` a secas se quedaría con la petición (la consumiría), igual que los parámetros del 05.

> 🔁 **Si vienes de TS o Python:** `&self` es el `self` explícito de Python, que además dice si el método lee, modifica o consume el objeto. En TS es el `this` implícito de una clase. Rust separa los datos (`struct`) del comportamiento (`impl`), y no hay herencia: para compartir comportamiento entre tipos están los traits (09).

### Paso 5 — Un `enum` para la clase del estado

En el 04 la clase del estado era un texto (`"error del cliente"`). Un texto puede tener erratas y nadie comprueba que lo tratas bien. Un `enum` declara **todas** las clases posibles, y una de ellas lleva un dato: el estado raro que no encaja.

Añade el método `clase` **dentro** del `impl Peticion`, después de `kib`:

```rust
    fn clase(&self) -> Clase {
        match self.estado {
            200..=299 => Clase::Exito,
            300..=399 => Clase::Redireccion,
            400..=499 => Clase::ErrorCliente,
            500..=599 => Clase::ErrorServidor,
            otro => Clase::Otra(otro),
        }
    }
```

Y debajo del `impl`, el `enum`, su propio `impl`, una función para mostrar una petición y el nuevo `main`:

```rust
#[derive(Debug)]
enum Clase {
    Exito,
    Redireccion,
    ErrorCliente,
    ErrorServidor,
    Otra(u16),
}

impl Clase {
    fn descripcion(&self) -> String {
        match self {
            Clase::Exito => String::from("éxito"),
            Clase::Redireccion => String::from("redirección"),
            Clase::ErrorCliente => String::from("error del cliente"),
            Clase::ErrorServidor => String::from("error del servidor"),
            Clase::Otra(estado) => format!("estado raro ({estado})"),
        }
    }
}

fn muestra(p: &Peticion) {
    let clase = p.clase();
    let texto = clase.descripcion();
    println!("{} {} {} → {clase:?}: {texto}", p.ip, p.metodo, p.ruta);
    if p.es_error() {
        println!("  ¡error! ({} KiB)", p.kib());
    }
}

fn main() {
    let peticiones = [
        Peticion::nueva("10.0.0.7", "GET", "/index.html", 200, 5120),
        Peticion::nueva("10.0.0.9", "GET", "/no-existe", 404, 1536),
        Peticion::nueva("10.0.0.7", "GET", "/subida", 102, 0),
    ];
    for p in &peticiones {
        muestra(p);
    }
}
```

```console
$ cargo run
   Compiling registro v0.1.0 (/home/ana/rust/lab/registro)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.12s
     Running `target/debug/registro`
10.0.0.7 GET /index.html → Exito: éxito
10.0.0.9 GET /no-existe → ErrorCliente: error del cliente
  ¡error! (1.5 KiB)
10.0.0.7 GET /subida → Otra(102): estado raro (102)
```

- Un valor de tipo `Clase` es **una** de sus variantes: `Clase::Exito`, `Clase::ErrorCliente`… y `Clase::Otra(102)`, que además lleva un `u16` dentro.
- En `match self.estado`, el último brazo no es `_` sino `otro`: un patrón que coincide con cualquier valor **y lo guarda** en esa variable, para usarlo a la derecha de `=>`.
- En `descripcion`, `Clase::Otra(estado)` saca el número que lleva la variante. Es la única forma de llegar a él: el dato solo existe si la variante es `Otra`.
- `for p in &peticiones` recorre el array **prestado**: cada `p` es un `&Peticion`, justo lo que pide `muestra`. Sin el `&`, el `for` movería las peticiones fuera del array (05).

```anatomia-codigo
Clase::Otra(estado) => format!("estado raro ({estado})"),
Clase::Otra → el patrón: coincide solo con la variante `Otra`
(estado) → captura el `u16` que lleva dentro en una variable nueva
=> format!("estado raro ({estado})") → el valor de este brazo, un `String` como el de los demás
```

> 🔁 **Si vienes de TS o Python:** es una **unión discriminada** de TS: `type Clase = { tipo: "exito" } | … | { tipo: "otra", estado: number }`, con `switch (c.tipo)`. En Rust es más corto y el compilador comprueba que cubres todos los casos sin trucos (en TS hace falta el truco del `never`). Los `Enum` de Python no llevan datos; lo más parecido son varias `@dataclass` unidas con `|` y un `match`/`case`, sin comprobación de que estén todas.

### Paso 6 — Añade una variante y deja que el compilador te guíe

Los estados 1xx existen (`101 Switching Protocols`, por ejemplo). Añade la variante `Informativa` al principio del `enum`, y su brazo en `clase()`:

```rust
enum Clase {
    Informativa,
    Exito,
```

```rust
        match self.estado {
            100..=199 => Clase::Informativa,
            200..=299 => Clase::Exito,
```

Pero **no** toques `descripcion`:

```console
$ cargo run
   Compiling registro v0.1.0 (/home/ana/rust/lab/registro)
error[E0004]: non-exhaustive patterns: `&Clase::Informativa` not covered
  --> src/main.rs:53:15
   |
53 |         match self {
   |               ^^^^ pattern `&Clase::Informativa` not covered
   |
note: `Clase` defined here
  --> src/main.rs:42:6
   |
42 | enum Clase {
   |      ^^^^^
43 |     Informativa,
   |     ----------- not covered
   = note: the matched value is of type `&Clase`
help: ensure that all possible cases are being handled by adding a match arm with a wildcard pattern or an explicit pattern as shown
   |
58 ~             Clase::Otra(estado) => format!("estado raro ({estado})"),
59 ~             &Clase::Informativa => todo!(),
   |

For more information about this error, try `rustc --explain E0004`.
error: could not compile `registro` (bin "registro") due to 1 previous error
```

Este es el superpoder del `match` exhaustivo. En un programa grande, una variante nueva rompe la compilación en **cada** `match` que no la trata, y el error te lleva a cada sitio. En TS o Python, el caso nuevo pasaría en silencio por el `default` o por ninguna rama.

Por eso, con tus propios `enum`, evita el brazo `_`: si hubieras escrito `_ => String::from("otra cosa")` en `descripcion`, ahora compilaría sin avisarte.

> 💡 El `help:` escribe `&Clase::Informativa` porque `self` es un `&Clase`. No hace falta el `&`: `match` sobre una referencia acepta los patrones sin él. Así lo escribirás en el paso siguiente.

### Paso 7 — `Option` es un `enum`: de una línea del log a una `Peticion`

Ahora, lo que de verdad hace falta: convertir una línea del log en una `Peticion`. No todas las líneas son válidas, así que la función devuelve un `Option<Peticion>`. Haz tres cambios:

1. Añade el brazo que falta en `descripcion`: `Clase::Informativa => String::from("informativa"),`.
2. Cambia la función `nueva` del `impl Peticion` por esta otra:

```rust
    fn desde_linea(linea: &str) -> Option<Peticion> {
        let campos: Vec<&str> = linea.split_whitespace().collect();
        if campos.len() < 10 {
            return None;
        }
        Some(Peticion {
            ip: campos[0].to_string(),
            metodo: campos[5].trim_start_matches('"').to_string(),
            ruta: campos[6].to_string(),
            estado: campos[8].parse().unwrap_or(0),
            bytes: campos[9].parse().unwrap_or(0),
        })
    }
```

3. Y `main`, por este:

```rust
fn main() {
    let lineas = [
        r#"10.0.0.7 - - [15/Dec/2026:10:00:01 +0000] "GET /index.html HTTP/1.1" 200 5120 "-" "curl/8.20""#,
        r#"10.0.0.9 - - [15/Dec/2026:10:00:02 +0000] "GET /no-existe HTTP/1.1" 404 1536 "-" "curl/8.20""#,
        "esto no es una línea de log",
    ];
    for linea in lineas {
        match Peticion::desde_linea(linea) {
            Some(p) => muestra(&p),
            None => println!("inválida: {linea}"),
        }
    }
}
```

El archivo completo está en [`solution/main.rs`](solution/main.rs).

```console
$ cargo run
   Compiling registro v0.1.0 (/home/ana/rust/lab/registro)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.13s
     Running `target/debug/registro`
10.0.0.7 GET /index.html → Exito: éxito
10.0.0.9 GET /no-existe → ErrorCliente: error del cliente
  ¡error! (1.5 KiB)
inválida: esto no es una línea de log
```

`Option` no es nada especial del lenguaje. Está definido en la biblioteca estándar, casi exactamente así:

```rust
enum Option<T> {
    None,
    Some(T),
}
```

La `T` es un **genérico**: «cualquier tipo» (09). `Some(p)` es una variante con un dato, como `Clase::Otra(102)`, y el `match` de `main` es igual que el de `descripcion`: si no tratas el `None`, no compila. Por eso en Rust no existe el `TypeError: Cannot read properties of undefined` de JS ni el `AttributeError: 'NoneType' object has no attribute` de Python.

Lo nuevo de `desde_linea`:

| Pieza | Qué hace |
|---|---|
| `split_whitespace().collect()` | parte la línea por los espacios y junta las piezas en un `Vec<&str>`: vistas de la línea, sin copiar (05). `collect` se ve en el 08 |
| `campos[5].trim_start_matches('"')` | quita la comilla de `"GET`: los campos se cuentan por espacios, no por comillas |
| `.parse().unwrap_or(0)` | si el estado o los bytes no son números, pone 0. Es un atajo: en el 07 lo harás bien, devolviendo un error que diga qué falló |
| `r#"…"#` | una cadena ***raw***: las `"` de dentro no cierran la cadena y `\` no escapa nada. Útil para líneas de log, rutas de Windows y expresiones regulares (en Python, `r"…"`) |

> 💡 Si solo te interesa un caso, `if let` es un `match` de un brazo: `if let Some(p) = Peticion::desde_linea(linea) { muestra(&p); }`. Se lee «si encaja con `Some(p)`, haz esto».

## Verifica

```console
$ cd ../..
$ bash exercises/06-structs-enums/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Los tipos ya están definidos en el archivo (`Metodo`, `Clase` y `Peticion`, donde ahora el método es un `enum`): escribe los cuerpos de sus métodos hasta que `cargo test` pase.

```console
$ cp -r exercises/06-structs-enums/retos lab/retos-06
$ cd lab/retos-06
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_metodo ... FAILED
test tests::reto2_clase ... FAILED
test tests::reto3_es_error ... FAILED
test tests::reto5_desde_linea ... FAILED
test tests::reto4_es_lectura ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

Abre `lab/retos-06/src/lib.rs`:

1. ⭐ `Metodo::desde`: de `"GET"` a `Metodo::Get`, y así con `POST` y `HEAD`; cualquier otro, `Metodo::Otro` con el texto dentro.
2. ⭐ `Clase::desde`: la clase de un estado, como en el paso 6.
3. ⭐⭐ `Clase::es_error`: `true` solo para `ErrorCliente` y `ErrorServidor`.
4. ⭐⭐ `Peticion::es_lectura`: `true` si el método es `Get` o `Head`.
5. ⭐⭐⭐ `Peticion::desde_linea`, sin atajos: `None` si faltan campos o el estado no es un número; los bytes pueden ser `-` (una respuesta sin cuerpo) y cuentan como 0, pero cualquier otro texto da `None`.

<details>
<summary>Pistas</summary>

- **1.** Un `match` sobre el texto, con un último brazo que capture (`otro =>`) y lo copie con `to_string()`.
- **2.** Es el `match` del paso 6, con `Clase::Otra(otro)` al final.
- **3.** La macro `matches!` del reto 2 del 04 también acepta variantes: `matches!(self, Clase::A | Clase::B)`.
- **4.** Lo mismo, sobre `self.metodo`.
- **5.** `parse()` devuelve un `Result`, otro `enum` con dos variantes: `Ok(valor)` y `Err(error)`. Haz `match` sobre él y, en el brazo `Err(_)`, `return None`. Para los bytes, un `match` sobre el texto: `"-" => 0`, y cualquier otro, a `parse()`. El método, con `Metodo::desde` del reto 1.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/registro lab/retos-06
```

O consérvalos y borra solo lo compilado con `cargo clean` dentro de cada uno.
