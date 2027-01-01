# Soluciones · 07

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. El del paso 5 **no compila** a propósito (E0277). La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.**
```rust
pub fn ruta(linea: &str) -> Option<String> {
    let campos: Vec<&str> = linea.split_whitespace().collect();
    let ruta = campos.get(6)?;
    Some(ruta.to_string())
}
```
`?` funciona con `Option` igual que con `Result`: con `None`, la función termina y devuelve `None`. Lo que no puedes es mezclarlos: en una función que devuelve `Option`, `?` no acepta un `Result` (para eso está `.ok()`, que lo convierte).

**2.**
```rust
pub fn estado(texto: &str) -> Result<u16, ErrorLinea> {
    texto
        .parse()
        .map_err(|_| ErrorLinea::Estado(texto.to_string()))
}
```
Aquí no hace falta el *turbofish*: el tipo de retorno (`Result<u16, …>`) ya le dice a `parse` a qué convertir.

**3.** Igual que el 2, con un `if texto == "-" { return Ok(0); }` antes.

**4.**
```rust
pub fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
    let campos: Vec<&str> = linea.split_whitespace().collect();
    if campos.len() < 10 {
        return Err(ErrorLinea::Corta(campos.len()));
    }
    let estado = estado(campos[8])?;
    if !(100..=599).contains(&estado) {
        return Err(ErrorLinea::Estado(campos[8].to_string()));
    }
    Ok(Peticion {
        ip: campos[0].to_string(),
        ruta: campos[6].to_string(),
        estado,
        bytes: bytes(campos[9])?,
    })
}
```
Compárala con el reto 5 del 06: los `match` con `return None` se han convertido en un `?` cada uno, y el error dice qué falló. La variable `estado` tapa a la función `estado` dentro de este bloque (*shadowing*, 03); funciona, aunque en un programa grande conviene no repetir nombres.

**5.**
```rust
pub fn bytes_totales(texto: &str) -> Result<u64, (usize, ErrorLinea)> {
    let mut total = 0;
    for (i, linea) in texto.lines().enumerate() {
        let p = Peticion::desde_linea(linea).map_err(|e| (i + 1, e))?;
        total += p.bytes;
    }
    Ok(total)
}
```
El error puede ser cualquier tipo, también una tupla. La *closure* de `map_err` usa `i`, una variable de fuera: las *closures* pueden leer las variables del bloque donde se escriben (08). Y `?` dentro de un `for` sale de la **función**, no solo del bucle.

```console
$ cp exercises/07-errores/solution/retos/lib.rs lab/retos-07/src/lib.rs
$ cd lab/retos-07
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_ruta ... ok
test tests::reto2_estado ... ok
test tests::reto3_bytes ... ok
test tests::reto5_bytes_totales ... ok
test tests::reto4_desde_linea ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
