# 08 · Colecciones e iteradores

> **Objetivo:** guardar las peticiones de un log en un `Vec`, contar con `HashMap` y `HashSet`, y recorrerlas con iteradores y *closures* (`map`, `filter`, `sum`, `collect`) en lugar de bucles a mano. Al final, tu programa da **la misma salida** que el script de Python del taller con un log de mil líneas.

**Tiempo:** 50 min · **Conceptos:** `Vec` (`new`, `push`, `len`, `last`), `if let`, iteradores (`iter`, `map`, `filter`, `count`, `sum`, `take`, `enumerate`), *closures* (`|p| …`), evaluación perezosa, `collect` y el tipo de destino, `HashSet`, `HashMap` y `entry().or_insert()`, `sort_by` con `cmp` y `then`, `diff` con `<(…)`

Hasta ahora cada línea se trataba y se olvidaba. Para un resumen hay que **guardar** y **contar**: cuántas IP distintas, cuántas veces aparece cada ruta, cuáles son las más pedidas. Es justo lo que hace [`referencia/logstats.py`](../../referencia/logstats.py) con un `Counter` y un `set`.

## Antes de empezar

```console
$ bash exercises/08-colecciones/check.sh --pre
```

## Pasos

### Paso 1 — El proyecto y el oráculo

Crea el proyecto y un log de mil líneas. El script de Python dice qué resultado debe dar tu programa: es el **oráculo** del que se habla en el 00.

```console
$ cargo new lab/resumen
    Creating binary (application) `resumen` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ python3 referencia/genera-log.py 1000 > lab/accesos.log
$ python3 referencia/logstats.py lab/accesos.log --top 3
peticiones: 1000
inválidas:  0
ips únicas: 188
bytes:      27832201
errores:    150 (15.0 %)
top 3 rutas:
       136  /static/style.css
       132  /index.html
       127  /static/app.js
$ cd lab/resumen
```

En cada paso **reemplazas** `src/main.rs` (o la parte que se indica). Cada versión completa está en [`solution/`](solution/) como `pasoN.rs`.

### Paso 2 — Un `Vec` con las peticiones

Parte del final del 07: la misma `Peticion` (sin el método, que el resumen no usa), el mismo `ErrorLinea` y el mismo `desde_linea`. Lo nuevo está en `main`: las peticiones válidas se **guardan** en un `Vec`.

```rust
use std::env;
use std::error::Error;
use std::fs;

struct Peticion {
    ip: String,
    ruta: String,
    estado: u16,
    bytes: u64,
}

enum ErrorLinea {
    Corta(usize),
    Estado(String),
    Bytes(String),
}

impl ErrorLinea {
    fn descripcion(&self) -> String {
        match self {
            ErrorLinea::Corta(n) => format!("faltan campos (tiene {n} de 10)"),
            ErrorLinea::Estado(texto) => format!("el estado no es un número: {texto}"),
            ErrorLinea::Bytes(texto) => format!("los bytes no son un número: {texto}"),
        }
    }
}

impl Peticion {
    fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
        let campos: Vec<&str> = linea.split_whitespace().collect();
        if campos.len() < 10 {
            return Err(ErrorLinea::Corta(campos.len()));
        }
        let estado = campos[8]
            .parse::<u16>()
            .map_err(|_| ErrorLinea::Estado(campos[8].to_string()))?;
        let bytes = campos[9]
            .parse::<u64>()
            .map_err(|_| ErrorLinea::Bytes(campos[9].to_string()))?;
        Ok(Peticion {
            ip: campos[0].to_string(),
            ruta: campos[6].to_string(),
            estado,
            bytes,
        })
    }
}

fn main() -> Result<(), Box<dyn Error>> {
    let archivo = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&archivo).map_err(|e| format!("{archivo}: {e}"))?;
    let mut peticiones: Vec<Peticion> = Vec::new();
    let mut invalidas = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => peticiones.push(p),
            Err(e) => {
                eprintln!("línea {}: {}", i + 1, e.descripcion());
                invalidas += 1;
            }
        }
    }
    println!("peticiones: {}", peticiones.len());
    println!("inválidas:  {invalidas}");
    if let Some(p) = peticiones.last() {
        println!("la última:  {} {} {} {}", p.ip, p.ruta, p.estado, p.bytes);
    }
    Ok(())
}
```

```console
$ cargo run -- ../accesos.log
   Compiling resumen v0.1.0 (/home/ana/rust/lab/resumen)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.12s
     Running `target/debug/resumen ../accesos.log`
peticiones: 1000
inválidas:  0
la última:  10.0.1.248 /index.html 500 32247
```

- `Vec<Peticion>` es una lista que crece, con elementos del mismo tipo. `Vec::new()` la crea vacía y `push` añade al final. Ya usabas uno: `campos` es un `Vec<&str>`.
- `push(p)` **mueve** la petición dentro del `Vec` (05): ahora el dueño es la lista, y la variable `p` ya no se puede usar.
- `last()` devuelve un `Option<&Peticion>`: la lista podría estar vacía. Como con `get` en el 03, Rust no te deja olvidar ese caso; `peticiones[999]` también funcionaría, pero con un pánico si no hay tantas.
- `if let Some(p) = …` es el `match` de un brazo que viste en el 06: si hay última, la muestra; si no, nada.
- La variable del archivo se llama ahora `archivo` y no `ruta`, para no confundirla con la ruta de cada petición.

> 🔁 **Si vienes de TS o Python:** `Vec<T>` es el `T[]` de TS o la `list` de Python, pero con un solo tipo de elemento. `push` es `push` y `append`; `last()` es `arr.at(-1)` (que da `undefined` si está vacío) o `lista[-1]` (que lanza `IndexError`).

### Paso 3 — Sumar con un iterador

Para sumar los bytes podrías escribir un `for` con un acumulador, como en el 04. Con un iterador cabe en una línea. Añade esto antes del `Ok(())`:

```rust
    let bytes = peticiones.iter().map(|p| p.bytes).sum();
    println!("bytes:      {bytes}");
```

```console
$ cargo run -- ../accesos.log
   Compiling resumen v0.1.0 (/home/ana/rust/lab/resumen)
error[E0283]: type annotations needed
    --> src/main.rs:68:9
     |
  68 |     let bytes = peticiones.iter().map(|p| p.bytes).sum();
     |         ^^^^^                                      --- type must be known at this point
     |
     = note: the type must implement `Sum<u64>`
help: the trait `Sum` is implemented for `u64`
    --> /home/ana/.rustup/toolchains/stable-x86_64-unknown-linux-gnu/lib/rustlib/src/rust/library/core/src/iter/traits/accum.rs:50:9
     |
  50 |         impl Sum for $a {
     |         ^^^^^^^^^^^^^^^
...
 206 | integer_sum_product! { i8 i16 i32 i64 i128 isize u8 u16 u32 u64 u128 usize }
     | ---------------------------------------------------------------------------- in this macro invocation
note: required by a bound in `std::iter::Iterator::sum`
    --> /home/ana/.rustup/toolchains/stable-x86_64-unknown-linux-gnu/lib/rustlib/src/rust/library/core/src/iter/traits/iterator.rs:3678:12
     |
  42 | pub const trait Iterator {
...
3675 |     fn sum<S>(self) -> S
...
3678 |         S: [const] Sum<Self::Item>,
     |            ^^^^^^^^^^^^^^^^^^^^^^^ required by this bound in `Iterator::sum`
     = note: this error originates in the macro `integer_sum_product` (in Nightly builds, run with -Z macro-backtrace for more info)
help: consider giving `bytes` an explicit type, where the type for type parameter `S` is specified
     |
  68 |     let bytes: u64 = peticiones.iter().map(|p| p.bytes).sum();
     |              +++++

For more information about this error, try `rustc --explain E0283`.
error: could not compile `resumen` (bin "resumen") due to 1 previous error
```

Un error largo, con trozos de la biblioteca estándar que no escribiste. No te asustes: lee la **primera línea** (qué pasa: falta un tipo) y el **último `help:`** (cómo arreglarlo). Lo de en medio es para quien quiera saber por qué.

El motivo: `sum` sabe sumar hacia muchos tipos (`u64`, `u128`, `f64`…) y no sabe cuál quieres. Es lo mismo que pasaba con `parse` en el 03 y con `collect` en el 02: cuando un método puede devolver varios tipos, se lo dices en la variable.

### Paso 4 — `map`, `filter` y las *closures*

Cambia las dos líneas del paso anterior por estas, que también cuentan los errores:

```rust
    let bytes: u64 = peticiones.iter().map(|p| p.bytes).sum();
    let errores = peticiones.iter().filter(|p| p.estado >= 400).count();
    let pct = errores as f64 * 100.0 / peticiones.len() as f64;
    println!("bytes:      {bytes}");
    println!("errores:    {errores} ({pct:.1} %)");
```

```console
$ cargo run -q -- ../accesos.log
peticiones: 1000
inválidas:  0
la última:  10.0.1.248 /index.html 500 32247
bytes:      27832201
errores:    150 (15.0 %)
```

```anatomia-codigo
let bytes: u64 = peticiones.iter().map(|p| p.bytes).sum();
: u64 → el tipo que pedía el `help:`; de él deduce `sum` hacia dónde sumar
peticiones.iter() → un iterador que va dando cada petición **prestada** (`&Peticion`), sin mover nada fuera del `Vec`
.map( → transforma cada elemento con la función que recibe
|p| p.bytes → esa función, una *closure*: sin nombre; entre barras, los parámetros (cada petición), y detrás, lo que devuelve (sus bytes)
.sum() → recorre el iterador hasta el final y suma lo que le llega
```

- Una ***closure*** es una función que escribes en el sitio. El compilador deduce los tipos (`p` es un `&Peticion`) y puede **leer variables de fuera**, como la `i` del reto 5 del 07. Si ocupa varias líneas, lleva llaves: `|p| { … }`.
- `filter` deja pasar solo las peticiones para las que la *closure* devuelve `true`, y `count` las cuenta.
- Los iteradores son **perezosos**: `iter()`, `map` y `filter` no hacen nada por sí solos; solo preparan el trabajo. Lo hace el último método (`sum`, `count`, `collect`), que recorre la lista **una vez**, sin crear listas intermedias. Por eso esta versión es igual de rápida que un `for` escrito a mano.
- `{pct:.1}` muestra un decimal, como `round(…, 1)` en el script de Python.

Los métodos de iterador más usados:

| Método | Qué hace | Devuelve |
|---|---|---|
| `map(\|x\| …)` | transforma cada elemento | otro iterador |
| `filter(\|x\| …)` | deja pasar los que cumplen la condición | otro iterador |
| `enumerate()` | numera desde 0: da tuplas `(i, x)` | otro iterador |
| `take(n)` | solo los `n` primeros | otro iterador |
| `count()` · `sum()` | cuántos hay · la suma | un número |
| `any(\|x\| …)` · `all(\|x\| …)` | ¿alguno cumple? · ¿todos cumplen? | `bool` |
| `find(\|x\| …)` · `position(\|x\| …)` | el primero que cumple · su posición | `Option` |
| `collect()` | junta los elementos en una colección (`Vec`, `HashSet`, `String`…) | la colección que pidas |

La búsqueda del reto del 04 (el primer error de una lista) es `estados.iter().position(|&e| es_error(e))`.

> 🔁 **Si vienes de TS o Python:** `|p| p.bytes` es `p => p.bytes` en TS y `lambda p: p.bytes` en Python. Pero los `map` y `filter` de los arrays de TS **no** son perezosos: cada uno crea un array nuevo. Los iteradores de Rust se parecen más a los generadores de Python: `sum(p.bytes for p in peticiones)` tampoco crea una lista.

### Paso 5 — `HashSet`: las IP distintas

Un `HashSet` guarda valores sin repetidos. Añade el `use` al principio del archivo:

```rust
use std::collections::HashSet;
```

Y estas dos líneas antes del `Ok(())`:

```rust
    let ips: HashSet<&str> = peticiones.iter().map(|p| p.ip.as_str()).collect();
    println!("ips únicas: {}", ips.len());
```

```console
$ cargo run -q -- ../accesos.log
peticiones: 1000
inválidas:  0
la última:  10.0.1.248 /index.html 500 32247
bytes:      27832201
errores:    150 (15.0 %)
ips únicas: 188
```

- `collect()` junta lo que da el iterador en la colección que dice el tipo de la variable: aquí un `HashSet`, así que las IP repetidas desaparecen. Con `Vec<&str>` tendrías las mil.
- El conjunto guarda `&str`, no `String`: son **vistas** de las IP que siguen dentro de `peticiones` (05). No se copia ningún texto. A cambio, el conjunto no puede vivir más que `peticiones`, y el compilador lo comprueba.

> 🔁 **Si vienes de TS o Python:** es el `Set` de TS y el `set` de Python: `len({p.ip for p in peticiones})`.

### Paso 6 — `HashMap`: cuántas veces aparece cada ruta

Para contar hace falta un diccionario: de cada ruta, cuántas veces aparece. Cambia el `use` por este, que trae los dos tipos:

```rust
use std::collections::{HashMap, HashSet};
```

Y añade antes del `Ok(())`:

```rust
    let mut rutas: HashMap<&str, usize> = HashMap::new();
    for p in &peticiones {
        *rutas.entry(p.ruta.as_str()).or_insert(0) += 1;
    }
    println!("rutas:      {rutas:?}");
```

Ejecútalo **dos veces** y mira la última línea:

```console
$ cargo run -q -- ../accesos.log | tail -n 1
rutas:      {"/api/tareas/7": 118, "/static/app.js": 127, "/login": 124, "/api/tareas": 122, "/static/style.css": 136, "/": 126, "/año/señal": 115, "/index.html": 132}
$ cargo run -q -- ../accesos.log | tail -n 1
rutas:      {"/": 126, "/año/señal": 115, "/api/tareas/7": 118, "/api/tareas": 122, "/static/style.css": 136, "/login": 124, "/static/app.js": 127, "/index.html": 132}
```

Los números son los mismos, pero el **orden cambia** en cada ejecución (el tuyo será otro). Un `HashMap` no guarda ningún orden: ni el de inserción ni el alfabético. Rust, además, lo baraja a propósito en cada programa, para que nadie dependa de un orden que no está garantizado y para que un atacante no pueda adivinar dónde cae cada clave.

```anatomia-codigo
*rutas.entry(p.ruta.as_str()).or_insert(0) += 1;
* → «el valor al que apunta» lo que viene detrás: sin él, `+= 1` intentaría sumar a la referencia, no al número
rutas.entry(p.ruta.as_str()) → busca la entrada de esa ruta, exista o no
.or_insert(0) → si no existía, la crea con 0; en los dos casos devuelve un `&mut usize` al contador
+= 1 → suma uno al contador que está **dentro** del mapa
```

`entry` evita buscar dos veces (una para ver si existe y otra para cambiarla). Para leer, `rutas.get("/login")` devuelve un `Option<&usize>`, y `rutas["/login"]` el valor directamente, con un pánico si no existe.

> 🔁 **Si vienes de TS o Python:** es el `Map` de TS o el `dict` de Python, y la línea entera es `rutas[ruta] = rutas.get(ruta, 0) + 1`, o el `Counter` del script. Ojo con la diferencia: los `dict` de Python y los `Map` de TS **sí** recuerdan el orden de inserción; si en Rust necesitas un orden, lo pones tú (paso siguiente) o usas un `BTreeMap`, que guarda las claves ordenadas.

### Paso 7 — Ordenar: el top 3, igual que en Python

Falta ordenar las rutas de más a menos pedida y quedarse con las tres primeras. Cambia `main` entero por este, que además muestra las líneas en el mismo orden que el script de Python:

```rust
fn main() -> Result<(), Box<dyn Error>> {
    let archivo = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&archivo).map_err(|e| format!("{archivo}: {e}"))?;
    let mut peticiones: Vec<Peticion> = Vec::new();
    let mut invalidas = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => peticiones.push(p),
            Err(e) => {
                eprintln!("línea {}: {}", i + 1, e.descripcion());
                invalidas += 1;
            }
        }
    }

    let ips: HashSet<&str> = peticiones.iter().map(|p| p.ip.as_str()).collect();
    let bytes: u64 = peticiones.iter().map(|p| p.bytes).sum();
    let errores = peticiones.iter().filter(|p| p.estado >= 400).count();
    let pct = errores as f64 * 100.0 / peticiones.len() as f64;
    let mut rutas: HashMap<&str, usize> = HashMap::new();
    for p in &peticiones {
        *rutas.entry(p.ruta.as_str()).or_insert(0) += 1;
    }
    let mut top: Vec<(&str, usize)> = rutas.into_iter().collect();
    top.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));

    println!("peticiones: {}", peticiones.len());
    println!("inválidas:  {invalidas}");
    println!("ips únicas: {}", ips.len());
    println!("bytes:      {bytes}");
    println!("errores:    {errores} ({pct:.1} %)");
    println!("top 3 rutas:");
    for (ruta, n) in top.iter().take(3) {
        println!("  {n:>8}  {ruta}");
    }
    Ok(())
}
```

El archivo completo está en [`solution/main.rs`](solution/main.rs).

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

- `rutas.into_iter().collect()` convierte el mapa en un `Vec` de tuplas `(ruta, veces)`. `into_iter` **consume** el mapa (ya no se usa después); `iter` lo habría prestado.
- Un `HashMap` no se puede ordenar, un `Vec` sí. `sort_by` lo ordena en su sitio con la *closure* que compara dos elementos.
- `take(3)` se queda con los tres primeros, y `{n:>8}` alinea el número a la derecha en 8 columnas, como el `{n:>8}` del f-string de Python.

```anatomia-codigo
top.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));
top.sort_by( → ordena el `Vec` con tu propia comparación
|a, b| → dos elementos cualesquiera, dos tuplas `(ruta, veces)`
b.1.cmp(&a.1) → compara las veces de `b` con las de `a`: al revés de lo normal, así queda de **mayor a menor**
.then(a.0.cmp(b.0)) → si empatan, desempata por la ruta, en orden alfabético (de `a` a `b`)
```

`cmp` devuelve un `Ordering` (`Less`, `Equal` o `Greater`), otro `enum`. Es la misma regla que usa el script de Python, `key=lambda kv: (-kv[1], kv[0])`; sin el desempate, dos rutas con las mismas visitas podrían salir en cualquier orden, porque venían de un `HashMap`.

Ahora compara las dos salidas sin mirarlas, con `diff`:

```console
$ diff <(python3 ../../referencia/logstats.py ../accesos.log --top 3) <(cargo run -q -- ../accesos.log)
```

```anatomia
$ diff <(python3 ../../referencia/logstats.py ../accesos.log --top 3) <(cargo run -q -- ../accesos.log)
diff → compara dos archivos línea a línea; si son iguales, no escribe nada
<(python3 ../../referencia/logstats.py ../accesos.log --top 3) → ejecuta el script y le pasa su salida a `diff` como si fuera un archivo
<(cargo run -q -- ../accesos.log) → lo mismo con tu programa
```

Sin salida: son **idénticas**. Acabas de hacer, en pequeño, una prueba diferencial: el programa viejo es el oráculo del nuevo. En el 11 la harás con todas las opciones del script y con un log de un millón de líneas.

> 🐚 **Shell · `<(…)`:** es la *sustitución de procesos* de bash: ejecuta el comando de dentro y pone en su lugar el nombre de un archivo especial (algo como `/dev/fd/63`) del que se lee su salida. Así, un programa que solo acepta archivos, como `diff`, compara la salida de dos comandos sin crear archivos temporales.

## Verifica

```console
$ cd ../..
$ bash exercises/08-colecciones/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

La `Peticion` ya está definida: escribe el cuerpo de las funciones hasta que `cargo test` pase. Todas reciben `&[Peticion]`, un préstamo de un `Vec` entero (como `&str` lo es de un `String`).

```console
$ cp -r exercises/08-colecciones/retos lab/retos-08
$ cd lab/retos-08
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_total_bytes ... FAILED
test tests::reto4_bytes_por_ip ... FAILED
test tests::reto5_top_ips ... FAILED
test tests::reto3_estados_distintos ... FAILED
test tests::reto2_rutas_con_error ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

Abre `lab/retos-08/src/lib.rs`:

1. ⭐ `total_bytes`: los bytes de todas las peticiones, sin `for`.
2. ⭐ `rutas_con_error`: un `Vec` con las rutas de las peticiones con estado 400 o más, en el orden del log.
3. ⭐⭐ `estados_distintos`: los estados que aparecen, sin repetir y de menor a mayor.
4. ⭐⭐ `bytes_por_ip`: un `HashMap` con los bytes que descargó cada IP.
5. ⭐⭐⭐ `top_ips`: las `n` IP con más peticiones, con cuántas hizo cada una; si empatan, en orden alfabético.

<details>
<summary>Pistas</summary>

- **1.** La línea de los bytes del paso 4. El tipo ya lo pone la firma de la función.
- **2.** `filter` y después `map`, y `collect`. Las rutas son `&str`: `p.ruta.as_str()`.
- **3.** Un `HashSet<u16>` quita los repetidos, pero no tiene orden: pásalo a un `Vec` con `into_iter().collect()` y ordénalo con `sort()`. Otra forma, sin `HashSet`: ordenar un `Vec` con todos los estados y quitar los repetidos seguidos con `dedup()`.
- **4.** El contador del paso 6, sumando `p.bytes` en lugar de 1.
- **5.** Pasos 6 y 7, con las IP. Para quedarte con los `n` primeros de un `Vec`, `truncate(n)`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/resumen lab/retos-08 lab/accesos.log
```

O consérvalos y borra solo lo compilado con `cargo clean` dentro de cada uno.
