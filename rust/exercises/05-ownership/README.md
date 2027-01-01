# 05 · Ownership y borrowing

> **Objetivo:** entender quién es el **dueño** de cada valor y qué pasa al asignarlo o pasarlo a una función, prestarlo para leer (`&`) o para modificar (`&mut`), leer los errores del *borrow checker* y usar vistas (`&str`) de un texto sin copiarlo, con las rutas y peticiones de un log.

**Tiempo:** 45 min · **Conceptos:** dueño, mover, `clone`, tipos `Copy`, pila y *heap*, préstamo `&`, préstamo mutable `&mut`, la regla de los préstamos, duración de un préstamo, *slices* (`&peticion[..3]`), `drop`, *lifetimes* implícitos

Es el tema que distingue a Rust de los demás lenguajes, y el que más cuesta al principio. En TS y Python, un recolector de basura (*garbage collector*) busca de vez en cuando la memoria que nadie usa y la libera. Rust no tiene: decide **al compilar** cuándo se libera cada valor, con tres reglas:

1. Cada valor tiene **un solo dueño**: la variable que lo guarda.
2. Cuando el dueño sale de su bloque (`}`), el valor se libera. Sin pausas ni recolector.
3. El dueño puede **prestar** el valor: a muchos para leer, o a uno solo para modificar.

Todos los errores de este ejercicio son el compilador haciendo cumplir esas reglas. Y todos evitan un fallo que en C o C++ llega a producción.

## Antes de empezar

```console
$ bash exercises/05-ownership/check.sh --pre
```

## Pasos

### Paso 1 — Crea el proyecto

```console
$ cargo new lab/prestamos
    Creating binary (application) `prestamos` package
note: see more `Cargo.toml` keys and their definitions at https://doc.rust-lang.org/cargo/reference/manifest.html
$ cd lab/prestamos
```

En cada paso **reemplazas** `src/main.rs` por el código que se muestra. Cada versión está en [`solution/`](solution/) como `pasoN.rs`.

### Paso 2 — Asignar es mover

```rust
fn main() {
    let ruta = String::from("/index.html");
    let copia = ruta;
    println!("{ruta} {copia}");
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
error[E0382]: borrow of moved value: `ruta`
 --> src/main.rs:4:16
  |
2 |     let ruta = String::from("/index.html");
  |         ---- move occurs because `ruta` has type `String`, which does not implement the `Copy` trait
3 |     let copia = ruta;
  |                 ---- value moved here
4 |     println!("{ruta} {copia}");
  |                ^^^^ value borrowed here after move
  |
help: consider cloning the value if the performance cost is acceptable
  |
3 |     let copia = ruta.clone();
  |                     ++++++++

For more information about this error, try `rustc --explain E0382`.
error: could not compile `prestamos` (bin "prestamos") due to 1 previous error
```

`let copia = ruta;` no copia el texto: **mueve** la propiedad. Desde esa línea el dueño es `copia`, y `ruta` ya no vale nada. El error cuenta la historia en tres marcas: dónde se creó (`move occurs because…`), dónde se movió (`value moved here`) y dónde se intentó usar después (`value borrowed here after move`).

¿Por qué mover y no copiar? Un `String` son dos partes:

| Dónde | Qué guarda | Tamaño |
|---|---|---|
| la **pila** (*stack*), en la variable | un puntero al texto, la longitud y la capacidad | 24 bytes, siempre |
| el ***heap*** | el texto en sí: `/index.html` | lo que mida el texto |

Si `let copia = ruta;` copiara solo los 24 bytes, habría **dos** variables apuntando al mismo texto, y al salir del bloque las dos intentarían liberarlo: un *double free*, un fallo clásico de C. Si copiara también el texto, cada asignación costaría memoria y tiempo sin que lo vieras. Rust no hace ninguna de las dos: mueve, y el dueño anterior queda inutilizable.

> 🔁 **Si vienes de TS o Python:** `const copia = ruta` y `copia = ruta` no copian ni mueven: crean una **segunda referencia** al mismo objeto, y el recolector lo libera cuando ya no queda ninguna. Con textos no se nota porque son inmutables, pero con listas sí: `b = a; b.append(1)` también cambia `a`. En Rust, esa situación (dos variables que pueden cambiar lo mismo) no puede darse.

### Paso 3 — `clone` y los tipos `Copy`

Haz caso al `help:` y añade dos números:

```rust
fn main() {
    let ruta = String::from("/index.html");
    let copia = ruta.clone();
    println!("{ruta} {copia}");

    let estado: u16 = 200;
    let otro = estado;
    println!("{estado} {otro}");
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.13s
     Running `target/debug/prestamos`
/index.html /index.html
200 200
```

- `clone()` copia **todo**, también lo que hay en el *heap*: ahora hay dos textos y dos dueños. Es explícito a propósito: cuando veas `.clone()` sabes que ahí se gasta memoria.
- `let otro = estado;` **no** movió nada. Los tipos pequeños que viven enteros en la pila (enteros, `f64`, `bool`, `char`, y tuplas o arrays hechos solo de ellos) son `Copy`: asignarlos los copia, porque copiarlos cuesta lo mismo que moverlos. Por eso en el 03 y el 04 nunca te topaste con esto.

### Paso 4 — Pasar a una función también mueve

```rust
fn registra(ruta: String) {
    println!("petición a {ruta}");
}

fn main() {
    let ruta = String::from("/index.html");
    registra(ruta);
    registra(ruta);
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
error[E0382]: use of moved value: `ruta`
 --> src/main.rs:8:14
  |
6 |     let ruta = String::from("/index.html");
  |         ---- move occurs because `ruta` has type `String`, which does not implement the `Copy` trait
7 |     registra(ruta);
  |              ---- value moved here
8 |     registra(ruta);
  |              ^^^^ value used here after move
  |
note: consider changing this parameter type in function `registra` to borrow instead if owning the value isn't necessary
 --> src/main.rs:1:19
  |
1 | fn registra(ruta: String) {
  |    --------       ^^^^^^ this parameter takes ownership of the value
  |    |
  |    in this function
help: consider cloning the value if the performance cost is acceptable
  |
7 |     registra(ruta.clone());
  |                  ++++++++

For more information about this error, try `rustc --explain E0382`.
error: could not compile `prestamos` (bin "prestamos") due to 1 previous error
```

Un parámetro `String` dice «dame el texto, ahora es mío»: el primer `registra` se lo queda y lo libera al terminar. El segundo ya no tiene qué recibir.

El compilador da dos salidas. `clone()` funcionaría, pero copiar el texto solo para imprimirlo es un desperdicio. La `note:` apunta a la buena: que la función **pida prestado** en lugar de quedárselo.

### Paso 5 — Prestar con `&`

```rust
fn registra(ruta: &str) {
    println!("petición a {ruta}");
}

fn main() {
    let ruta = String::from("/index.html");
    registra(&ruta);
    registra(&ruta);
    registra("/favicon.ico");
    println!("{ruta} sigue siendo de main");
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.11s
     Running `target/debug/prestamos`
petición a /index.html
petición a /index.html
petición a /favicon.ico
/index.html sigue siendo de main
```

`&ruta` es una **referencia**: un préstamo de solo lectura. La función lee el texto y lo devuelve al terminar; `main` sigue siendo el dueño. Ya conoces este tipo: es el `&str` del 03, que ahora se entiende entero: una **vista prestada** de un texto que es de otro.

¿Por qué el parámetro es `&str` y no `&String`? Porque `&str` acepta las dos cosas: un `&String` se convierte solo en `&str`, y los literales como `"/favicon.ico"` ya lo son. Es la regla del 03: los parámetros de texto suelen ser `&str`.

| La firma | La función… | Quien la llama… |
|---|---|---|
| `fn f(x: String)` | se queda con el valor (y lo libera al terminar) | ya no puede usarlo |
| `fn f(x: &str)` | lo lee prestado | lo conserva |
| `fn f(x: &mut String)` | lo modifica prestado | lo conserva, cambiado (paso 6) |

### Paso 6 — Prestar para modificar: `&mut`

Una función que arregla las rutas que llegan sin `/` al principio:

```rust
fn normaliza(ruta: &mut String) {
    if !ruta.starts_with('/') {
        ruta.insert(0, '/');
    }
}

fn main() {
    let mut ruta = String::from("index.html");
    normaliza(&mut ruta);
    println!("{ruta}");
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.11s
     Running `target/debug/prestamos`
/index.html
```

```anatomia-codigo
fn normaliza(ruta: &mut String) {
normaliza → no devuelve nada: su efecto es cambiar lo que le prestan
ruta: → el parámetro, que es una referencia y no el valor
&mut → préstamo **mutable**: la función puede modificar el valor, pero no quedárselo
String → aquí sí hace falta `String` y no `&str`: un `&str` es una vista de solo lectura y no puede crecer
```

El permiso para modificar se pide en **tres** sitios: la variable es `let mut`, el préstamo es `&mut ruta` y el parámetro es `&mut String`. Quien lee `normaliza(&mut ruta)` sabe, sin abrir la función, que `ruta` puede cambiar.

> 🔁 **Si vienes de TS o Python:** al pasar una lista o un objeto a una función, la función siempre puede modificarlo, y desde fuera no se nota. En Rust, una función solo cambia lo que recibe con `&mut`, y se ve en la llamada.

### Paso 7 — La regla: muchos lectores o un solo escritor

Guarda una referencia a la primera ruta de una lista y, mientras la tienes, añade otra:

```rust
fn main() {
    let mut rutas = vec![String::from("/index.html")];
    let primera = &rutas[0];
    rutas.push(String::from("/about"));
    println!("primera: {primera}");
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
error[E0502]: cannot borrow `rutas` as mutable because it is also borrowed as immutable
 --> src/main.rs:4:5
  |
3 |     let primera = &rutas[0];
  |                    ----- immutable borrow occurs here
4 |     rutas.push(String::from("/about"));
  |     ^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^ mutable borrow occurs here
5 |     println!("primera: {primera}");
  |                         ------- immutable borrow later used here

For more information about this error, try `rustc --explain E0502`.
error: could not compile `prestamos` (bin "prestamos") due to 1 previous error
```

Es la regla 3: mientras exista un préstamo de lectura (`primera`), nadie puede modificar `rutas` (`push` pide un `&mut`). En cada momento puede haber **muchas** referencias `&` **o una sola** `&mut`, nunca las dos a la vez.

Aquí no es una manía del compilador. Un `Vec` guarda sus elementos en un bloque del *heap* con sitio para unos cuantos. Si `push` no cabe, pide un bloque más grande, mueve todo allí y **libera el viejo**. `primera` seguiría apuntando al bloque liberado: leer memoria liberada (*use after free*) es uno de los fallos de seguridad más comunes en C y C++. Rust lo detecta antes de que el programa exista.

> 🔁 **Si vienes de TS o Python:** Python detecta algo parecido, pero **al ejecutar**: modificar un diccionario mientras lo recorres lanza `RuntimeError: dictionary changed size during iteration`. Rust lo detecta al compilar, y para cualquier tipo.

### Paso 8 — Un préstamo dura hasta su último uso

Usa `primera` **antes** de modificar la lista:

```rust
fn main() {
    let mut rutas = vec![String::from("/index.html")];
    let primera = &rutas[0];
    println!("primera: {primera}");
    rutas.push(String::from("/about"));
    println!("ahora hay {}", rutas.len());
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.12s
     Running `target/debug/prestamos`
primera: /index.html
ahora hay 2
```

Compila, aunque `primera` siga existiendo hasta la `}`. Un préstamo no dura lo que dura la variable, sino hasta el **último uso** de la referencia. Tras el `println!`, nadie vuelve a usar `primera` y el `push` ya puede modificar la lista. Muchas veces, arreglar un error del *borrow checker* es solo cambiar el orden de dos líneas.

### Paso 9 — Vistas de un texto: *slices*

Extrae el método de la primera línea de una petición HTTP:

```rust
fn metodo(peticion: &str) -> &str {
    let fin = peticion.find(' ').unwrap_or(peticion.len());
    &peticion[..fin]
}

fn main() {
    let peticion = String::from("GET /index.html HTTP/1.1");
    let m = metodo(&peticion);
    let mismo = m.as_ptr() == peticion.as_ptr();
    println!("método: {m} ({} de {} bytes)", m.len(), peticion.len());
    println!("¿apuntan al mismo sitio? {mismo}");
    println!("ruta: {}", &peticion[4..15]);
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.13s
     Running `target/debug/prestamos`
método: GET (3 de 24 bytes)
¿apuntan al mismo sitio? true
ruta: /index.html
```

```anatomia-codigo
&peticion[..fin]
& → un préstamo: el resultado es una vista, no un texto nuevo
peticion → el texto del que se toma la vista
[..fin] → el rango de **bytes**: desde el principio hasta `fin`, sin incluirlo. `[4..15]` va del byte 4 al 14, y `[4..]` hasta el final
```

- `find(' ')` busca el primer espacio y devuelve un `Option<usize>` (`None` si no hay); `unwrap_or` da un valor por defecto para ese caso: aquí, todo el texto.
- `m` **no es una copia**: es un puntero al principio de `peticion` más una longitud (3). Lo demuestra `as_ptr()`: las dos apuntan al mismo byte. Partir una línea en piezas así no reserva memoria, y es una de las razones por las que la versión en Rust de `logstats` será rápida.
- El rango es en bytes: si corta un carácter de varios bytes, el programa se detiene con un pánico (`end byte index 3 is not a char boundary; it is inside 'ñ' (bytes 2..4 of string)`).

¿Cómo sabe el compilador que el `&str` que devuelve `metodo` es un trozo de `peticion`? Porque solo recibe una referencia: lo que devuelve tiene que venir de ahí. Esa relación entre los préstamos se llama ***lifetime***, y casi siempre el compilador la deduce. El `&'static str` del 04 era un *lifetime* escrito a mano: «un texto que vive todo el programa».

> 🔁 **Si vienes de TS o Python:** `peticion.slice(0, 3)` y `peticion[:3]` crean un texto **nuevo**. En Rust, `&peticion[..3]` es una vista del original, sin copiar nada.

### Paso 10 — Un préstamo no sobrevive a su dueño

`drop` libera un valor en el acto, sin esperar a la `}`. Libera la petición antes de imprimir el método:

```rust
fn metodo(peticion: &str) -> &str {
    let fin = peticion.find(' ').unwrap_or(peticion.len());
    &peticion[..fin]
}

fn main() {
    let peticion = String::from("GET /index.html HTTP/1.1");
    let m = metodo(&peticion);
    drop(peticion);
    println!("método: {m}");
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
error[E0505]: cannot move out of `peticion` because it is borrowed
  --> src/main.rs:9:10
   |
 7 |     let peticion = String::from("GET /index.html HTTP/1.1");
   |         -------- binding `peticion` declared here
 8 |     let m = metodo(&peticion);
   |                    --------- borrow of `peticion` occurs here
 9 |     drop(peticion);
   |          ^^^^^^^^ move out of `peticion` occurs here
10 |     println!("método: {m}");
   |                        - borrow later used here
   |
help: consider cloning the value if the performance cost is acceptable
   |
 8 |     let m = metodo(&peticion.clone());
   |                             ++++++++

For more information about this error, try `rustc --explain E0505`.
error: could not compile `prestamos` (bin "prestamos") due to 1 previous error
```

El compilador sabe que `m` es un préstamo de `peticion` (el *lifetime* del paso 9), así que no deja liberar `peticion` mientras `m` se siga usando. En C, `m` sería un puntero colgante (*dangling pointer*) a memoria liberada.

> ⚠️ Esta vez el `help:` no basta: `&peticion.clone()` presta un clon **temporal**, que se libera al final de esa misma línea, y el compilador respondería con otro error (`E0716: temporary value dropped while borrowed`). Las sugerencias del compilador son un buen punto de partida, pero hay que leerlas.

### Paso 11 — Copia solo lo que guardas

Si `m` tiene que vivir más que la petición, necesita **su propio** texto:

```rust
fn metodo(peticion: &str) -> &str {
    let fin = peticion.find(' ').unwrap_or(peticion.len());
    &peticion[..fin]
}

fn main() {
    let peticion = String::from("GET /index.html HTTP/1.1");
    let m: String = metodo(&peticion).to_string();
    drop(peticion);
    println!("método: {m}");
}
```

```console
$ cargo run
   Compiling prestamos v0.1.0 (/home/ana/rust/lab/prestamos)
    Finished `dev` profile [unoptimized + debuginfo] target(s) in 0.11s
     Running `target/debug/prestamos`
método: GET
```

`to_string()` crea un `String` nuevo con el contenido de la vista: 3 bytes copiados, y ahora `m` es dueño de su texto. Es el patrón de todo el taller: **presta para leer y copia solo lo que tengas que guardar**. Al procesar un log de un millón de líneas, `logstats` en Rust mira cada línea con vistas y solo copia las rutas que cuenta. En el 06, los campos de una `struct` serán `String` por la misma razón.

| Quieres… | Escribe | Coste |
|---|---|---|
| dárselo a otro y olvidarte | `f(x)` (mover) | ninguno |
| una copia independiente | `x.clone()` o `vista.to_string()` | copiar el contenido |
| que otro lo lea | `f(&x)` | ninguno |
| que otro lo cambie | `f(&mut x)` | ninguno |

## Verifica

```console
$ cd ../..
$ bash exercises/05-ownership/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Funciones que **prestan**: reciben un texto y devuelven vistas de él, sin copiarlo. Cambia cada `todo!()` por tu código hasta que `cargo test` pase.

```console
$ cp -r exercises/05-ownership/retos lab/retos-05
$ cd lab/retos-05
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto2_sin_query ... FAILED
test tests::reto3_agrega_barra ... FAILED
test tests::reto1_version ... FAILED
test tests::reto5_partes ... FAILED
test tests::reto4_extension ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

Abre `lab/retos-05/src/lib.rs`:

1. ⭐ `version`: la versión de HTTP, la última palabra de la petición (`"HTTP/1.1"`).
2. ⭐ `sin_query`: la ruta sin lo que va después del `?` (`"/buscar?q=rust"` → `"/buscar"`).
3. ⭐⭐ `agrega_barra`: añade una `/` al final de la ruta si no la tiene, **modificándola**.
4. ⭐⭐ `extension`: la extensión del archivo pedido, si la hay (`"/img/logo.png"` → `Some("png")`; `"/v1.2/usuarios"` → `None`).
5. ⭐⭐⭐ `partes`: separa `"MÉTODO RUTA VERSIÓN"` en tres vistas; las que falten, `""`. Un test comprueba que son vistas y no copias.

<details>
<summary>Pistas</summary>

- **1.** `rsplit(' ')` parte desde el final; `.next()` da la primera pieza, en un `Option`, y `unwrap_or("")` la saca.
- **2.** Lo mismo con `split('?')`: la primera pieza siempre existe.
- **3.** `ends_with('/')` y `push('/')`. Como el parámetro es `&mut String`, no devuelves nada.
- **4.** Quédate primero con lo que va después de la última `/`, y busca el punto solo ahí. `rsplit_once('.')` devuelve un `Option<(&str, &str)>`. Para sacar el valor de un `Option` o devolver `None` en el acto, añade `?` detrás: lo verás a fondo en el 07.
- **5.** `split_whitespace()` da las palabras una a una: guárdalo en una variable `mut` y llama a `.next()` tres veces.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/prestamos lab/retos-05
```

O consérvalos y borra solo lo compilado con `cargo clean` dentro de cada uno.
