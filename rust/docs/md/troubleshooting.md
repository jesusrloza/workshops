# Troubleshooting

> Problemas frecuentes y cómo resolverlos. Antes de nada: `bash scripts/doctor.sh` y `bash exercises/NN-*/check.sh --pre`.

## `cargo: command not found` justo después de instalar

El instalador añadió `~/.cargo/bin` al `PATH` en `~/.bashrc` y `~/.profile`, pero solo para las terminales nuevas. Abre otra terminal o ejecuta `source ~/.cargo/env`. Si usas otra shell (zsh, fish), mira que su archivo de inicio cargue `~/.cargo/env` (fish: `~/.cargo/env.fish`).

## `error: linker 'cc' not found`

Falta el enlazador de C. Ubuntu/Debian: `sudo apt install build-essential`; Fedora: `sudo dnf install gcc`; macOS: `xcode-select --install`. Ver [01, antes de empezar](../../exercises/01-instalacion/README.md).

## `which cargo` apunta a `/usr/bin/cargo`

Tienes además el Rust de los paquetes de la distribución, normalmente más antiguo. Desinstálalo (`sudo apt remove rustc cargo`) o asegúrate de que `~/.cargo/bin` va **antes** en el `PATH`.

## `error: destination ... already exists` al hacer `cargo new`

El proyecto quedó de un intento anterior. Desde `rust/`: `rm -rf lab/NOMBRE`, o usa el que ya tienes.

## `could not find Cargo.toml in ... or any parent directory`

Estás fuera de la carpeta del proyecto. Los comandos `cargo run`, `check`, `build`, `test` se ejecutan dentro de `lab/NOMBRE`; los `check.sh`, desde `rust/`.

## El programa es lento

¿Lo compilaste con `--release`? El perfil `dev` no optimiza y puede ser de 10 a 100 veces más lento. Ver [02, paso 9](../../exercises/02-hola-cargo/README.md).

## El editor no muestra tipos ni errores

Falta `rust-analyzer` (la extensión en VS Code, o `rustup component add rust-analyzer rust-src`), o abriste la carpeta `rust/` en lugar de la del proyecto. rust-analyzer busca un `Cargo.toml`: abre `lab/NOMBRE` como carpeta del editor.

## `cargo add` o `cargo build` se queda en `Updating crates.io index`

No hay red, o un proxy la bloquea. Los ejercicios 10 y 11 descargan dependencias (`clap`, `regex`) una vez; después, `cargo build --offline` funciona sin red. Ver [10, paso 8](../../exercises/10-modulos/README.md).

## `/usr/bin/time: No such file or directory`

El `time` de bash no acepta `-f`; el 11 usa el programa `/usr/bin/time`. Instálalo: `sudo apt install time` (Debian/Ubuntu) o `sudo dnf install time` (Fedora). En macOS, `/usr/bin/time -l` da la memoria con otro formato.

## La prueba diferencial falla solo con algunos logs

Es para lo que sirve. Con `bash exercises/11-migracion/diferencial.sh --lineas LOG` ves qué líneas acepta un programa y rechaza el otro. Ver [11, paso 3](../../exercises/11-migracion/README.md).
