# Soluciones · 11

[`paso4/src/`](paso4/src/) es el `src/` de `lab/logstats` tras el paso 4 (la expresión regular de Python, todavía con `read_to_string`), y [`src/`](src/) el final, que lee por partes; [`Cargo.toml`](Cargo.toml) lleva `clap` y `regex`. La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.**
```rust
pub fn promedio(xs: &[u64]) -> f64 {
    if xs.is_empty() {
        0.0
    } else {
        xs.iter().sum::<u64>() as f64 / xs.len() as f64
    }
}
```
Sin el `if`, la lista vacía da `NaN` (0 / 0), el mismo error del 08.

**2.**
```rust
pub fn div_python(a: i64, b: i64) -> i64 {
    let q = a / b;
    if a % b != 0 && (a < 0) != (b < 0) {
        q - 1
    } else {
        q
    }
}
```
`-7 / 2` es `-3` en Rust (se trunca hacia el cero, como en C, Java o JavaScript con `Math.trunc`), y `-7 // 2` es `-4` en Python (hacia abajo). `(a < 0) != (b < 0)` es «tienen signos distintos».

**3.**
```rust
pub fn mod_python(a: i64, b: i64) -> i64 {
    a - b * div_python(a, b)
}
```
Python garantiza `a == b * (a // b) + a % b`; despejando sale el resto. `rem_euclid` da siempre un resto positivo: coincide con Python si `b > 0`, pero `7.rem_euclid(-2)` es `1` y `7 % -2` en Python es `-1`.

**4.**
```rust
pub fn cortar(s: &str, n: usize) -> &str {
    match s.char_indices().nth(n) {
        Some((i, _)) => &s[..i],
        None => s,
    }
}
```
Los índices de un `&str` son **bytes**: `ñ` ocupa dos. `&"/año"[..3]` cae en mitad de la `ñ` y da un pánico. Devolver `&str` (una vista del original) evita copiar el texto.

**5.**
```rust
pub fn int_python(s: &str) -> Option<i64> {
    let s = s.trim();
    let cuerpo = s.strip_prefix(['+', '-']).unwrap_or(s);
    // "" da un solo grupo vacío, así que también se rechaza
    let cifras_ok = |grupo: &str| !grupo.is_empty() && grupo.chars().all(|c| c.is_ascii_digit());
    if !cuerpo.split('_').all(cifras_ok) {
        return None;
    }
    s.replace('_', "").parse().ok()
}
```
`split('_')` hace casi todo el trabajo: `1__0`, `_1` y `1_` producen un trozo vacío. Quedan dos diferencias conocidas, escritas en la firma y en las pruebas: los números que no caben en un `i64` (Python no tiene límite) y las cifras que no son ASCII (`int("٣")` es 3 en Python).

```console
$ cp exercises/11-migracion/solution/retos/lib.rs lab/retos-11/src/lib.rs
$ cd lab/retos-11
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_promedio ... ok
test tests::reto2_div_python ... ok
test tests::reto3_mod_python ... ok
test tests::reto4_cortar ... ok
test tests::reto5_int_python ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
