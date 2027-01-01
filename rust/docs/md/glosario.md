# Glosario

> Los términos del taller en una o dos frases, con un enlace al sitio donde se ven en práctica. En la guía HTML, la **primera vez** que aparece uno en cada página está subrayado con puntos: pasa el ratón por encima o tócalo para ver la definición.

## Herramientas

### rustup

El instalador y gestor de versiones de Rust: instala y actualiza toolchains, componentes y targets. Como `nvm` o `pyenv`, pero es el oficial y lo usa todo el mundo. Ver [01 · Instalación](../../exercises/01-instalacion/README.md).

### Toolchain

*También:* `toolchains`

Un juego completo de herramientas de una versión y una plataforma, como `stable-x86_64-unknown-linux-gnu`: compilador, Cargo, biblioteca estándar y componentes. Ver [01, paso 3](../../exercises/01-instalacion/README.md).

### Target

*También:* `targets`

La plataforma para la que se compila (procesador, sistema y libc), como `x86_64-unknown-linux-musl` o `wasm32-unknown-unknown`. Se pueden instalar varios y compilar para otra plataforma desde la tuya. Ver [01, paso 3](../../exercises/01-instalacion/README.md).

### Cargo

El gestor de proyectos de Rust: crea proyectos, descarga dependencias, compila, ejecuta, prueba y publica. Hace lo que en Node hacen `npm` y `tsc` juntos. Ver [02 · Hola, Cargo](../../exercises/02-hola-cargo/README.md).

### Crate

*También:* `crates`

La unidad de compilación y de distribución de Rust: un binario o una biblioteca. Los públicos están en crates.io, como los paquetes de npm o PyPI. Ver [02 · Hola, Cargo](../../exercises/02-hola-cargo/README.md).

### Cargo.toml

El manifiesto de un proyecto: nombre, versión, edición, dependencias y perfiles. Es el `package.json` o `pyproject.toml` de Rust. Ver [02, paso 1](../../exercises/02-hola-cargo/README.md).

### Cargo.lock

El archivo que fija la versión exacta de cada dependencia para que todos compilen lo mismo, como `package-lock.json` o `uv.lock`. Ver [02, paso 2](../../exercises/02-hola-cargo/README.md).

### Edición

*También:* `edition`, `ediciones`

Un conjunto de reglas del lenguaje que cada proyecto elige en `Cargo.toml` (`2021`, `2024`). Permite cambiar el lenguaje sin romper el código anterior: crates de ediciones distintas se usan entre sí. Ver [02, paso 1](../../exercises/02-hola-cargo/README.md).

### rustfmt

*También:* `cargo fmt`

El formateador oficial: un único estilo para todo el ecosistema. Ver [02, paso 6](../../exercises/02-hola-cargo/README.md).

### Clippy

*También:* `cargo clippy`

El *linter* oficial, con cientos de reglas (*lints*) que detectan código correcto pero mejorable. Ver [02, paso 7](../../exercises/02-hola-cargo/README.md).

### rust-analyzer

El servidor de lenguaje (LSP) de Rust: autocompletado, errores mientras escribes y los tipos inferidos en el editor. Ver [01, paso 5](../../exercises/01-instalacion/README.md).

### Perfil

*También:* `perfiles`, `release`

La configuración con la que Cargo compila: `dev` (rápido de compilar, con chequeos, sin optimizar) o `release` (optimizado). Se ajustan en `[profile.*]` de `Cargo.toml`. Ver [02, paso 9](../../exercises/02-hola-cargo/README.md).

### Enlazador

*También:* `linker`

El programa que une el código compilado y las bibliotecas en un ejecutable. Rust usa el del sistema (`cc`); sin él, no se puede compilar. Ver [01 · Instalación](../../exercises/01-instalacion/README.md).

## El lenguaje

### Macro

*También:* `macros`

Código que genera código al compilar. Se reconoce por el `!`: `println!`, `vec!`. Por eso `println!` puede comprobar sus `{}` antes de ejecutar. Ver [02, paso 4](../../exercises/02-hola-cargo/README.md).

### Inmutable

*También:* `inmutables`, `mut`

Una variable que no se puede cambiar: así son por defecto en Rust. Para poder cambiarla se declara con `let mut`. Ver [03, paso 2](../../exercises/03-variables-tipos/README.md).

### Shadowing

Declarar una variable nueva con el nombre de otra anterior, que queda tapada. Permite transformar un valor (de texto a número) sin inventar nombres. Ver [03, paso 4](../../exercises/03-variables-tipos/README.md).

### Desbordamiento

*También:* `overflow`

Un resultado que no cabe en el tipo entero (255 + 1 en un `u8`). En el perfil `dev` provoca un pánico; en `release` da la vuelta, salvo que uses `checked_`, `saturating_` o `wrapping_`. Ver [03, paso 5](../../exercises/03-variables-tipos/README.md).

### usize

El entero sin signo del tamaño de un puntero (64 bits en un equipo de 64 bits). Es el tipo de los índices y de las longitudes (`len()`). Ver [03, paso 5](../../exercises/03-variables-tipos/README.md).

### &str

*También:* `string slice`

Una vista de solo lectura a un texto UTF-8 que vive en otro sitio. Los literales (`"GET"`) son `&str`. Ver [03, paso 8](../../exercises/03-variables-tipos/README.md).

### String

Un texto UTF-8 propio, guardado en el *heap*, que puede crecer. Ver [03, paso 8](../../exercises/03-variables-tipos/README.md).

### Pánico

*También:* `panic`, `panicked`

La parada inmediata del programa ante un error de lógica: un índice fuera de rango, un desbordamiento en `dev`, un `unwrap()` sobre un error. No es una excepción que se captura: indica un fallo del programa. Ver [03, paso 9](../../exercises/03-variables-tipos/README.md).

### Option

*También:* `Some`, `None`

El tipo que representa un valor que puede faltar: `Some(valor)` o `None`. Sustituye a `null` y `undefined`, y el compilador obliga a tratar los dos casos. Ver [03, paso 10](../../exercises/03-variables-tipos/README.md).

### Result

*También:* `Ok`, `Err`

El tipo de lo que puede fallar: `Ok(valor)` o `Err(error)`. Sustituye a las excepciones: la firma de la función dice que puede fallar y el compilador obliga a decidir qué hacer con el error. Ver [07 · Errores](../../exercises/07-errores/README.md).

### Operador ?

*También:* `operador interrogación`

Detrás de un `Result` (o de un `Option`): si es `Ok`, da el valor; si es `Err`, sale de la función devolviendo el error, convertido con `From` si hace falta. Ver [07, paso 4](../../exercises/07-errores/README.md).

### Closure

*También:* `closures`

Una función sin nombre escrita en el sitio, como `|p| p.bytes`, que puede leer las variables de su alrededor. Es el `p => p.bytes` de TS o el `lambda p: p.bytes` de Python. Ver [08, paso 4](../../exercises/08-colecciones/README.md).

### Iterador

*También:* `iteradores`, `iter`

Algo que da elementos de uno en uno (`v.iter()`, `texto.lines()`). Los adaptadores como `map` y `filter` son perezosos: no hacen nada hasta que un método final (`sum`, `count`, `collect`) recorre el iterador. Ver [08, paso 4](../../exercises/08-colecciones/README.md).

### Trait

*También:* `traits`

Un conjunto de comportamientos que un tipo implementa, como las `interface` de TS o los `Protocol` de Python. La suma, la división o el formato `{:?}` son traits; `Display`, `Error` y `From` también. Se implementan con `impl Trait for Tipo`. Ver [09 · Traits y genéricos](../../exercises/09-traits/README.md).

### Genérico

*También:* `genéricos`, `genérica`, `genéricas`

Una función o un tipo que sirve para muchos tipos, como `fn contar<T: Eq + Hash>(…)`. Las condiciones (`T: Eq + Hash`) dicen qué traits debe cumplir el tipo. No cuesta nada al ejecutar: el compilador escribe una copia para cada tipo que se usa (*monomorfización*). Ver [09, paso 7](../../exercises/09-traits/README.md).

### Módulo

*También:* `módulos`, `mod`

Una parte con nombre de un *crate*, normalmente un archivo (`mod peticion;` → `src/peticion.rs`). Todo lo de dentro es privado salvo lo marcado con `pub`. Ver [10, paso 4](../../exercises/10-modulos/README.md).

### Doc test

*También:* `doc tests`

Un ejemplo de código dentro de un comentario `///` que `cargo test` compila y ejecuta. La documentación no puede quedarse vieja: si el ejemplo deja de ser cierto, la prueba falla. Ver [10, paso 6](../../exercises/10-modulos/README.md).

## Migrar

### Oráculo

*También:* `oráculos`

El programa que dice cuál es la respuesta correcta en una prueba. En una migración, el programa viejo es el oráculo del nuevo. Ver [08, paso 7](../../exercises/08-colecciones/README.md).

### Prueba diferencial

*También:* `pruebas diferenciales`

Dar las mismas entradas a dos programas (el viejo y el nuevo) y comparar las salidas. Encuentra lo que no se te ocurrió probar, sobre todo con entradas raras. Ver [11 · La migración](../../exercises/11-migracion/README.md).

### Diferencia conocida

*También:* `diferencias conocidas`

Un caso en el que el programa nuevo se comporta distinto del viejo a propósito, porque igualarlo no vale la pena. Se decide y se deja por escrito (en una prueba, un comentario o las notas de la migración). Ver [11, paso 4](../../exercises/11-migracion/README.md).

### Regresión

*También:* `regresiones`

Algo que funcionaba y deja de funcionar tras un cambio. Una prueba de regresión comprueba que lo de antes sigue igual. Ver [12, paso 2](../../exercises/12-reto-final/README.md).

## Memoria y seguridad

### Garbage collector

*También:* `GC`

La parte del *runtime* de JS, Python, Go o Java que busca y libera la memoria que ya no se usa. Es cómodo, pero añade pausas y consumo. Rust no tiene. Ver [00 · Conceptos](00-conceptos.md).

### Ownership

*También:* `propiedad`

El sistema de Rust para gestionar la memoria sin GC: cada valor tiene un único dueño y se libera cuando el dueño sale de su bloque. Asignar un `String` o pasarlo a una función lo **mueve**. Ver [05 · Ownership](../../exercises/05-ownership/README.md).

### Borrow checker

*También:* `borrowing`, `préstamo`

La parte del compilador que comprueba los préstamos (`&x`, `&mut x`): muchos lectores o un solo escritor, nunca ambos. Ver [05, paso 7](../../exercises/05-ownership/README.md).

### Seguridad de memoria

*También:* `memory safety`

La garantía de que un programa nunca lee ni escribe memoria que no le corresponde (liberada, fuera de rango o sin inicializar). Sus fallos son cerca del 70 % de las vulnerabilidades graves en C y C++. Ver [00 · Conceptos](00-conceptos.md).

### WebAssembly

*También:* `Wasm`

Un formato binario que ejecutan los navegadores (y otros entornos) a velocidad casi nativa. Rust compila a WebAssembly con el target `wasm32-unknown-unknown`. Ver [00 · Conceptos](00-conceptos.md).

### Oxidar

*También:* `oxidación`, `oxidize`

Sustituir piezas de un programa por otras escritas en Rust, poco a poco y sin reescribirlo todo. El nombre viene del proyecto *Oxidation* de Mozilla, que fue llevando partes de Firefox de C++ a Rust. Ver [00 · Conceptos](00-conceptos.md#la-oxidación-por-qué-ahora).
