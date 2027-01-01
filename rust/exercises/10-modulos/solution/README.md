# Soluciones · 10

Cada carpeta `pasoN/src/` es el `src/` completo de ese paso; el final está en [`src/`](src/), con su [`Cargo.toml`](Cargo.toml). El del paso 2 **no compila** a propósito (E0603). Para empezar el 11 sin haber hecho este, desde `rust/`:

```console
$ cargo new lab/logstats
$ cp exercises/10-modulos/solution/Cargo.toml lab/logstats/
$ cp exercises/10-modulos/solution/src/*.rs lab/logstats/src/
```

Las soluciones de los retos están en [`retos/src/`](retos/src/).

**1.**
```rust
pub fn porcentaje(parte: usize, total: usize) -> String {
    let pct = if total == 0 {
        0.0
    } else {
        parte as f64 * 100.0 / total as f64
    };
    format!("{pct:.1} %")
}
```

**2.**
```rust
pub fn miles(n: u64) -> String {
    let cifras = n.to_string();
    let mut texto = String::new();
    for (i, c) in cifras.chars().enumerate() {
        if i > 0 && (cifras.len() - i).is_multiple_of(3) {
            texto.push(',');
        }
        texto.push(c);
    }
    texto
}
```
Con `% 3 == 0` también funciona, pero clippy propone `is_multiple_of(3)`, que se lee mejor. `cifras.len()` cuenta bytes, no caracteres: aquí da igual, porque las cifras son ASCII (un byte cada una).

**3.**
```rust
pub fn humano(bytes: u64) -> String {
    let unidades = ["KiB", "MiB", "GiB"];
    if bytes < 1024 {
        return format!("{bytes} B");
    }
    let mut valor = bytes as f64 / 1024.0;
    let mut i = 0;
    while valor >= 1024.0 && i < unidades.len() - 1 {
        valor /= 1024.0;
        i += 1;
    }
    format!("{valor:.1} {}", unidades[i])
}
```
La condición `i < unidades.len() - 1` evita salirse del array: un TiB se muestra como `1024.0 GiB`, sin pánico.

**4.**
```rust
pub fn desde(args: &[&str]) -> Result<Opciones, String> {
    let archivo = args.first().ok_or("falta el archivo")?;
    let mut top = 5;
    if let Some(i) = args.iter().position(|a| *a == "--top") {
        let texto = args.get(i + 1).ok_or("falta el número de --top")?;
        top = texto
            .parse()
            .map_err(|_| format!("--top no es un número: {texto}"))?;
    }
    Ok(Opciones {
        archivo: archivo.to_string(),
        top,
    })
}
```
Compáralo con las cuatro líneas del `struct Args` del paso 7: y esta versión no tiene `--help`, ni `--version`, ni acepta `--top=3`.

**5.**
```rust
pub fn tabla(filas: &[(&str, usize)]) -> String {
    let ancho = filas
        .iter()
        .map(|(_, n)| n.to_string().len())
        .max()
        .unwrap_or(0);
    filas
        .iter()
        .map(|(texto, n)| format!("  {n:>ancho$}  {texto}\n"))
        .collect()
}
```
`{n:>ancho$}` toma el ancho de la variable `ancho`. `max()` devuelve `None` con la lista vacía; `unwrap_or(0)` lo resuelve. Y `collect()` sabe juntar los `String` en uno solo porque la función devuelve `String`.

```console
$ cp exercises/10-modulos/solution/retos/src/*.rs lab/retos-10/src/
$ cd lab/retos-10
$ cargo test 2>&1 | grep -E '^test |test result'
test opciones::tests::reto4_con_top ... ok
test opciones::tests::reto4_errores ... ok
test opciones::tests::reto4_sin_top ... ok
test result: ok. 3 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test src/formato.rs - formato::porcentaje (line 5) ... ok
test src/formato.rs - formato::miles (line 23) ... ok
test src/formato.rs - formato::humano (line 46) ... ok
test src/formato.rs - formato::tabla (line 71) ... ok
test result: ok. 4 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
