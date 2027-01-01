# 01 · Instalación

> **Objetivo:** instalar Rust con `rustup` en cualquier máquina, entender qué instala y dónde, y dejar listo el editor y la documentación offline.

**Tiempo:** 20 min · **Conceptos:** `rustup`, toolchain, canales (`stable`, `beta`, `nightly`), componentes, `~/.cargo/bin`, enlazador, `rust-analyzer`, documentación offline

## Antes de empezar

```console
$ bash exercises/01-instalacion/check.sh --pre
```

Comprueba que tienes `curl` (para descargar el instalador) y un enlazador de C (`cc`). Rust compila tu código, pero para unir las piezas en un ejecutable usa el enlazador del sistema; sin él, `cargo build` falla con `linker 'cc' not found`.

## Pasos

### Paso 1 — Instala rustup

`rustup` es el instalador **y** el gestor de versiones de Rust: instala el compilador (`rustc`), el gestor de proyectos (`cargo`) y las herramientas, y los mantiene al día. Es el método oficial en todos los sistemas.

En **Ubuntu o Debian** primero el enlazador y `curl`, después rustup:

```bash
sudo apt install curl build-essential
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
```

```anatomia
$ curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh
curl → descarga la URL y la escribe en la salida estándar
--proto '=https' → solo permite HTTPS, incluso si hay redirecciones (nada de bajar el instalador en claro)
--tlsv1.2 → exige TLS 1.2 o más reciente
-sSf → `-s` sin barra de progreso, `-S` pero sí muestra errores, `-f` falla (y no pasa nada a `sh`) si el servidor responde con error
https://sh.rustup.rs → el script oficial de instalación
| sh → se lo pasa a la shell para que lo ejecute
```

El instalador pregunta y basta con Enter (*Proceed with standard installation*). Todo va a tu carpeta personal, **sin `sudo`**:

| Carpeta | Qué guarda |
|---|---|
| `~/.rustup` | las toolchains: compiladores, bibliotecas estándar y documentación (~1,5 GB) |
| `~/.cargo/bin` | los comandos (`cargo`, `rustc`, `rustup`…) y lo que instales con `cargo install` |
| `~/.cargo/registry` | el código de las dependencias que descargas (los *crates*) |

En **otras máquinas**:

| Sistema | Enlazador | rustup |
|---|---|---|
| Fedora | `sudo dnf install gcc` | el mismo `curl … \| sh` |
| Arch | `sudo pacman -S base-devel` | el mismo `curl … \| sh`, o `pacman -S rustup` |
| macOS | `xcode-select --install` | el mismo `curl … \| sh` |
| Windows | las *Build Tools* de Visual Studio (el instalador las ofrece) | `rustup-init.exe` de [rustup.rs](https://rustup.rs), o usa WSL y sigue los pasos de Ubuntu |

> ⚠️ **No mezcles instalaciones.** Ubuntu también trae paquetes `rustc` y `cargo` por apt, pero suelen ir varias versiones por detrás y no permiten cambiar de toolchain. Si los tienes, desinstálalos o asegúrate de que `which cargo` apunta a `~/.cargo/bin`.

> 🔁 **Si vienes de TS o Python:** `rustup` es a Rust lo que `nvm` o `fnm` a Node y `pyenv` (o `uv python`) a Python: instala varias versiones del lenguaje y elige cuál se usa. La diferencia es que en Rust **todo el mundo** lo usa, así que no hay que elegir entre gestores.

### Paso 2 — Abre una terminal nueva y comprueba

El instalador añadió una línea a `~/.bashrc` y a `~/.profile` que pone `~/.cargo/bin` en el `PATH`, pero eso solo afecta a las terminales que abras **después**. En la terminal donde instalaste, o abres otra o cargas el archivo a mano:

```console
$ source ~/.cargo/env
$ which cargo rustc
/home/ana/.cargo/bin/cargo
/home/ana/.cargo/bin/rustc
$ rustc --version
rustc 1.100.1 (20ddd0171 2026-11-25)
$ cargo --version
cargo 1.100.1 (3acc79c0c 2026-11-05)
```

Rust publica una versión estable **cada 6 semanas**, siempre compatible con el código anterior. Tu número será otro y no importa. Este taller pide 1.85 o más reciente, la primera con la *edición 2024*.

> 🐚 **Shell · `source` y el `PATH`:** el `PATH` es la lista de carpetas donde la shell busca los comandos. `source ARCHIVO` ejecuta el archivo **en tu shell actual** (no en una nueva), así que lo que cambia, como el `PATH`, se queda. Si `which cargo` no imprime nada, la shell no encuentra el comando: falta este paso.

### Paso 3 — Qué instaló: toolchains y componentes

```console
$ rustup show
Default host: x86_64-unknown-linux-gnu
rustup home:  /home/ana/.rustup

installed toolchains
--------------------
stable-x86_64-unknown-linux-gnu (active, default)

active toolchain
----------------
name: stable-x86_64-unknown-linux-gnu
active because: it's the default toolchain
installed targets:
  x86_64-unknown-linux-gnu
$ rustup component list --installed
cargo-x86_64-unknown-linux-gnu
clippy-x86_64-unknown-linux-gnu
rust-docs-x86_64-unknown-linux-gnu
rust-std-x86_64-unknown-linux-gnu
rustc-x86_64-unknown-linux-gnu
rustfmt-x86_64-unknown-linux-gnu
```

Una **toolchain** es un juego completo de herramientas de una versión: `stable-x86_64-unknown-linux-gnu` se lee «canal estable, para Linux x86-64 con la libc de GNU». Esa última parte es el *target*, la plataforma para la que se compila: puedes añadir otros y compilar para Windows, para ARM o para el navegador (WebAssembly) desde la misma máquina.

| Componente | Para qué | Equivalente en TS / Python |
|---|---|---|
| `rustc` | el compilador | `tsc` / el intérprete `python` |
| `cargo` | crea proyectos, baja dependencias, compila, prueba | `npm` + `tsc` + `jest` / `uv` + `pytest` |
| `rust-std` | la biblioteca estándar ya compilada | la stdlib de Python, la de Node |
| `clippy` | el *linter* | ESLint / Ruff |
| `rustfmt` | el formateador | Prettier / Black o `ruff format` |
| `rust-docs` | toda la documentación, offline | — |

> 💡 Hay tres canales: `stable` (el que usarás siempre), `beta` (la próxima estable) y `nightly` (cada noche, con funciones experimentales). Un proyecto puede fijar su versión con un archivo `rust-toolchain.toml`, y `rustup` la instala sola al entrar en la carpeta.

### Paso 4 — Mantenlo al día

```console
$ rustup update

  stable-x86_64-unknown-linux-gnu unchanged - rustc 1.100.1 (20ddd0171 2026-11-25)

info: checking for self-update (current version: 1.29.3)
info: cleaning up downloads & tmp directories
```

Si hay versión nueva, la descarga y dice `updated` en lugar de `unchanged`. Actualizar es seguro: la promesa de estabilidad de Rust es que el código que compila hoy seguirá compilando con las versiones futuras.

### Paso 5 — El editor: rust-analyzer

`rust-analyzer` es el servidor de lenguaje (LSP) de Rust: autocompletado, ir a la definición, los **tipos inferidos** escritos en gris junto a cada variable y los errores mientras escribes. Es la herramienta que más acelera el aprendizaje, porque te muestra lo que el compilador deduce.

```console
$ rustup component add rust-analyzer rust-src
info: downloading 2 components
$ rust-analyzer --version
rust-analyzer 1.100.1 (20ddd01 2026-11-25)
```

`rust-src` es el código fuente de la biblioteca estándar: rust-analyzer lo lee para mostrarte la documentación y saltar a la definición de `String` o de `println!`.

| Editor | Qué instalar |
|---|---|
| VS Code / VSCodium | la extensión **rust-analyzer** (trae su propio binario; el de rustup sirve de respaldo) |
| Zed | viene incluido |
| Neovim / Helix | apunta el LSP a `rust-analyzer` (Helix lo detecta solo) |
| RustRover (JetBrains) | trae su propio analizador |

### Paso 6 — La documentación, offline

`rustup` instaló **toda** la documentación oficial en tu disco, incluido el libro *The Rust Programming Language*. Funciona sin internet:

```console
$ rustup doc --path
/home/ana/.rustup/toolchains/stable-x86_64-unknown-linux-gnu/share/doc/rust/html/index.html
$ rustup doc --std --path
/home/ana/.rustup/toolchains/stable-x86_64-unknown-linux-gnu/share/doc/rust/html/std/index.html
```

Sin `--path` abre el navegador: `rustup doc --book` (el libro), `rustup doc --std` (la biblioteca estándar) y `rustup doc --std String` (directo a un tipo).

> 💡 Cuando un error del compilador traiga un código como `E0384`, `rustc --explain E0384` te da la explicación larga, con ejemplos, también offline.

## Verifica

```console
$ bash exercises/01-instalacion/check.sh
```

## Retos

*Dificultad: ⭐ aplica lo que acabas de ver · ⭐⭐ necesitas una opción nueva (búscala con `--help`) · ⭐⭐⭐ combina varias piezas o investiga.*

1. ⭐ ¿Cuánto ocupa tu instalación? Mide `~/.rustup` y `~/.cargo`.
2. ⭐ Abre el libro offline y busca el capítulo de *ownership*. ¿Qué número de capítulo es?
3. ⭐⭐ Instala la toolchain `beta` **sin** cambiar la de por defecto y ejecuta `rustc --version` con ella una sola vez.
4. ⭐⭐ ¿Qué targets hay disponibles? Cuenta cuántos y busca el de WebAssembly para navegadores.
5. ⭐⭐⭐ Instala Rust en tu **otra** máquina (o en una VM) siguiendo el paso 1 y pasa este `check.sh` allí. Anota qué cambió respecto a esta.

<details>
<summary>Pistas</summary>

- **1.** `du -sh`.
- **2.** `rustup doc --book`, o lee el índice.
- **3.** `rustup toolchain install`, y `cargo +beta` o `rustc +beta`.
- **4.** `rustup target list`; el de navegadores empieza por `wasm32`.

</details>

Soluciones en [`solution/`](solution/README.md).

## Limpieza

Nada que limpiar: Rust se queda instalado para el resto del taller. Si algún día quieres quitarlo por completo, `rustup self uninstall` borra `~/.rustup` y `~/.cargo` y deshace el cambio del `PATH`.
