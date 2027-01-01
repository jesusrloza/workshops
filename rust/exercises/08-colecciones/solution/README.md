# Soluciones · 08

Los archivos `pasoN.rs` son el `src/main.rs` de cada paso, y [`main.rs`](main.rs) es el final. El del paso 3 **no compila** a propósito (E0283). La solución completa de los retos está en [`retos/lib.rs`](retos/lib.rs).

**1.** `peticiones.iter().map(|p| p.bytes).sum()`. Aquí no hace falta `: u64`: el tipo de retorno de la función ya le dice a `sum` hacia dónde sumar.

**2.**
```rust
pub fn rutas_con_error(peticiones: &[Peticion]) -> Vec<&str> {
    peticiones
        .iter()
        .filter(|p| p.estado >= 400)
        .map(|p| p.ruta.as_str())
        .collect()
}
```
El orden importa: primero `filter` (que necesita el estado) y después `map` (que se queda solo con la ruta). Las rutas son vistas de las peticiones: el `Vec` que devuelves no puede vivir más que el `&[Peticion]` que recibes, y el compilador lo deduce de la firma.

**3.**
```rust
pub fn estados_distintos(peticiones: &[Peticion]) -> Vec<u16> {
    let unicos: HashSet<u16> = peticiones.iter().map(|p| p.estado).collect();
    let mut estados: Vec<u16> = unicos.into_iter().collect();
    estados.sort();
    estados
}
```
Con `dedup` también vale: `let mut v: Vec<u16> = peticiones.iter().map(|p| p.estado).collect(); v.sort(); v.dedup(); v`. `dedup` solo quita repetidos **seguidos**, por eso hay que ordenar antes.

**4.** El contador del paso 6, con `+= p.bytes`. No hace falta escribir el tipo de `HashMap::new()`: lo deduce del tipo de retorno.

**5.**
```rust
pub fn top_ips(peticiones: &[Peticion], n: usize) -> Vec<(&str, usize)> {
    let mut cuenta: HashMap<&str, usize> = HashMap::new();
    for p in peticiones {
        *cuenta.entry(p.ip.as_str()).or_insert(0) += 1;
    }
    let mut top: Vec<(&str, usize)> = cuenta.into_iter().collect();
    top.sort_by(|a, b| b.1.cmp(&a.1).then(a.0.cmp(b.0)));
    top.truncate(n);
    top
}
```
Sin el `then`, la prueba fallaría unas veces sí y otras no: las dos IP con dos peticiones empatan y el `HashMap` las da en un orden distinto en cada ejecución. Un fallo que aparece «a veces» casi siempre es un orden que nadie fijó.

```console
$ cp exercises/08-colecciones/solution/retos/lib.rs lab/retos-08/src/lib.rs
$ cd lab/retos-08
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_total_bytes ... ok
test tests::reto2_rutas_con_error ... ok
test tests::reto5_top_ips ... ok
test tests::reto3_estados_distintos ... ok
test tests::reto4_bytes_por_ip ... ok
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
```
