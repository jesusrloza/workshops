# Soluciones · 12

- [`logstats.py`](logstats.py): el Python con `--clases` (paso 3).
- [`paso4/lib.rs`](paso4/lib.rs): el `lib.rs` del 11 con la prueba nueva, que todavía no compila (paso 4).
- [`src/`](src/) y [`Cargo.toml`](Cargo.toml): el Rust final (paso 5).
- [`reto1/`](reto1/): el reto 1 (`--ips N`) en las dos versiones.

## Paso 3, en Python

```python
    clases: Counter[int] = Counter()
    # … en el bucle, con las demás cuentas:
            clases[int(estado) // 100] += 1
    # … al final, después del top de rutas:
    if "--clases" in sys.argv:
        print("por clase:")
        for clase, n in sorted(clases.items()):
            print(f"  {clase}xx  {n:>8}  ({round(n * 100 / peticiones, 1)} %)")
```

`sorted` sobre los pares `(clase, n)` ordena por la clase. Si hay clases, hay peticiones: la división nunca es entre cero.

## Paso 5, en Rust

```rust
impl Resumen {
    /// Cuántas peticiones hay de cada clase de estado (2xx, 3xx…), de menor a mayor
    pub fn por_clase(&self) -> String {
        let mut texto = String::from("por clase:\n");
        for (clase, n) in &self.clases {
            let pct = *n as f64 * 100.0 / self.peticiones as f64;
            texto += &format!("  {clase}xx  {n:>8}  ({pct:.1} %)\n");
        }
        texto
    }
}
```

Más el campo `clases: BTreeMap<u16, usize>` en `Resumen`, `*clases.entry(p.estado / 100).or_insert(0) += 1;` en `resumir`, y en `main.rs`:

```rust
    /// Añade cuántas peticiones hay de cada clase de estado (2xx, 3xx…)
    #[arg(long)]
    clases: bool,
```

```rust
    if args.clases {
        print!("{}", resumen.por_clase());
    }
```

`texto += &format!(…)`: `+=` sobre un `String` necesita un `&str`, por eso el `&`. El `///` del campo es el texto de `--help`.

## Reto 1: `--ips N`

En Python, el `set` pasa a `Counter` y se añade la sección:

```python
    ips: Counter[str] = Counter()
    # … en el bucle:
            ips[ip] += 1
    # … al final:
    if "--ips" in sys.argv:
        n_ips = int(sys.argv[sys.argv.index("--ips") + 1])
        print(f"top {n_ips} ips:")
        for ip, n in sorted(ips.items(), key=lambda kv: (-kv[1], kv[0]))[:n_ips]:
            print(f"  {n:>8}  {ip}")
```

En Rust, `ips` pasa a ser un `HashMap<String, usize>` en `resumir` y en `Resumen` (con `self.ips.len()` en el `Display`), y el método reutiliza `mas_frecuentes`, la función genérica del 09:

```rust
    /// Las `n` IP con más peticiones, con el mismo formato que el top de rutas
    pub fn top_ips(&self, n: usize) -> String {
        let cuenta: HashMap<&str, usize> =
            self.ips.iter().map(|(ip, n)| (ip.as_str(), *n)).collect();
        let mut texto = format!("top {n} ips:\n");
        for (ip, veces) in mas_frecuentes(cuenta, n) {
            texto += &format!("  {veces:>8}  {ip}\n");
        }
        texto
    }
```

`mas_frecuentes` se queda con el mapa (lo recibe por valor), y `top_ips` solo tiene `&self`: por eso se construye un mapa nuevo de **vistas** (`&str`) en lugar de clonar las `String`. En `main.rs`, `ips: Option<usize>` con `#[arg(long, value_name = "N")]` y un `if let Some(n) = args.ips`.

```console
$ diff <(python3 lab/logstats.py lab/accesos.log --clases --ips 5) <(lab/logstats/target/release/logstats lab/accesos.log --clases --ips 5)
$ lab/logstats/target/release/logstats lab/accesos.log --ips 3 | tail -n 4
top 3 ips:
        22  10.0.0.117
        14  10.0.3.173
        12  10.0.0.100
```
