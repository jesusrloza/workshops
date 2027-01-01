# Soluciones · 03

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.** `bytes as f64 / 1024.0`. Si escribes `bytes / 1024` (dos enteros), el resultado es entero y además de tipo `u64`, que no es el `f64` que pide la función: no compila.

**2.** `estado >= 400`. No hace falta `if … { true } else { false }`: Clippy lo marca como `needless_bool`.

**3.** `a.checked_add(b)`, que ya devuelve `Option<u32>`.

**4.** `ruta.chars().count()`.

**5.**
```rust
pub fn porcentaje(errores: u32, total: u32) -> f64 {
    if total == 0 {
        return 0.0;
    }
    let p = errores as f64 * 100.0 / total as f64;
    (p * 10.0).round() / 10.0
}
```
Sin la comprobación, `0.0 / 0.0` da `NaN` («no es un número»): no hay pánico con decimales, igual que en JavaScript. La última línea no lleva `;` porque es el valor que devuelve la función.

```console
$ cp exercises/03-variables-tipos/solution/retos/lib.rs lab/retos-03/src/lib.rs
$ cd lab/retos-03
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_kib ... ok
test tests::reto2_es_error ... ok
test tests::reto3_suma_segura ... ok
test tests::reto5_porcentaje ... ok
test tests::reto4_caracteres ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
La segunda línea `test result` son los *doc tests*: los ejemplos de código dentro de los comentarios `///`, que `cargo test` también ejecuta. Aquí no hay ninguno; los verás en el 10.
