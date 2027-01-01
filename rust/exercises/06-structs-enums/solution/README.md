# Soluciones · 06

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.**
```rust
pub fn desde(texto: &str) -> Metodo {
    match texto {
        "GET" => Metodo::Get,
        "POST" => Metodo::Post,
        "HEAD" => Metodo::Head,
        otro => Metodo::Otro(otro.to_string()),
    }
}
```
`Metodo::Otro` guarda un `String`, no un `&str`: el `enum` es dueño de lo que lleva, como la `struct` del paso 2.

**2.** El `match` del paso 6, con `otro => Clase::Otra(otro)` al final.

**3.** `matches!(self, Clase::ErrorCliente | Clase::ErrorServidor)`. Con `match` serían tres brazos y un `_ => false`. Aquí el `_` sí tiene sentido: cualquier variante nueva **no** es un error, salvo que alguien decida lo contrario.

**4.** `matches!(self.metodo, Metodo::Get | Metodo::Head)`. `matches!` no mueve el valor que compara: solo lo mira.

**5.**
```rust
pub fn desde_linea(linea: &str) -> Option<Peticion> {
    let campos: Vec<&str> = linea.split_whitespace().collect();
    if campos.len() < 10 {
        return None;
    }
    let estado = match campos[8].parse() {
        Ok(n) => n,
        Err(_) => return None,
    };
    let bytes = match campos[9] {
        "-" => 0,
        texto => match texto.parse() {
            Ok(n) => n,
            Err(_) => return None,
        },
    };
    Some(Peticion {
        ip: campos[0].to_string(),
        metodo: Metodo::desde(campos[5].trim_start_matches('"')),
        ruta: campos[6].to_string(),
        estado,
        bytes,
    })
}
```
`parse()` no sabe a qué tipo convertir hasta que el compilador ve dónde acaba el valor: en los campos `estado: u16` y `bytes: u64` de la `struct`. Los `match` sobre `Result` con `return None` funcionan, pero son largos; en el 07 el operador `?` los deja en una línea cada uno.

```console
$ cp exercises/06-structs-enums/solution/retos/lib.rs lab/retos-06/src/lib.rs
$ cd lab/retos-06
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_metodo ... ok
test tests::reto3_es_error ... ok
test tests::reto2_clase ... ok
test tests::reto4_es_lectura ... ok
test tests::reto5_desde_linea ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
