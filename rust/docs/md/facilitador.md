# Guía del facilitador

> Para quien imparte el taller: preparación, tiempos y errores típicos.

## Público

Personas que ya programan (TypeScript, JavaScript o Python sobre todo) y saben poco de Rust. No hace falta saber C ni nada de memoria: el 00 lo cuenta. Sí hace falta soltura con la terminal (los ejercicios 00b de Podman o de Redes Linux cubren lo necesario).

## Preparación

- Pide que lleguen con `bash scripts/doctor.sh` en verde. La descarga de rustup son unos 300 MB y la instalación ocupa ~1,5 GB; en una red compartida, que lo hagan antes.
- Offline: tras instalar, todo funciona sin red hasta el ejercicio que añade dependencias (10, `clap`; 11, `regex`). Para esos, `cargo fetch` en casa o un `cargo vendor` preparado.
- Para el 11: `/usr/bin/time` (paquete `time` en Debian, Ubuntu y Fedora) y unos 100 MB libres para el log grande.
- Un editor con rust-analyzer en cada equipo. Es la herramienta que más acelera el aprendizaje: ver los tipos inferidos responde la mitad de las preguntas.

## Tiempos

| Ejercicio | Tiempo |
|---|---|
| 00 | 30 min (lectura y conversación: ¿qué migrarían ellos?) |
| 01 | 20 min (más si alguien instala en Windows sin WSL) |
| 02 | 30 min |
| 03 | 40 min |
| 04 | 40 min |
| 05 | 45 min (el más difícil: dejar tiempo para leer los errores en voz alta) |
| 06 | 45 min |
| 07 | 45 min |
| 08 | 50 min (el `diff` contra Python del final es un buen momento para hablar del 11) |
| 09 | 50 min |
| 10 | 50 min (necesita red para `clap`, o `cargo fetch` hecho antes) |
| 11 | 60 min (necesita red para `regex`; generar el log de un millón de líneas tarda unos segundos) |
| 12 | 45 min (más los retos, que dan para otra sesión) |

## Errores típicos

- **Ejecutar `cargo` fuera del proyecto** o los `check.sh` dentro de él. Insistir: `cargo` dentro de `lab/NOMBRE`, `check.sh` desde `rust/`.
- **Medir en `dev`.** Cualquier comparación de velocidad, siempre con `--release`.
- **Frustración con el compilador.** Enseñar a leer el error de arriba abajo (qué, dónde, `help:`) en el 02 ahorra mucho después. Y recordar que un error de compilación es un fallo que **no** llegó a producción.
- **Pelearse con el *borrow checker* a base de `.clone()`.** En el 05, antes de clonar, preguntar: ¿quién debe ser el dueño? Muchas veces basta con prestar (`&`) o con cambiar el orden de dos líneas (paso 8).
- **`unwrap` por todas partes.** En el 07, cada `unwrap` que escriban es una pregunta: ¿puede fallar con datos de fuera? Si sí, `?` y un error con contexto; si no, `expect` con lo que se esperaba.
- **Errores largos que asustan.** El E0283 del 08 enseña trozos de la biblioteca estándar: leer la primera línea y el último `help:`, y saltarse lo de en medio.
- **«El orden de mi `HashMap` cambió».** Es a propósito (08, paso 6). Si una prueba falla solo a veces, casi siempre es un orden que nadie fijó.
- **`len()` de un texto.** Sorprende a todos que cuente bytes. Es buen momento para hablar de UTF-8 y de por qué JS da otra cifra.
- **«Mi `Display` no imprime nada».** Falta el `?` o el `Ok(())` final, o usaron `println!` en lugar de `write!(f, …)` dentro de `fmt` (09).
- **«El `main` no ve mi función».** Todo es privado por defecto: `pub` en la función y en los tipos de su firma (10, paso 3).
- **«Rust es más lento que Python».** Casi siempre es *debug*. Y si en *release* tampoco gana por mucho, mirar la memoria y el algoritmo antes que el lenguaje (11, pasos 5 y 6).
- **Cambiar el oráculo para que la prueba pase.** En el 11 y el 12, si Rust y Python no coinciden, se arregla Rust o se apunta una diferencia conocida; el script de `referencia/` no se toca.
