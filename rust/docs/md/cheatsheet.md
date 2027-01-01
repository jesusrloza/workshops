# Cheat sheet

> Los comandos y la sintaxis del taller en una página.

## rustup

| Comando | Para qué |
|---|---|
| `rustup show` | toolchains instaladas y la activa |
| `rustup update` | actualizar Rust (y rustup) |
| `rustup component add clippy rustfmt rust-analyzer rust-src` | añadir componentes |
| `rustup target add x86_64-unknown-linux-musl` | compilar para otra plataforma |
| `rustup toolchain install beta` · `cargo +beta build` | otra toolchain, para un solo comando |
| `rustup doc --book` · `rustup doc --std String` | documentación offline |
| `rustc --explain E0384` | la explicación larga de un error |

## Cargo

| Comando | Para qué |
|---|---|
| `cargo new NOMBRE` · `cargo new --lib NOMBRE` | crear un binario o una biblioteca |
| `cargo run` · `cargo run -- ARGS` · `cargo run -q` | compilar y ejecutar (con argumentos, sin mensajes) |
| `cargo check` | revisar sin generar el binario (rápido) |
| `cargo build` · `cargo build --release` | compilar en `dev` o en `release` |
| `cargo fmt` · `cargo fmt --check` | formatear, o ver qué cambiaría |
| `cargo clippy` · `cargo clippy --fix` | linter, y aplicar sus sugerencias |
| `cargo test` · `cargo test NOMBRE` | todas las pruebas, o las que contienen NOMBRE |
| `cargo test --no-fail-fast` · `cargo test --doc` | seguir aunque falle un grupo · solo los *doc tests* |
| `cargo add clap --features derive` · `cargo remove clap` | añadir o quitar una dependencia |
| `cargo tree` | el árbol de dependencias |
| `cargo fetch` · `cargo build --offline` | descargar todo antes · compilar sin red |
| `cargo doc --open` | la documentación de tu proyecto y sus dependencias, en local |
| `cargo clean` | borrar `target/` |

## Medir y comparar

| Comando | Para qué |
|---|---|
| `/usr/bin/time -f "%e s, %M KB" PROGRAMA` | tiempo y memoria máxima (siempre con `--release`) |
| `diff <(python3 viejo.py LOG) <(./nuevo LOG)` | prueba diferencial: sin salida, son iguales |

## Sintaxis

| Rust | TS | Python |
|---|---|---|
| `let x = 5;` | `const x = 5;` | `x = 5` |
| `let mut x = 5; x += 1;` | `let x = 5; x++;` | `x = 5; x += 1` |
| `let n: u64 = "5".parse().unwrap();` | `const n = Number("5");` | `n = int("5")` |
| `x as f64` · `u64::from(x)` | — (todo es `number`) | `float(x)` |
| `println!("{x} {:?}", y);` | `` console.log(`${x}`, y) `` | `print(f"{x} {y!r}")` |
| `"texto"` (`&str`) · `String::from("texto")` | `"texto"` | `"texto"` |
| `'ñ'` (`char`) | — | — |
| `s.len()` (bytes) · `s.chars().count()` | `s.length` (UTF-16) | `len(s)` |
| `let (a, b) = (1, "x");` | `const [a, b] = [1, "x"];` | `a, b = 1, "x"` |
| `[u16; 4]` (fijo) · `Vec<u16>` (crece) | `number[]` | `list[int]` |
| `v.get(i)` → `Option` | `v[i]` → `undefined` | `v[i]` → `IndexError` |
| `fn kib(b: u64) -> f64 { b as f64 / 1024.0 }` | `function kib(b: number): number { return b / 1024; }` | `def kib(b: int) -> float: return b / 1024` |
| `let e = if x { "a" } else { "b" };` | `const e = x ? "a" : "b";` | `e = "a" if x else "b"` |
| `match n { 200..=299 => …, _ => … }` | `switch (n) { … default: … }` | `match n: case …` |
| `for (a, b) in pares` · `for i in 0..5` | `for (const [a, b] of pares)` | `for a, b in pares:` · `range(5)` |
| `let r = loop { break valor; };` | — | — |
| `f(&x)` (prestar) · `f(&mut x)` · `x.clone()` | `f(x)` (los objetos, por referencia) | `f(x)` |
| `&texto[..3]` (vista, sin copiar) | `texto.slice(0, 3)` (copia) | `texto[:3]` (copia) |
| `struct P { ruta: String }` · `impl P { fn f(&self) }` | `interface` / `class` | `@dataclass` |
| `enum Clase { Exito, Otra(u16) }` | `{ tipo: "exito" } \| { tipo: "otra", n: number }` | `Enum` (sin datos) |
| `#[derive(Debug)]` · `{:?}` · `{:#?}` | `console.log(obj)` | `__repr__` |
| `fn f() -> Result<u16, E>` · `Ok(n)` · `Err(e)` | `throw` (no aparece en la firma) | `raise` (no aparece en la firma) |
| `let n = texto.parse::<u16>()?;` | — | — (la excepción sube sola) |
| `.map_err(\|_\| MiError::Estado(t))?` | `catch (e) { throw new MiError(…) }` | `raise MiError(…) from e` |
| `x.expect("debe ser un número")` | `x!` (sin comprobar) | `assert` |
| `opcion.ok_or("falta")?` · `resultado.ok()` | — | — |
| `eprintln!("…")` | `console.error("…")` | `print("…", file=sys.stderr)` |
| `v.iter().map(\|p\| p.bytes).sum::<u64>()` | `v.map(p => p.bytes).reduce((a, b) => a + b, 0)` | `sum(p.bytes for p in v)` |
| `v.iter().filter(\|p\| p.estado >= 400).count()` | `v.filter(p => p.estado >= 400).length` | `sum(1 for p in v if p.estado >= 400)` |
| `let s: HashSet<&str> = ….collect();` | `new Set(…)` | `set(…)` |
| `*m.entry(k).or_insert(0) += 1;` | `m.set(k, (m.get(k) ?? 0) + 1)` | `m[k] = m.get(k, 0) + 1` · `Counter` |
| `v.sort_by(\|a, b\| b.1.cmp(&a.1).then(a.0.cmp(b.0)))` | `v.sort((a, b) => b[1] - a[1] \|\| …)` | `v.sort(key=lambda kv: (-kv[1], kv[0]))` |
| `impl fmt::Display for T { fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result { write!(f, …) } }` | `toString()` | `__str__` |
| `impl Error for MiError {}` · `Box<dyn Error>` | `class MiError extends Error` | `class MiError(Exception)` |
| `impl From<u16> for Clase` · `let c: Clase = 404.into();` | — | — |
| `fn contar<T: Eq + Hash>(xs: impl Iterator<Item = T>)` | `function contar<T>(xs: Iterable<T>)` | `def contar(xs: Iterable[T])` |
| `trait Pesa { fn bytes(&self) -> u64; }` · `impl Pesa for Vec<P>` | `interface Pesa { bytes(): number }` | `class Pesa(Protocol)` |
| `mod peticion;` · `pub fn` · `use peticion::Peticion;` | `import { Peticion } from "./peticion"` · `export` | `from peticion import Peticion` |
| `#[cfg(test)] mod tests { #[test] fn f() { assert_eq!(a, b); } }` | `test("…", () => expect(a).toBe(b))` | `def test_f(): assert a == b` |
| un bloque de código dentro de un `///` (*doc test*) | — | `doctest` |
| `#[derive(Parser)] struct Args { #[arg(long)] top: usize }` | `commander` | `argparse` |
| `static RE: LazyLock<Regex> = LazyLock::new(\|\| Regex::new(…).unwrap());` | `const RE = /…/` | `RE = re.compile(…)` |
| `while lector.read_line(&mut linea)? > 0 { …; linea.clear(); }` | `for await (const l of rl)` | `for linea in f:` |
| `BTreeMap` (claves ordenadas) | — | `dict(sorted(…))` |
