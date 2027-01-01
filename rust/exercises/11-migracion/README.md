# 11 · La migración

> **Objetivo:** dar por buena la migración de `logstats` solo con pruebas, no a ojo: una **prueba diferencial** contra el script de Python con logs normales, raros y enormes; arreglar las diferencias que aparezcan; y **medir** tiempo y memoria con un millón de líneas, hasta que Rust gane en las dos cosas.

**Tiempo:** 60 min · **Conceptos:** prueba diferencial y oráculo, semántica frente a sintaxis, diferencias conocidas, el crate `regex`, `LazyLock`, `cargo build --release`, *debug* frente a *release*, `/usr/bin/time`, memoria máxima (RSS), `BufRead` y `read_line`, `io::Result`, procesar en *streaming*

En el 08 y el 10 comparaste tu programa con Python usando el log sintético, que está siempre bien formado. Un log real no: tiene líneas cortadas, espacios de más, números raros. Una migración es correcta cuando el programa nuevo hace **lo mismo** que el viejo con cualquier entrada, no solo con la que tú esperabas.

## Antes de empezar

```console
$ bash exercises/11-migracion/check.sh --pre
```

## Pasos

### Paso 1 — El proyecto y tres logs

Este ejercicio sigue con `lab/logstats` del 10. Este comando lo recupera de la solución del 10 si ya no lo tienes:

```console
$ test -d lab/logstats || { cargo new -q lab/logstats && cp exercises/10-modulos/solution/Cargo.toml lab/logstats/ && cp exercises/10-modulos/solution/src/*.rs lab/logstats/src/; }
```

Si `lab/logstats` existe, `test -d` es verdadero y no se ejecuta nada más (tu trabajo no se toca); si no, `||` ejecuta lo que hay entre llaves: crea el proyecto y copia la solución del 10.

Copia el log de casos raros (nueve líneas preparadas a mano) y genera uno de **un millón** de líneas:

```console
$ cp exercises/11-migracion/casos.log lab/
$ python3 referencia/genera-log.py 1000000 > lab/grande.log
$ wc -l lab/grande.log
1000000 lab/grande.log
```

Ocupa unos 95 MB. Los tres logs (`casos.log`, `grande.log` y el vacío, `/dev/null`) son la batería de la prueba.

### Paso 2 — La prueba diferencial

[`diferencial.sh`](diferencial.sh) compila tu programa en modo *release* y lo compara con el script de Python, salida contra salida, en siete casos. Míralo por dentro: son un `diff` por caso, como el del 08. Ejecútalo desde `rust/`:

```console
$ bash exercises/11-migracion/diferencial.sh
  ✔ log vacío
  ✘ casos raros
      1,5c1,5
      < peticiones: 2
      < inválidas:  7
      < ips únicas: 2
      < bytes:      5273
      < errores:    1 (50.0 %)
      ---
      > peticiones: 5
      > inválidas:  4
      > ips únicas: 3
      > bytes:      7094
      > errores:    1 (20.0 %)
      7,8c7,8
      <          1  /
      <          1  /mis
      ---
      >          3  /
      >          2  /login
  ✘ casos raros, --top 1
      1,5c1,5
      < peticiones: 2
      < inválidas:  7
      < ips únicas: 2
      < bytes:      5273
      < errores:    1 (50.0 %)
      ---
      > peticiones: 5
      > inválidas:  4
      > ips únicas: 3
      > bytes:      7094
      > errores:    1 (20.0 %)
      7c7
      <          1  /
      ---
      >          3  /
  ✔ redondeo (0.25 %)
  ✔ un millón de líneas
  ✔ un millón, --top 0
  ✔ un millón, --top 20
2 caso(s) distintos
```

Con el millón de líneas sintéticas, todo igual, como en el 08. Con nueve líneas raras, no: Python ve 2 peticiones válidas y tu programa, 5. Las líneas `<` son de Python (el oráculo) y las `>`, tuyas.

El caso del redondeo pasa: un error en 400 peticiones es justo 0.25 %, un empate. Python (`round`) y Rust (`{:.1}`) lo resuelven igual, hacia la cifra par: `0.2 %`. Vale la pena probarlo, porque muchos lenguajes redondean los empates hacia arriba.

### Paso 3 — Qué líneas, y por qué

Con `--lineas`, el script pasa **cada línea por separado** por los dos programas y dice en cuáles no están de acuerdo:

```console
$ bash exercises/11-migracion/diferencial.sh --lineas lab/casos.log
línea 5: Python dice inválida, Rust dice válida
línea 6: Python dice inválida, Rust dice válida
línea 7: Python dice inválida, Rust dice válida
línea 8: Python dice inválida, Rust dice válida
línea 9: Python dice válida, Rust dice inválida
```

Abre `lab/casos.log` y compáralas con la primera, que es correcta:

| Línea | Qué tiene de raro | Python (expresión regular) | Rust (`split_whitespace`) |
|---|---|---|---|
| 5 | un espacio **antes** de la IP | exige que la línea empiece por la IP (`^(\S+)`) | ignora los espacios del principio |
| 6 | **dos** espacios después de la IP | exige un solo espacio | junta los espacios seguidos |
| 7 | estado `+200` | exige tres cifras (`\d{3}`) | `"+200".parse::<u16>()` acepta el signo |
| 8 | estado `4040` | exige tres cifras | `4040` cabe en un `u16` |
| 9 | una ruta con un espacio: `/mis fotos` | se queda con `/mis` y la línea vale | los campos se desplazan y el estado sería `HTTP/1.1"` |

Ninguna de las dos versiones es «la buena» en abstracto. Pero en una migración, el comportamiento del programa viejo **es** la especificación: hay informes, alertas y personas que dependen de cómo cuenta hoy las líneas inválidas. La traducción del 06 copiaba la **sintaxis** (partir por espacios, tomar el campo 8) y no la **semántica** (qué líneas acepta).

### Paso 4 — La misma regla: `regex`

La forma más fiable de aceptar exactamente las mismas líneas es usar **la misma expresión regular**. Rust no trae expresiones regulares en la biblioteca estándar; el crate `regex` es el de referencia:

```console
$ cd lab/logstats
$ cargo add regex
    Updating crates.io index
      Adding regex v1.13.2 to dependencies
             Features:
             + perf
             + perf-backtrack
             + perf-cache
             + perf-dfa
             + perf-inline
             + perf-literal
             + perf-onepass
             + std
             + unicode
             + unicode-age
             + unicode-bool
             + unicode-case
             + unicode-gencat
             + unicode-perl
             + unicode-script
             + unicode-segment
             - logging
             - pattern
             - perf-dfa-full
             - unstable
             - use_std
    Updating crates.io index
     Locking 5 packages to highest Rust 1.100.1 compatible versions
      Adding aho-corasick v1.1.5
      Adding memchr v2.8.4
      Adding regex v1.13.2
      Adding regex-automata v0.4.19
      Adding regex-syntax v0.8.12
```

En `src/peticion.rs`, cambia los `use` del principio por estos, con la expresión de `referencia/logstats.py` copiada tal cual:

```rust
use regex::Regex;
use std::error::Error;
use std::fmt;
use std::sync::LazyLock;

/// La misma expresión regular que `referencia/logstats.py`
static LINEA: LazyLock<Regex> = LazyLock::new(|| {
    Regex::new(r#"^(\S+) \S+ \S+ \[[^\]]+\] "(\S+) (\S+) [^"]*" (\d{3}) (\d+)"#).unwrap()
});
```

El cuerpo de `desde_linea` usa los grupos de la expresión en lugar de los campos:

```rust
    pub fn desde_linea(linea: &str) -> Result<Peticion, ErrorLinea> {
        let c = LINEA.captures(linea).ok_or(ErrorLinea::Formato)?;
        let estado = c[4]
            .parse::<u16>()
            .map_err(|_| ErrorLinea::Estado(c[4].to_string()))?;
        let bytes = c[5]
            .parse::<u64>()
            .map_err(|_| ErrorLinea::Bytes(c[5].to_string()))?;
        Ok(Peticion {
            ip: c[1].to_string(),
            ruta: c[3].to_string(),
            estado,
            bytes,
        })
    }
```

Ya no se cuentan campos, así que la variante `Corta(usize)` de `ErrorLinea` pasa a ser `Formato` (sin datos), con este brazo en el `Display`:

```rust
            ErrorLinea::Formato => write!(f, "no tiene el formato de un log de accesos"),
```

Las pruebas del 10 se quejarían, y con razón: describen el comportamiento viejo. En el módulo `tests`, cambia el nombre de la constante `LINEA` por `BUENA` (para no taparla con la expresión regular) y sustituye las dos pruebas de errores por estas:

```rust
    #[test]
    fn linea_sin_formato() {
        let error = Peticion::desde_linea("basura").err();
        assert_eq!(error, Some(ErrorLinea::Formato));
    }

    #[test]
    fn bytes_que_no_caben_en_u64() {
        let linea = BUENA.replace(" 39055 ", " 99999999999999999999 ");
        let error = Peticion::desde_linea(&linea).err();
        let esperado = ErrorLinea::Bytes("99999999999999999999".to_string());
        assert_eq!(error, Some(esperado));
    }
```

La versión completa está en [`solution/paso4/src/`](solution/paso4/src/).

```console
$ cargo test -q 2>&1 | grep -E '^running|^test result'
running 5 tests
test result: ok. 5 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
running 0 tests
test result: ok. 0 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
running 2 tests
test result: ok. 2 passed; 0 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
$ bash exercises/11-migracion/diferencial.sh
  ✔ log vacío
  ✔ casos raros
  ✔ casos raros, --top 1
  ✔ redondeo (0.25 %)
  ✔ un millón de líneas
  ✔ un millón, --top 0
  ✔ un millón, --top 20
Todo igual que Python
```

```anatomia-codigo
static LINEA: LazyLock<Regex> = LazyLock::new(|| {
static LINEA → un valor global, que existe durante todo el programa
LazyLock<Regex> → «una `Regex` que se crea la primera vez que alguien la usa, y solo esa vez»
LazyLock::new(|| { → la *closure* que la crea; `LazyLock` la llama una vez y guarda el resultado
```

- Compilar una expresión regular es caro (se convierte en un autómata). Con `LazyLock` se compila **una vez**, en la primera línea, y las otras 999 999 la reutilizan. Escrita dentro de `desde_linea`, se compilaría un millón de veces.
- `c[4]` es el cuarto grupo entre paréntesis, como `m.groups()` en Python; `c[0]` sería la coincidencia entera.
- `.unwrap()` en `Regex::new`: la expresión está escrita en el código y es correcta; si no lo fuera, el programa fallaría al arrancar y lo verías en la primera prueba. Es el caso de «`unwrap` que vale» del 07.
- La prueba `bytes_que_no_caben_en_u64` documenta una **diferencia que queda**: los enteros de Python no tienen límite y los de Rust sí. Un log con 20 cifras de bytes no existe, pero ahora está escrito.

Hay otra diferencia que la prueba diferencial no ve, porque `casos.log` no la tiene. En Python, `\d` acepta cualquier cifra Unicode, e `int()` sabe leerlas:

```console
$ printf '10.0.0.7 - - [15/Dec/2026:10:00:00 +0000] "GET / HTTP/1.1" ٢٠٠ 5120 "-" "curl/8.20"\n' > lab/arabe.log
$ python3 referencia/logstats.py lab/arabe.log | head -n 2
peticiones: 1
inválidas:  0
$ lab/logstats/target/release/logstats lab/arabe.log | head -n 2
línea 1: el estado no es un número: ٢٠٠
peticiones: 0
inválidas:  1
```

`٢٠٠` es 200 con cifras arábigo-índicas. El `\d` del crate `regex` también las acepta, pero `parse::<u16>()` solo lee cifras ASCII. Igualarlo costaría más que lo que vale: ningún servidor web escribe así los estados. Es una **diferencia conocida**: se decide, se apunta (en una prueba, en un comentario o en las notas de la migración) y se sigue. Lo que nunca se hace es no saberlo.

### Paso 5 — Medir: *debug*, *release* y memoria

Ahora que hacen lo mismo, ¿cuál es más rápido? `/usr/bin/time` mide el tiempo y la memoria máxima que usó el proceso (`%M`, en KB). Prueba Python, tu programa en *debug* y en *release*:

```console
$ (cd lab/logstats && cargo build -q)
$ /usr/bin/time -f "%e s, %M KB" python3 referencia/logstats.py lab/grande.log > /dev/null
0.85 s, 11252 KB
$ /usr/bin/time -f "%e s, %M KB" lab/logstats/target/debug/logstats lab/grande.log > /dev/null
5.57 s, 231428 KB
$ /usr/bin/time -f "%e s, %M KB" lab/logstats/target/release/logstats lab/grande.log > /dev/null
0.48 s, 228968 KB
```

Tus números serán otros; mira las proporciones.

- En ***debug***, Rust es **6 veces más lento** que Python. El modo de desarrollo no optimiza nada y conserva todas las comprobaciones, y `regex` lo nota mucho. Por eso no se mide nunca en *debug* (02).
- En ***release***, Rust tarda poco más de la mitad. Menos de lo que quizá esperabas: el `re` y el `Counter` de Python están escritos en C, así que el script ya pasaba casi todo el tiempo en código rápido.
- Y la **memoria**: Python usa 11 MB; tu programa, **229 MB**, veinte veces más. Esto sí es un problema: con un log de 10 GB, Python seguiría usando 11 MB y tu programa no cabría en la memoria.

¿De dónde salen 229 MB? `read_to_string` carga los 95 MB del archivo de golpe, y después el `Vec<Peticion>` guarda un millón de peticiones, cada una con dos `String` propias. Python, en cambio, lee **una línea**, la cuenta y la olvida (`for linea in f`).

### Paso 6 — Leer por partes

Haz lo mismo que Python: leer línea a línea y quedarte solo con los contadores. En `src/lib.rs`, añade este `use`:

```rust
use std::io::{self, BufRead};
```

Y cambia `resumir` entera por esta:

```rust
pub fn resumir(mut lector: impl BufRead, n_top: usize) -> io::Result<Resumen> {
    let mut peticiones = 0;
    let mut invalidas = 0;
    let mut bytes = 0;
    let mut errores = 0;
    let mut ips: HashSet<String> = HashSet::new();
    let mut rutas: HashMap<String, usize> = HashMap::new();
    let mut linea = String::new();
    let mut numero = 0;
    while lector.read_line(&mut linea)? > 0 {
        numero += 1;
        match Peticion::desde_linea(&linea) {
            Ok(p) => {
                peticiones += 1;
                bytes += p.bytes;
                if p.estado >= 400 {
                    errores += 1;
                }
                ips.insert(p.ip);
                *rutas.entry(p.ruta).or_insert(0) += 1;
            }
            Err(e) => {
                eprintln!("línea {numero}: {e}");
                invalidas += 1;
            }
        }
        linea.clear();
    }
    Ok(Resumen {
        peticiones,
        invalidas,
        ips: ips.len(),
        bytes,
        errores,
        n_top,
        top: mas_frecuentes(rutas, n_top),
    })
}
```

En las dos pruebas de `lib.rs`, el texto se pasa ahora como bytes y el resultado es un `Result`: `resumir("".as_bytes(), 3).unwrap()` y `resumir(texto.as_bytes(), 3).unwrap()`.

En `src/main.rs`, cambia `use std::fs;` por:

```rust
use std::fs::File;
use std::io::BufReader;
```

Y las dos líneas que leen y muestran el resumen, por estas tres:

```rust
    let archivo = File::open(&args.archivo).map_err(|e| format!("{}: {e}", args.archivo))?;
    let resumen = logstats::resumir(BufReader::new(archivo), args.top)?;
    print!("{resumen}");
```

Los archivos completos están en [`solution/src/`](solution/src/).

```console
$ (cd lab/logstats && cargo test -q 2>&1 | grep -c 'test result: ok')
3
$ bash exercises/11-migracion/diferencial.sh -q && echo "igual que Python"
igual que Python
$ /usr/bin/time -f "%e s, %M KB" lab/logstats/target/release/logstats lab/grande.log > /dev/null
0.39 s, 4364 KB
```

De 229 MB a **4 MB**, menos que Python, y más rápido: **0.39 s** frente a 0.85 s.

```anatomia-codigo
while lector.read_line(&mut linea)? > 0 {
lector.read_line(&mut linea) → lee **una** línea y la añade al final de `linea`, un `String` que se reutiliza
? → si leer falla (un disco que da error, un archivo que no es UTF-8), `resumir` devuelve ese error
> 0 → `read_line` devuelve cuántos bytes leyó: 0 quiere decir que se acabó el archivo
```

- `BufReader` lee el archivo en bloques de 8 KB y te lo da línea a línea. El trait `BufRead` es el contrato «sé dar líneas», y `resumir` acepta **cualquier** cosa que lo cumpla (09): un archivo, la entrada estándar o un texto en memoria (`&[u8]`, por eso las pruebas usan `as_bytes()`).
- `linea.clear()` vacía el `String` pero conserva su memoria: el millón de líneas se lee con **un solo** búfer.
- `ips.insert(p.ip)` y `rutas.entry(p.ruta)` **mueven** las `String` de la petición dentro de los contadores (05): si la IP o la ruta ya estaban, el `String` nuevo se libera en el acto. Al final solo quedan en memoria las 188 IP y las 8 rutas distintas.
- `read_line` incluye el salto de línea en `linea`; no estorba, porque la expresión regular no exige nada después de los bytes, igual que en Python.
- `resumir` devuelve ahora `io::Result<Resumen>`: leer puede fallar a mitad de camino, y antes ese error salía en `read_to_string`, en `main`.

### ¿Valió la pena?

| Un millón de líneas (95 MB) | Tiempo | Memoria |
|---|---|---|
| Python | 0.85 s | 11 MB |
| Rust, *debug* | 5.57 s | 229 MB |
| Rust, *release*, todo en memoria (paso 5) | 0.48 s | 229 MB |
| Rust, *release*, por partes (paso 6) | 0.39 s | 4 MB |

Algo más del doble de rápido y menos de la mitad de la memoria que Python: una mejora real, pero no la de «Rust es cien veces más rápido» que se lee por ahí. Lo que más ha cambiado no está en la tabla:

- **Un binario** de 3.3 MB, sin intérprete: se copia a un servidor sin Python y funciona (lo meterás en un contenedor en el 9b).
- Las **pruebas**: la diferencial, las unitarias y los *doc tests* atrapan cualquier cambio de comportamiento antes que tus usuarios.
- Las **diferencias conocidas** están escritas, no se descubren en producción.

Y la lección más general: el mayor salto no vino del lenguaje, vino de **medir** y cambiar el algoritmo (leer por partes). La primera versión en Rust gastaba veinte veces más memoria que el script que reemplazaba.

## Verifica

```console
$ bash exercises/11-migracion/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

Cinco trozos de Python que se traducen «a ojo» mal. Los valores esperados de las pruebas salen de ejecutar lo mismo en Python: son el oráculo. Pruébalos tú en `python3` antes de escribir el Rust.

```console
$ cp -r exercises/11-migracion/retos lab/retos-11
$ cd lab/retos-11
$ cargo test 2>&1 | grep -E '^test |test result'
test tests::reto1_promedio ... FAILED
test tests::reto2_div_python ... FAILED
test tests::reto3_mod_python ... FAILED
test tests::reto4_cortar ... FAILED
test tests::reto5_int_python ... FAILED
test result: FAILED. 0 passed; 5 failed; 0 ignored; 0 measured; 0 filtered out; finished in 0.00s
$ cd ../..
```

En `lab/retos-11/src/lib.rs`:

1. ⭐ `promedio`: `sum(xs) / len(xs) if xs else 0.0`.
2. ⭐⭐ `div_python`: la división entera `a // b` de Python. Prueba `-7 // 2` en Python y `-7 / 2` en Rust.
3. ⭐⭐ `mod_python`: el resto `a % b` de Python, que lleva el signo de `b`.
4. ⭐⭐ `cortar`: `s[:n]`, los `n` primeros **caracteres**. Con `/año/señal`, `&s[..3]` de Rust no da lo mismo (y con otro `n` hasta da un pánico).
5. ⭐⭐⭐ `int_python`: `int(s)` con cifras ASCII. Python acepta más de lo que parece: espacios alrededor, un signo y guiones bajos entre cifras (`1_000`).

<details>
<summary>Pistas</summary>

- **1.** El `if` de siempre, con `sum::<u64>()` y dos `as f64`.
- **2.** `/` de Rust redondea hacia el cero; `//` de Python, hacia abajo. Solo difieren cuando la división no es exacta y los signos son distintos: ahí, resta 1.
- **3.** Con la división del reto 2, el resto sale de `a == b * q + r`. Ojo: `rem_euclid` no sirve con `b` negativo (búscalo en la documentación de `i64` y compara).
- **4.** `char_indices().nth(n)` da la posición en bytes del carácter `n`, si existe. Corta ahí.
- **5.** `trim`, `strip_prefix(['+', '-'])` y `split('_')`: cada trozo entre guiones bajos debe tener al menos una cifra, y solo cifras. Si todo está bien, quita los `_` y usa `parse` (que ya acepta el signo; recuerda la línea 7 de `casos.log`).

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

```console
$ rm -rf lab/retos-11 lab/grande.log lab/casos.log lab/arabe.log
```

`lab/logstats` es la migración terminada: consérvalo para el 12. Si necesitas espacio, `cargo clean` dentro de él borra lo compilado.
