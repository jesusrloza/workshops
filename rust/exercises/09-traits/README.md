# 09 · Traits y genéricos

> **Objetivo:** enseñar a tus tipos a cumplir los contratos de la biblioteca estándar (`Display`, `Error`, `From`), entender por fin qué hace `?` con los errores y escribir funciones **genéricas** que sirven para cualquier tipo que cumpla unas condiciones. Al final, el programa del 08 queda más corto y sigue dando la misma salida que Python.

**Tiempo:** 50 min · **Conceptos:** traits, `impl Trait for Tipo`, `Display` y `write!`, `Error`, `#[derive(Debug)]`, `?` y `From`, `Box<dyn Error>`, genéricos (`<T>`) y sus condiciones (`T: Eq + Hash`), `impl Iterator<Item = T>`, `print!` con un tipo propio

En el 07 dejaste dos promesas: los errores se describían con un método propio, `descripcion()`, hasta que llegara `Display`, y `Box<dyn Error>` «funcionaba» sin saber por qué. Las dos cosas son **traits**: contratos que un tipo cumple para que el resto del lenguaje sepa qué hacer con él.

## Antes de empezar

```console
$ bash exercises/09-traits/check.sh --pre
```

## Pasos

### Paso 1 — El proyecto y dos logs

Este ejercicio parte del final del 08. Crea el proyecto, copia la solución del 08 y prepara dos logs: el de mil líneas y uno pequeño con **dos líneas malas** al final, para ver los errores.

```console
$ cargo new lab/informe
    Creating binary (application) `informe` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ cp exercises/08-colecciones/solution/main.rs lab/informe/src/main.rs
$ python3 referencia/genera-log.py 1000 > lab/accesos.log
$ head -n 3 lab/accesos.log > lab/mixto.log
$ echo 'basura' >> lab/mixto.log
$ echo '10.0.0.1 - - [15/Dec/2026:10:00:00 +0000] "GET / HTTP/1.1" 2OO 512' >> lab/mixto.log
$ cd lab/informe
$ cargo run -q -- ../mixto.log
línea 4: faltan campos (tiene 1 de 10)
línea 5: el estado no es un número: 2OO
peticiones: 3
inválidas:  2
ips únicas: 3
bytes:      102830
errores:    1 (33.3 %)
top 3 rutas:
         2  /static/app.js
         1  /
```

La línea 5 tiene `2OO` con dos letras O en lugar de ceros: diez campos, pero el estado no es un número. Las dos primeras líneas de la salida van a `stderr` (07).

Cada versión completa de `src/main.rs` está en [`solution/`](solution/) como `pasoN.rs`.

### Paso 2 — `{e}`: el error pide un contrato

`descripcion()` funciona, pero obliga a recordar llamarla. Lo natural sería escribir el error directamente en el texto, como cualquier número. Cambia la línea del `eprintln!` por esta:

```rust
                eprintln!("línea {}: {e}", i + 1);
```

```console
$ cargo run -q -- ../mixto.log
error[E0277]: `ErrorLinea` doesn't implement `std::fmt::Display`
  --> src/main.rs:59:38
   |
59 |                 eprintln!("línea {}: {e}", i + 1);
   |                                      ^^^ `ErrorLinea` cannot be formatted with the default formatter
   |
help: the trait `std::fmt::Display` is not implemented for `ErrorLinea`
  --> src/main.rs:13:1
   |
13 | enum ErrorLinea {
   | ^^^^^^^^^^^^^^^
   = note: in format strings you may be able to use `{:?}` (or `{:#?}` for pretty-print) instead
   = note: this error originates in the macro `$crate::format_args_nl` which comes from the expansion of the macro `eprintln` (in Nightly builds, run with -Z macro-backtrace for more info)

For more information about this error, try `rustc --explain E0277`.
error: could not compile `informe` (bin "informe") due to 1 previous error
```

`{}` no sabe mostrar cualquier cosa: solo los tipos que implementan el **trait** `Display`. Un trait es un contrato con nombre: «quien lo cumpla tiene estos métodos». `u16`, `String` y `&str` cumplen `Display`; tu `ErrorLinea`, todavía no.

### Paso 3 — `impl Display`: el error sabe mostrarse

Cambia el bloque `impl ErrorLinea { … }` entero (el de `descripcion`) por este, y añade `use std::fmt;` junto a los otros `use`:

```rust
impl fmt::Display for ErrorLinea {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            ErrorLinea::Corta(n) => write!(f, "faltan campos (tiene {n} de 10)"),
            ErrorLinea::Estado(texto) => write!(f, "el estado no es un número: {texto}"),
            ErrorLinea::Bytes(texto) => write!(f, "los bytes no son un número: {texto}"),
        }
    }
}
```

```console
$ cargo run -q -- ../mixto.log
línea 4: faltan campos (tiene 1 de 10)
línea 5: el estado no es un número: 2OO
peticiones: 3
inválidas:  2
ips únicas: 3
bytes:      102830
errores:    1 (33.3 %)
top 3 rutas:
         2  /static/app.js
         1  /
```

La misma salida, sin `descripcion`. Ahora `ErrorLinea` vale en cualquier `{}`: en `println!`, en `format!` y con `.to_string()`, que viene gratis con `Display`.

```anatomia-codigo
impl fmt::Display for ErrorLinea {
impl → «aquí cumplo un contrato»
fmt::Display → el trait: saber mostrarse con `{}`
for ErrorLinea → el tipo que lo cumple
```

```anatomia-codigo
fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
fn fmt → el único método que exige `Display`; el nombre y la firma los pone el trait, no tú
f: &mut fmt::Formatter → el destino del texto (la terminal, un `String`…); `write!` escribe en él
-> fmt::Result → `Ok(())` si se pudo escribir; cada `write!` ya devuelve uno
```

- `write!(f, …)` es el `format!` de siempre, pero escribe en `f` en lugar de crear un `String`.
- Los `impl` de un trait se escriben **aparte** del tipo: `impl Peticion` tiene los métodos propios; `impl fmt::Display for ErrorLinea`, los del contrato. Un tipo puede cumplir muchos traits, cada uno en su bloque.

> 🔁 **Si vienes de TS o Python:** `Display` es el `toString()` de TS y el `__str__` de Python. La diferencia es que en Rust es un contrato explícito: si un tipo no lo implementa, `{}` no compila, en lugar de mostrar `[object Object]`.

### Paso 4 — `?` con tu error: otro contrato

Ahora prueba algo que parece que debería funcionar: usar `?` con un `ErrorLinea` dentro de `main`. Añade esta línea justo después de leer el archivo, antes de `let mut peticiones` (es solo para ver qué pasa; la quitarás al final del paso 5):

```rust
    Peticion::desde_linea("basura")?;
```

```console
$ cargo run -q -- ../mixto.log
error[E0277]: `?` couldn't convert the error: `ErrorLinea: std::error::Error` is not satisfied
  --> src/main.rs:54:36
   |
51 | fn main() -> Result<(), Box<dyn Error>> {
   |              -------------------------- required `ErrorLinea: std::error::Error` because of this
...
54 |     Peticion::desde_linea("basura")?;
   |     -------------------------------^ the trait `std::error::Error` is not implemented for `ErrorLinea`
   |     |
   |     this has type `Result<_, ErrorLinea>`
   |
note: `ErrorLinea` needs to implement `std::error::Error`
  --> src/main.rs:14:1
   |
14 | enum ErrorLinea {
   | ^^^^^^^^^^^^^^^
   = note: the question mark operation (`?`) implicitly performs a conversion on the error value using the `From` trait
   = note: required for `Box<dyn std::error::Error>` to implement `From<ErrorLinea>`

For more information about this error, try `rustc --explain E0277`.
error: could not compile `informe` (bin "informe") due to 1 previous error
```

Las dos `note:` del final cuentan lo que hace `?` por dentro, y que en el 07 quedó en el aire:

1. Si el `Result` es `Err(e)`, `?` no devuelve `e` tal cual: devuelve `Err(From::from(e))`, es decir, lo **convierte** al tipo de error de la función.
2. `From` es otro trait: «sé construirme a partir de X». La biblioteca estándar trae `From` hacia `Box<dyn Error>` desde **cualquier tipo que implemente `Error`**, y también desde `&str` (por eso funcionaba `ok_or("falta el archivo del log")?` desde el 07).

`ErrorLinea` no implementa `Error`, así que no hay conversión.

### Paso 5 — `derive` e `impl Error`

Añade `#[derive(Debug)]` encima del `enum ErrorLinea`, y este bloque después del `impl fmt::Display for ErrorLinea`:

```rust
impl Error for ErrorLinea {}
```

```console
$ cargo run -q -- ../mixto.log
Error: Corta(1)
```

Compila, y `main` termina en esa línea con el error. Fíjate en cómo se muestra: `Corta(1)` y no «faltan campos…». Cuando `main` devuelve un `Err`, Rust lo escribe con `{:?}` (`Debug`), no con `{}`. Por eso, en el 07, los errores de `main` se convertían antes en texto con `format!`.

- `impl Error for ErrorLinea {}` va **vacío**: todos los métodos de `Error` tienen un cuerpo por defecto. Lo que sí pide es que el tipo ya cumpla `Debug` y `Display`: sin el `derive`, el compilador te lo diría con otro E0277.
- `#[derive(Debug)]` le pide al compilador que **escriba él** la implementación de un trait que se puede deducir de los campos. Ya lo usabas desde el 06 para `assert_eq!` y `{:?}`.
- `Box<dyn Error>` se lee: «una caja con **cualquier** tipo que implemente `Error`». `dyn` dice que el tipo concreto se sabe en tiempo de ejecución (un `ErrorLinea`, un `ParseIntError`, un error de `fs`…), y la `Box` lo guarda en el *heap*, porque cada uno ocupa un tamaño distinto.

Los traits que se pueden derivar:

| `#[derive(…)]` | Qué te da | Lo has usado en |
|---|---|---|
| `Debug` | `{:?}` y `{:#?}` | `assert_eq!`, el `Error: Corta(1)` de este paso |
| `Clone` | `.clone()` | 05 |
| `Copy` | copia en lugar de mover (solo tipos pequeños, sin `String` ni `Vec`) | los enteros del 05 |
| `PartialEq`, `Eq` | `==` y `!=` | `assert_eq!` del 06 |
| `PartialOrd`, `Ord` | `<`, `>` y `sort()` | |
| `Hash` | servir de clave en un `HashMap` o un `HashSet` | 08 |
| `Default` | `Tipo::default()`, con cada campo a cero o vacío | |

`Display` no se puede derivar: cómo se muestra algo a una persona lo decides tú.

> 🔁 **Si vienes de TS o Python:** `Box<dyn Error>` es como tipar en TS una función que puede lanzar «cualquier `Error`», o un `except Exception as e` en Python. La diferencia es que aquí está en la firma, y `?` hace la conversión sin que la escribas.

Ahora **quita la línea de `"basura"`** que añadiste en el paso 4: ya cumplió su función.

### Paso 6 — Un tipo propio que se muestra entero

El `main` del 08 calcula y muestra todo a la vez. Sepáralo: una función `resumir` que calcula y devuelve un `Resumen`, y un `Display` para el `Resumen`. Cambia **todo lo que hay después del `impl Peticion { … }`**, `main` incluido, por esto:

```rust
struct Resumen {
    peticiones: usize,
    invalidas: usize,
    ips: usize,
    bytes: u64,
    errores: usize,
    n_top: usize,
    top: Vec<(String, usize)>,
}

impl fmt::Display for Resumen {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        let pct = if self.peticiones == 0 {
            0.0
        } else {
            self.errores as f64 * 100.0 / self.peticiones as f64
        };
        writeln!(f, "peticiones: {}", self.peticiones)?;
        writeln!(f, "inválidas:  {}", self.invalidas)?;
        writeln!(f, "ips únicas: {}", self.ips)?;
        writeln!(f, "bytes:      {}", self.bytes)?;
        writeln!(f, "errores:    {} ({pct:.1} %)", self.errores)?;
        writeln!(f, "top {} rutas:", self.n_top)?;
        for (ruta, n) in &self.top {
            writeln!(f, "  {n:>8}  {ruta}")?;
        }
        Ok(())
    }
}

fn resumir(texto: &str, n_top: usize) -> Resumen {
    let mut peticiones: Vec<Peticion> = Vec::new();
    let mut invalidas = 0;
    for (i, linea) in texto.lines().enumerate() {
        match Peticion::desde_linea(linea) {
            Ok(p) => peticiones.push(p),
            Err(e) => {
                eprintln!("línea {}: {e}", i + 1);
                invalidas += 1;
            }
        }
    }
    let ips: HashSet<&str> = peticiones.iter().map(|p| p.ip.as_str()).collect();
    let mut rutas: HashMap<&str, usize> = HashMap::new();
    for p in &peticiones {
        *rutas.entry(p.ruta.as_str()).or_insert(0) += 1;
    }
    let mut top: Vec<(&str, usize)> = rutas.into_iter().collect();
    top.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));
    top.truncate(n_top);
    Resumen {
        peticiones: peticiones.len(),
        invalidas,
        ips: ips.len(),
        bytes: peticiones.iter().map(|p| p.bytes).sum(),
        errores: peticiones.iter().filter(|p| p.estado >= 400).count(),
        n_top,
        top: top.into_iter().map(|(r, n)| (r.to_string(), n)).collect(),
    }
}

fn main() -> Result<(), Box<dyn Error>> {
    let archivo = env::args().nth(1).ok_or("falta el archivo del log")?;
    let texto = fs::read_to_string(&archivo).map_err(|e| format!("{archivo}: {e}"))?;
    let resumen = resumir(&texto, 3);
    print!("{resumen}");
    Ok(())
}
```

```console
$ diff <(python3 ../../referencia/logstats.py ../accesos.log --top 3) <(cargo run -q -- ../accesos.log)
$ diff <(python3 ../../referencia/logstats.py /dev/null --top 3) <(cargo run -q -- /dev/null)
```

Sin salida en los dos: idénticas. `/dev/null` es un archivo que siempre está vacío, y con él aparece un caso que el 08 resolvía mal: sin peticiones, `0 * 100.0 / 0` da `NaN` en Rust (Python, en cambio, tiene su propio `if`). El `if` de `pct` lo arregla.

- `writeln!(f, …)?` escribe una línea y, si fallara, devuelve el error en el acto: `?` funciona igual en cualquier función que devuelva un `Result`.
- `main` usa `print!` y no `println!`: cada línea del resumen ya lleva su salto.
- Las rutas del `top` se copian a `String` con `to_string()`: así el `Resumen` es dueño de sus datos y no depende de que `texto` siga vivo (05). Son solo tres.

### Paso 7 — Una función para cualquier tipo

Contar cuántas veces aparece cada cosa (rutas, IP, estados) es siempre el mismo código. Sácalo a una función que sirva para **cualquier tipo**. Añádela antes de `resumir`:

```rust
fn contar<T>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
    let mut cuenta = HashMap::new();
    for e in elementos {
        *cuenta.entry(e).or_insert(0) += 1;
    }
    cuenta
}
```

Y en `resumir`, cambia la declaración de `rutas` y su `for` por:

```rust
    let rutas = contar(peticiones.iter().map(|p| p.ruta.as_str()));
```

```console
$ cargo run -q -- ../accesos.log
error[E0277]: the trait bound `T: Eq` is not satisfied
    --> src/main.rs:87:17
     |
  87 |         *cuenta.entry(e).or_insert(0) += 1;
     |                 ^^^^^ - `T` doesn't satisfy the trait bound
     |                 |
     |                 the trait `Eq` is not implemented for `T`
     |
note: required by a bound in `HashMap::<K, V, S, A>::entry`
    --> /home/ana/.rustup/toolchains/stable-x86_64-unknown-linux-gnu/lib/rustlib/src/rust/library/std/src/collections/hash/map.rs:891:8
     |
 889 | impl<K, V, S, A> HashMap<K, V, S, A>
 890 | where
 891 |     K: Eq + Hash,
     |        ^^ required by this bound in `HashMap::<K, V, S, A>::entry`
...
1012 |     pub fn entry(&mut self, key: K) -> Entry<'_, K, V, A> {
     |
help: consider restricting type parameter `T` with trait `Eq`
     |
  84 | fn contar<T: std::cmp::Eq>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
     |            ++++++++++++++

error[E0277]: the trait bound `T: Hash` is not satisfied
    --> src/main.rs:87:17
     |
  87 |         *cuenta.entry(e).or_insert(0) += 1;
     |                 ^^^^^ - `T` doesn't satisfy the trait bound
     |                 |
     |                 the trait `Hash` is not implemented for `T`
     |
note: required by a bound in `HashMap::<K, V, S, A>::entry`
    --> /home/ana/.rustup/toolchains/stable-x86_64-unknown-linux-gnu/lib/rustlib/src/rust/library/std/src/collections/hash/map.rs:891:13
     |
 889 | impl<K, V, S, A> HashMap<K, V, S, A>
 890 | where
 891 |     K: Eq + Hash,
     |             ^^^^ required by this bound in `HashMap::<K, V, S, A>::entry`
...
1012 |     pub fn entry(&mut self, key: K) -> Entry<'_, K, V, A> {
     |
help: consider restricting type parameter `T` with trait `Hash`
     |
  84 | fn contar<T: std::hash::Hash>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
     |            +++++++++++++++++

For more information about this error, try `rustc --explain E0277`.
error: could not compile `informe` (bin "informe") due to 2 previous errors
```

`<T>` dice «un tipo cualquiera». Pero un `HashMap` no admite **cualquier** clave: la línea `K: Eq + Hash` de la biblioteca estándar pide que se pueda comparar (`Eq`) y resumir en un número para repartirla en el mapa (`Hash`). Tu `T` no promete ninguna de las dos cosas, y Rust no compila «por si acaso funciona». Los dos `help:` dicen qué añadir.

### Paso 8 — Condiciones en los genéricos

Añade `use std::hash::Hash;` arriba y pon las condiciones en `contar`. De paso, haz lo mismo con el orden del top: una función `mas_frecuentes` para cualquier tipo que se pueda ordenar (`Ord`):

```rust
fn contar<T: Eq + Hash>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
    let mut cuenta = HashMap::new();
    for e in elementos {
        *cuenta.entry(e).or_insert(0) += 1;
    }
    cuenta
}

fn mas_frecuentes<T: Ord>(cuenta: HashMap<T, usize>, n: usize) -> Vec<(T, usize)> {
    let mut lista: Vec<(T, usize)> = cuenta.into_iter().collect();
    lista.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(&b.0)));
    lista.truncate(n);
    lista
}
```

En `resumir`, las tres líneas de `top` quedan en una:

```rust
    let rutas = contar(peticiones.iter().map(|p| p.ruta.as_str()));
    let top = mas_frecuentes(rutas, n_top);
```

El archivo completo está en [`solution/main.rs`](solution/main.rs).

```console
$ cargo run -q -- ../mixto.log
línea 4: faltan campos (tiene 1 de 10)
línea 5: el estado no es un número: 2OO
peticiones: 3
inválidas:  2
ips únicas: 3
bytes:      102830
errores:    1 (33.3 %)
top 3 rutas:
         2  /static/app.js
         1  /
$ diff <(python3 ../../referencia/logstats.py ../accesos.log --top 3) <(cargo run -q -- ../accesos.log)
```

```anatomia-codigo
fn contar<T: Eq + Hash>(elementos: impl Iterator<Item = T>) -> HashMap<T, usize> {
<T: Eq + Hash> → un tipo cualquiera, `T`, con condiciones: que cumpla `Eq` y `Hash`, lo que pide una clave de `HashMap`
elementos: impl Iterator<Item = T> → cualquier iterador que dé valores de tipo `T`: el `map` de las rutas, uno de IP…
HashMap<T, usize> → lo que devuelve: cada valor distinto y cuántas veces apareció
```

- Con `T: Eq + Hash` sirve para rutas (`&str`), estados (`u16`) o IP; con un tipo que no cumpla las condiciones, el error sale **donde llamas** a `contar`, no dentro.
- `impl Iterator<Item = T>` es una forma corta de escribir otro genérico: «algún tipo que sea un iterador de `T`». Cada cadena de `iter().map(…)` tiene un tipo larguísimo que nadie escribe; así no hace falta.
- En `mas_frecuentes`, el desempate es `a.0.cmp(&b.0)`, con `&`: `cmp` recibe una referencia, y con un `T` cualquiera hay que dársela tú (con `&str` el 08 se ahorraba el `&`).
- Los genéricos **no cuestan nada** al ejecutar: el compilador escribe una copia de `contar` para cada tipo con el que la llamas (*monomorfización*), tan rápida como si la hubieras escrito a mano para ese tipo.

> 🔁 **Si vienes de TS o Python:** `<T>` es el mismo genérico de TS, y `T: Eq + Hash` es `T extends …` con dos interfaces. Los traits se parecen a las `interface` de TS y a los `Protocol` de Python, con una diferencia: en TS y en Python basta con **tener** los métodos (tipado estructural); en Rust hay que **declararlo** con `impl Trait for Tipo`. A cambio, puedes implementar tus traits para tipos que no escribiste tú, como `Vec` (lo harás en el reto 5).

## Verifica

```console
$ cd ../..
$ bash exercises/09-traits/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Los tipos y las firmas ya están escritos: cambia cada `todo!()` por tu código hasta que `cargo test` pase.

```console
$ cp -r exercises/09-traits/retos lab/retos-09
$ cd lab/retos-09
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_display_metodo ... FAILED
test tests::reto2_from_clase ... FAILED
test tests::reto3_bytes_de ... FAILED
test tests::reto4_primero_repetido ... FAILED
test tests::reto5_pesa ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

Abre `lab/retos-09/src/lib.rs`:

1. ⭐ `Display` para `Metodo` (el `enum` del 06): `Get` se muestra como `GET`, y `Otro` con su texto.
2. ⭐ `From<u16>` para `Clase`: lo mismo que `Clase::desde` del 06, pero con el trait estándar. Gratis te llega `into()`: `let c: Clase = 404.into();`.
3. ⭐⭐ `bytes_de`: los bytes de una línea (el campo 10) como `Result<u64, Box<dyn Error>>`, sin un solo `match` ni `map_err`.
4. ⭐⭐ `primero_repetido`: el primer elemento que ya había salido antes, para listas de **cualquier** tipo que quepa en un `HashSet`.
5. ⭐⭐⭐ El trait `Pesa`, ya declarado: escribe el método por defecto `kib`, impleméntalo para `Peticion` y para `Vec<Peticion>`, y escribe `el_mas_pesado`, que sirve para listas de cualquiera de los dos.

<details>
<summary>Pistas</summary>

- **1.** Como el `Display` de `ErrorLinea` del paso 3: un `match` y un `write!` por brazo.
- **2.** El método se llama `from` y devuelve `Clase`. Copia el `match` del 06.
- **3.** `split_whitespace().nth(9)` da un `Option`; `ok_or("faltan campos")?` lo convierte en error. `parse::<u64>()?` hace el resto: `ParseIntError` implementa `Error`, y `?` lo mete en la `Box`.
- **4.** Un `HashSet` con los que ya viste. `insert` devuelve `false` si el valor ya estaba. `find` con una *closure* que llama a `insert` lo hace en una línea.
- **5.** Dentro de un método por defecto puedes llamar a los otros métodos del trait: `self.bytes()`. Para el más pesado, busca en la tabla de iteradores del 08 o en la documentación de `max_by_key` (`rustup doc --std`).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/informe lab/retos-09 lab/accesos.log lab/mixto.log
```

O consérvalos y borra solo lo compilado con `cargo clean` dentro de cada uno.
