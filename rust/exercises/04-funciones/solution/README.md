# Soluciones · 04

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.** `if estado >= 400 { "ERROR" } else { "ok" }`, sin `;` y sin `return`: el `if` es la última expresión de la función.

**2.**
```rust
pub fn es_lectura(metodo: &str) -> bool {
    matches!(metodo, "GET" | "HEAD")
}
```
Con `match` también funciona (`"GET" | "HEAD" => true, _ => false`), pero Clippy lo marca como `match_like_matches_macro`: cuando un `match` solo devuelve `true` o `false`, la macro `matches!` dice lo mismo en una línea. La comparación distingue mayúsculas: `"get"` no es un método de lectura, y así lo pide el test.

**3.**
```rust
pub fn contar_errores(estados: &[u16]) -> usize {
    let mut n = 0;
    for &estado in estados {
        if estado >= 400 {
            n += 1;
        }
    }
    n
}
```
El `&` de `for &estado` desestructura la referencia y te da el `u16`. Sin él, `estado` sería un `&u16` y tendrías que escribir `*estado >= 400`. En el 08 lo harás en una línea: `estados.iter().filter(|&&e| e >= 400).count()`.

**4.**
```rust
pub fn digitos(n: u64) -> u32 {
    let mut n = n;
    let mut cifras = 1;
    while n >= 10 {
        n /= 10;
        cifras += 1;
    }
    cifras
}
```
Empezar en 1 resuelve el caso del 0 sin un `if`. `u64::MAX` tiene 20 cifras: el test lo comprueba para que no haya desbordamientos. Rust también trae `n.checked_ilog10()`, que da las cifras menos una (y `None` para el 0).

**5.**
```rust
pub fn por_clase(estados: &[u16]) -> (u32, u32, u32) {
    let (mut exitos, mut cliente, mut servidor) = (0, 0, 0);
    for &estado in estados {
        match estado {
            200..=299 => exitos += 1,
            400..=499 => cliente += 1,
            500..=599 => servidor += 1,
            _ => {}
        }
    }
    (exitos, cliente, servidor)
}
```
Aquí el `match` no devuelve nada útil: cada brazo es una acción. `_ => {}` es el brazo vacío, obligatorio porque el `match` debe cubrir todos los `u16`.

```console
$ cp exercises/04-funciones/solution/retos/lib.rs lab/retos-04/src/lib.rs
$ cd lab/retos-04
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto5_por_clase ... ok
test tests::reto2_es_lectura ... ok
test tests::reto1_etiqueta ... ok
test tests::reto3_contar_errores ... ok
test tests::reto4_digitos ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
