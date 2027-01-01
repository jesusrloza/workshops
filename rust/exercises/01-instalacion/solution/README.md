# Soluciones · 01

**1.**
```console
$ du -sh ~/.rustup ~/.cargo
1.9G	/home/ana/.rustup
21M	/home/ana/.cargo
```
Casi todo es `~/.rustup`: la toolchain y su documentación (con `rust-analyzer`, `rust-src` y un target extra, como al final del 02). `~/.cargo` crecerá cuando descargues dependencias: su caché es compartida por todos tus proyectos.

**2.** El capítulo 4, *Understanding Ownership*. Es el capítulo que más cuesta del libro y el que trabajas en el ejercicio 05.

**3.**
```console
$ rustup toolchain install beta --profile minimal
info: syncing channel updates for beta-x86_64-unknown-linux-gnu
info: latest update on 2026-12-13 for version 1.101.0-beta.6 (6e31388c6 2026-12-12)
info: downloading 3 components
  beta-x86_64-unknown-linux-gnu installed - rustc 1.101.0-beta.6 (6e31388c6 2026-12-12)
$ rustc +beta --version
rustc 1.101.0-beta.6 (6e31388c6 2026-12-12)
$ rustup show active-toolchain
stable-x86_64-unknown-linux-gnu (default)
$ rustup toolchain uninstall beta
info: toolchain beta-x86_64-unknown-linux-gnu uninstalled
```
`+beta` delante del subcomando (`cargo +beta build`, `rustc +beta`) elige la toolchain para **ese** comando. `--profile minimal` instala solo `rustc`, `cargo` y `rust-std`, sin documentación ni clippy.

**4.**
```console
$ rustup target list | wc -l
119
$ rustup target list | grep wasm32
wasm32-unknown-emscripten
wasm32-unknown-unknown
wasm32-wasip1
wasm32-wasip1-threads
wasm32-wasip2
wasm32-wasip3
wasm32v1-none
```
El de navegadores es `wasm32-unknown-unknown` (con `wasm-bindgen`). Los `wasip*` son para WebAssembly **fuera** del navegador (servidores, *plugins*). Se usan en el segundo taller de la serie.

**5.** Lo que suele cambiar: en macOS el enlazador sale de `xcode-select --install` y el target es `aarch64-apple-darwin`; en Windows sin WSL, el instalador ofrece las *Build Tools* de Visual Studio y el target es `x86_64-pc-windows-msvc`; en Fedora, `dnf install gcc`. Lo demás (`rustup`, `cargo`, este `check.sh` en Linux y macOS) es idéntico: esa es la ventaja de que todo el mundo use rustup.
