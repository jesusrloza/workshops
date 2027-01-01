# 12 · Reto final

> **Objetivo:** añadir una función nueva, `--clases` (cuántas peticiones hay de cada clase de estado: 2xx, 3xx…), **a las dos versiones** de `logstats`, escribiendo las pruebas **antes** que el código. Es lo que pasa en una migración real: el programa viejo sigue vivo un tiempo y cada cambio se hace en los dos sitios, sin que se separen.

**Tiempo:** 45 min · **Conceptos:** desarrollo guiado por pruebas (rojo, verde), especificación por ejemplos, pruebas de regresión, `BTreeMap`, opciones booleanas con `clap`, `impl` con métodos propios junto a `Display`

Es el último ejercicio: los pasos dicen **qué** hacer y te dejan más trabajo a ti. Si te atascas, cada paso enlaza su solución.

## Antes de empezar

```console
$ bash exercises/12-reto-final/check.sh --pre
```

## Pasos

### Paso 1 — Las dos versiones, lado a lado

Necesitas tu `lab/logstats` del 11. Este comando lo recupera de la solución del 11 si ya no lo tienes:

```console
$ test -d lab/logstats || { cargo new -q lab/logstats && cp exercises/11-migracion/solution/Cargo.toml lab/logstats/ && cp exercises/11-migracion/solution/src/*.rs lab/logstats/src/; }
```

Si `lab/logstats` existe, `test -d` es verdadero y no se ejecuta nada más (tu trabajo no se toca); si no, `||` ejecuta lo que hay entre llaves: crea el proyecto y copia la solución del 11.

La versión de Python que vas a cambiar es una **copia** en `lab/`: el original de `referencia/` no se toca, porque es el oráculo de «lo que había antes».

```console
$ cp referencia/logstats.py lab/logstats.py
$ python3 referencia/genera-log.py 1000 > lab/accesos.log
$ cp exercises/11-migracion/casos.log lab/
```

### Paso 2 — La especificación, antes que el código

Con `--clases`, después del top de rutas, las dos versiones deben añadir esto:

```text
por clase:
  2xx       759  (75.9 %)
  3xx        91  (9.1 %)
  4xx       102  (10.2 %)
  5xx        48  (4.8 %)
```

- Una línea por cada clase que **aparezca** (la clase es el estado dividido entre 100), de menor a mayor.
- El número, alineado a la derecha en 8 columnas, y el porcentaje sobre las peticiones válidas, con un decimal.
- Con un log vacío, solo la línea `por clase:`.
- **Sin** `--clases`, la salida no cambia ni un byte.

La especificación ya es ejecutable: [`prueba.sh`](prueba.sh) comprueba que tu Python sin `--clases` sigue igual que el original (**regresión**) y que tu Rust da lo mismo que tu Python en cinco casos. Ejecútala ahora, antes de escribir nada:

```console
$ bash exercises/12-reto-final/prueba.sh | grep -E '✔|✘|distintos|verde'
  ✔ accesos.log
  ✔ casos.log, --top 2
  ✘ log vacío, --clases
  ✘ casos.log, --clases
  ✘ accesos.log, --clases
  ✘ --top 3 --clases
  ✔ sin --clases
4 caso(s) distintos
```

**Rojo**, como debe ser: las pruebas de la función nueva fallan porque la función no existe. Una prueba que pasa antes de escribir el código no prueba nada.

Mira por qué falla, porque es otra diferencia entre las dos versiones:

```console
$ lab/logstats/target/release/logstats lab/accesos.log --clases
error: unexpected argument '--clases' found

  tip: to pass '--clases' as a value, use '-- --clases'

Usage: logstats <ARCHIVO>

For more information, try '--help'.
```

`clap` rechaza una opción que no conoce. El script de Python, que lee `sys.argv` a mano, la **ignora** sin decir nada: un error de escritura (`--clase`) pasaría desapercibido.

### Paso 3 — Primero en Python

Cambia `lab/logstats.py` para que cumpla la especificación. Son tres cambios pequeños: un `Counter` más, una línea en el bucle que cuenta `int(estado) // 100` y, al final, la sección con su `if "--clases" in sys.argv:`.

```console
$ python3 lab/logstats.py lab/accesos.log --top 3 --clases
peticiones: 1000
inválidas:  0
ips únicas: 188
bytes:      27832201
errores:    150 (15.0 %)
top 3 rutas:
       136  /static/style.css
       132  /index.html
       127  /static/app.js
por clase:
  2xx       759  (75.9 %)
  3xx        91  (9.1 %)
  4xx       102  (10.2 %)
  5xx        48  (4.8 %)
$ bash exercises/12-reto-final/prueba.sh | grep -E '✔|✘|distintos|verde'
  ✔ accesos.log
  ✔ casos.log, --top 2
  ✘ log vacío, --clases
  ✘ casos.log, --clases
  ✘ accesos.log, --clases
  ✘ --top 3 --clases
  ✔ sin --clases
4 caso(s) distintos
```

Las dos pruebas de regresión siguen en verde: no rompiste nada. Las de Rust siguen en rojo, y ahora tienen un oráculo nuevo. La solución está en [`solution/logstats.py`](solution/logstats.py).

¿Por qué primero Python? Mientras las dos versiones convivan, la vieja manda: es la que conoce la gente y la que tiene los usuarios. La nueva la sigue.

### Paso 4 — En Rust, la prueba primero

Antes de tocar `Resumen`, escribe en el módulo `tests` de `lab/logstats/src/lib.rs` la prueba de lo que quieres: un método `por_clase()` que devuelve la sección como texto.

```rust
    #[test]
    fn por_clase() {
        let linea = |estado| format!("10.0.0.7 - - [x] \"GET / HTTP/1.1\" {estado} 512\n");
        let texto: String = [200, 404, 200, 503].map(linea).concat();
        let resumen = resumir(texto.as_bytes(), 3).unwrap();
        let esperado = "por clase:\n  2xx         2  (50.0 %)\n  4xx         1  (25.0 %)\n  5xx         1  (25.0 %)\n";
        assert_eq!(resumen.por_clase(), esperado);
    }
```

```console
$ cd lab/logstats
$ cargo test -q
error[E0599]: no method named `por_clase` found for struct `Resumen` in the current scope
   --> src/lib.rs:127:28
    |
 10 | pub struct Resumen {
    | ------------------ method `por_clase` not found for this struct
...
127 |         assert_eq!(resumen.por_clase(), esperado);
    |                            ^^^^^^^^^ method not found in `Resumen`

For more information about this error, try `rustc --explain E0599`.
error: could not compile `logstats` (lib test) due to 1 previous error
```

En Rust, el rojo suele ser un error de compilación: la prueba usa algo que todavía no existe. Ya es útil: has decidido el nombre, lo que recibe y lo que devuelve antes de escribir una línea del método.

- La *closure* `linea` fabrica líneas de log mínimas que la expresión regular acepta (`[x]` vale como fecha). Así la prueba cabe en la pantalla y se ve qué se prueba: cuatro estados.
- `[200, 404, 200, 503].map(linea)` aplica la *closure* a cada elemento de un **array** (no hace falta `iter()`), y `concat()` junta los cuatro `String` en uno.

### Paso 5 — En Rust, el código

Ahora haz que pase. Lo que necesitas, sin el código (la solución está en [`solution/src/`](solution/src/)):

1. En `Resumen`, un campo `clases` con las cuentas por clase. Como deben salir **ordenadas**, usa un `BTreeMap<u16, usize>` en lugar de un `HashMap`: es el mismo `entry().or_insert()`, pero recorre las claves de menor a mayor (08).
2. En `resumir`, cuenta `p.estado / 100` (la división de enteros ya descarta el resto) y pasa el mapa al `Resumen`.
3. Un bloque `impl Resumen` con `pub fn por_clase(&self) -> String`, que escribe la sección con el formato `"  {clase}xx  {n:>8}  ({pct:.1} %)\n"`. Puede convivir con el `impl fmt::Display for Resumen`: uno es un método propio y el otro, un contrato (09).
4. En `main.rs`, un campo `clases: bool` con `#[arg(long)]` en `Args` (`clap` convierte un `bool` en una opción sin valor) y, después del `print!` del resumen, `if args.clases { print!("{}", resumen.por_clase()); }`.

```console
$ cargo test -q 2>&1 | grep -E '^running|test result'
running 6 tests
test result: ok. 6 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.01s
running 0 tests
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
running 2 tests
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cargo run -q -- --help | sed -n '/Options/,$p'
Options:
      --top <TOP>  Cuántas rutas mostrar [default: 5]
      --clases     Añade cuántas peticiones hay de cada clase de estado (2xx, 3xx…)
  -h, --help       Print help
  -V, --version    Print version
$ cd ../..
$ bash exercises/12-reto-final/prueba.sh
Python sin --clases, igual que el original:
  ✔ accesos.log
  ✔ casos.log, --top 2
Rust igual que Python:
  ✔ log vacío, --clases
  ✔ casos.log, --clases
  ✔ accesos.log, --clases
  ✔ --top 3 --clases
  ✔ sin --clases
Todo en verde
```

**Verde**. Con el log vacío, `por_clase` no divide entre cero porque el bucle no da ninguna vuelta: el mismo caso que en Python, sin escribir un `if`.

## Verifica

```console
$ bash exercises/12-reto-final/check.sh
```

## Hasta aquí: lo que sabes hacer

Empezaste con `cargo new` y terminas con una migración probada:

- **El lenguaje:** tipos, *ownership* y préstamos, `struct` y `enum` con `match`, errores con `Result` y `?`, colecciones e iteradores, traits y genéricos, módulos.
- **El oficio:** leer los errores del compilador, `fmt` y `clippy`, pruebas unitarias y *doc tests*, dependencias con `Cargo.lock`, medir en *release*.
- **La migración:** el programa viejo como oráculo, prueba diferencial con casos raros, diferencias conocidas por escrito, medir antes de presumir, y mantener las dos versiones a la par.

El siguiente taller de la serie, **Rust en producción** (9b), parte de este `lab/logstats`: lo convierte en una API, lo mete en un contenedor y lo llama desde Python, Node y el navegador.

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Ya no hay *katas*: cada reto es una función nueva en las dos versiones, con el mismo método. Primero amplía `prueba.sh` con los casos de la opción nueva (cópialo a `lab/` si no quieres tocar el original), después Python, después la prueba de Rust y, por último, el código de Rust.

1. ⭐⭐ `--ips N`: las `N` IP con más peticiones, al final y con el mismo formato que el top de rutas (`top N ips:`). Si empatan, en orden alfabético.
2. ⭐⭐ `--metodos`: cuántas peticiones hay de cada método (`GET`, `POST`…), de más a menos. La expresión regular ya captura el método (el grupo 2), pero `Peticion` no lo guarda.
3. ⭐⭐⭐ `--json`: el resumen entero en JSON, en las dos versiones. En Python, el módulo `json`; en Rust, los crates `serde` y `serde_json`. Dos JSON iguales pueden escribirse distinto (espacios, orden de las claves): compáralos después de normalizarlos con `python3 -m json.tool --sort-keys`.

<details>
<summary>Pistas</summary>

- **1.** En Python, cambia el `set` de las IP por un `Counter` (el `len` sigue valiendo para «ips únicas»). En Rust, lo mismo: `HashMap<String, usize>` en lugar de `HashSet`. La función genérica `mas_frecuentes` del 09 ordena IP igual que rutas. En `clap`, `Option<usize>` es una opción con valor que puede faltar.
- **2.** Añade `metodo: String` a `Peticion` y léelo de `c[2]`. Las pruebas de `peticion.rs` te dirán si te dejaste algo.
- **3.** `#[derive(Serialize)]` en el `Resumen` hace casi todo; los nombres de los campos serán las claves. Decide antes, en la especificación, qué claves tiene el JSON y cómo se escribe el top.

</details>

La solución del reto 1 está en [`solution/`](solution/README.md); los otros dos son tuyos.

## Limpieza

```console
$ rm -rf lab/logstats.py lab/accesos.log lab/casos.log
```

Conserva `lab/logstats` si vas a seguir con Rust en producción. Si no, bórralo también:

```console
$ rm -rf lab/logstats
```
