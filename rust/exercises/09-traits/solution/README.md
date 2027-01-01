# Soluciones · 09

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. Los de los pasos 2, 4 y 7 **no compilan** a propósito (E0277), y el del 5 termina con `Error: Corta(1)`. La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.**
```rust
impl fmt::Display for Metodo {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Metodo::Get => write!(f, "GET"),
            Metodo::Post => write!(f, "POST"),
            Metodo::Head => write!(f, "HEAD"),
            Metodo::Otro(texto) => write!(f, "{texto}"),
        }
    }
}
```
`to_string()` y `format!("[{}]", …)` funcionan solos en cuanto existe el `Display`.

**2.** El `match` de `Clase::desde` del 06, dentro de `fn from(estado: u16) -> Clase`. Implementar `From<u16> for Clase` te da también `Into<Clase> for u16`: la biblioteca estándar lo deduce. Por eso se implementa siempre `From` y nunca `Into`.

**3.**
```rust
pub fn bytes_de(linea: &str) -> Result<u64, Box<dyn Error>> {
    let campo = linea.split_whitespace().nth(9).ok_or("faltan campos")?;
    Ok(campo.parse::<u64>()?)
}
```
Dos `?`, dos conversiones distintas con `From`: de `&str` a `Box<dyn Error>` y de `ParseIntError` a `Box<dyn Error>`. El `Ok(…?)` parece redundante, pero hace falta: sin el `?`, el error sería un `ParseIntError` y la función promete un `Box<dyn Error>`.

**4.**
```rust
pub fn primero_repetido<T: Eq + Hash>(elementos: &[T]) -> Option<&T> {
    let mut vistos = HashSet::new();
    elementos.iter().find(|e| !vistos.insert(*e))
}
```
El conjunto guarda referencias (`&T`), no copias: por eso no hace falta pedir `Clone`. Una *closure* puede cambiar variables de fuera (`vistos`), y `find` lo admite. Con un `for` y un `if !vistos.insert(e) { return Some(e); }` también vale.

**5.**
```rust
pub trait Pesa {
    fn bytes(&self) -> u64;
    fn kib(&self) -> u64 {
        self.bytes() / 1024
    }
}

impl Pesa for Peticion {
    fn bytes(&self) -> u64 {
        self.bytes
    }
}

impl Pesa for Vec<Peticion> {
    fn bytes(&self) -> u64 {
        self.iter().map(|p| p.bytes).sum()
    }
}

pub fn el_mas_pesado<T: Pesa>(cosas: &[T]) -> Option<&T> {
    cosas.iter().max_by_key(|c| c.bytes())
}
```
`self.bytes` (sin paréntesis) es el campo; `self.bytes()`, el método del trait: pueden llamarse igual. `Vec` no es tuyo, pero el trait sí, y eso basta para implementarlo (lo que Rust no deja es implementar un trait **ajeno** para un tipo **ajeno**, como `Display` para `Vec`). `max_by_key` devuelve `None` con la lista vacía, y con un empate, el último de los empatados.

```console
$ cp exercises/09-traits/solution/retos/lib.rs lab/retos-09/src/lib.rs
$ cd lab/retos-09
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_display_metodo ... ok
test tests::reto2_from_clase ... ok
test tests::reto4_primero_repetido ... ok
test tests::reto3_bytes_de ... ok
test tests::reto5_pesa ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
