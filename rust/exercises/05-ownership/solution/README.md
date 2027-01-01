# Soluciones · 05

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.** `peticion.rsplit(' ').next().unwrap_or("")`. `rsplit` da las piezas desde el final, así que la primera es la última palabra. Si no hay espacios, la única pieza es todo el texto: `"GET"` daría `"GET"`.

**2.** `ruta.split('?').next().unwrap_or(ruta)`. `split` siempre da al menos una pieza (aunque no haya `?`), así que el `unwrap_or` nunca se usa; hace falta porque `next()` devuelve un `Option` y el compilador no puede saberlo.

**3.**
```rust
pub fn agrega_barra(ruta: &mut String) {
    if !ruta.ends_with('/') {
        ruta.push('/');
    }
}
```
El test la llama dos veces para comprobar que la segunda no añade otra barra.

**4.**
```rust
pub fn extension(ruta: &str) -> Option<&str> {
    let archivo = ruta.rsplit('/').next().unwrap_or(ruta);
    let (_, ext) = archivo.rsplit_once('.')?;
    Some(ext)
}
```
Sin la primera línea, `"/v1.2/usuarios"` daría `Some("2/usuarios")`: el punto está en una carpeta, no en el archivo. El `?` saca la tupla del `Option`, o devuelve `None` en el acto si no hay punto. El `_` descarta la parte de antes del punto.

**5.**
```rust
pub fn partes(peticion: &str) -> (&str, &str, &str) {
    let mut piezas = peticion.split_whitespace();
    let metodo = piezas.next().unwrap_or("");
    let ruta = piezas.next().unwrap_or("");
    let version = piezas.next().unwrap_or("");
    (metodo, ruta, version)
}
```
`piezas` es un **iterador**: cada `next()` avanza una palabra, por eso es `mut`. Las tres vistas apuntan a `peticion`, y el test lo comprueba con `as_ptr()`.

```console
$ cp exercises/05-ownership/solution/retos/lib.rs lab/retos-05/src/lib.rs
$ cd lab/retos-05
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_version ... ok
test tests::reto2_sin_query ... ok
test tests::reto5_partes ... ok
test tests::reto3_agrega_barra ... ok
test tests::reto4_extension ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
