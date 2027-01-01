# 00 · Conceptos

> Qué es Rust, qué problema resuelve, por qué tantos equipos están reescribiendo software en él y qué cuesta. Si ya programas en TypeScript o Python, esta página es el mapa del territorio.

**Tiempo:** 30 min de lectura · **Conceptos:** compilado frente a interpretado, *garbage collector*, seguridad de memoria, *ownership*, *zero-cost abstractions*, reescritura y reimplementación

## Rust en un párrafo

Rust es un lenguaje **compilado** (genera código máquina, como C, C++ o Go) que da **seguridad de memoria sin *garbage collector***. Empezó en 2006 como proyecto personal de Graydon Hoare, Mozilla lo patrocinó desde 2009 y la versión 1.0 salió en 2015. Desde 2021 lo cuida la Rust Foundation, de la que forman parte AWS, Google, Huawei, Microsoft y Mozilla. Lleva casi una década encabezando la encuesta de Stack Overflow como el lenguaje que más quieren seguir usando quienes ya lo usan.

La idea central: muchos de los errores que en otros lenguajes aparecen **en producción** (acceder a memoria liberada, dos hilos escribiendo el mismo dato, un `null` donde no se esperaba) en Rust son **errores de compilación**. El compilador es más exigente, y a cambio el programa que compila suele funcionar.

## Tres formas de gestionar la memoria

Todo programa pide memoria y en algún momento tiene que devolverla. Hay tres estrategias, y explican casi todo lo demás:

| Estrategia | Lenguajes | Ventaja | Precio |
|---|---|---|---|
| **A mano** (`malloc`/`free`) | C, C++ | control total, máxima velocidad | si te equivocas: fallos de memoria, la mayor fuente de vulnerabilidades graves |
| ***Garbage collector*** (GC) | JS/TS, Python, Go, Java, C# | cómodo: nunca piensas en liberar | pausas impredecibles, más memoria, un *runtime* que viaja con el programa |
| ***Ownership*** (propiedad) | Rust | la velocidad de C sin sus errores: el compilador decide **cuándo** liberar | aprender las reglas; el compilador rechaza código que otros lenguajes aceptan |

Las tres reglas del *ownership* (las trabajas en el 05):

1. Cada valor tiene **un único dueño** (una variable).
2. Cuando el dueño sale de su bloque `{ }`, el valor se libera. Automáticamente, sin GC.
3. Puedes **prestar** un valor sin dárselo a otro: muchos préstamos de solo lectura (`&x`) **o** uno solo que puede modificarlo (`&mut x`), nunca ambos a la vez.

La regla 3 es la que evita, ya en la compilación, que un dato cambie mientras alguien lo está leyendo: la base de las condiciones de carrera entre hilos.

## Por qué importa la seguridad de memoria

No es una preocupación académica. Las cifras que publicaron los propios fabricantes:

- **Microsoft**: alrededor del **70 %** de las vulnerabilidades que corrige cada año en sus productos son fallos de seguridad de memoria (2019).
- **Chromium** (Google Chrome): también cerca del **70 %** de sus fallos de seguridad graves (2020).
- **Android**: al escribir el código **nuevo** en lenguajes seguros (Rust y Kotlin), la proporción de vulnerabilidades de memoria bajó del **76 %** en 2019 al **24 %** en 2024, y por primera vez a **menos del 20 %** en 2025, sin reescribir el código viejo. Google calcula que su código en Rust tiene unas **1000 veces menos** vulnerabilidades de memoria por línea que el de C y C++.

Por eso agencias como la CISA y la NSA de Estados Unidos recomiendan desde 2023 que los fabricantes publiquen planes para migrar a lenguajes seguros en memoria. Rust es la opción natural cuando no se puede pagar un GC: sistemas operativos, navegadores, bases de datos, redes o herramientas que se ejecutan millones de veces.

## Quién lo usa, y para qué

| Dónde | Qué | Por qué Rust |
|---|---|---|
| Tu propia máquina | Ubuntu 25.10 cambió `coreutils` y `sudo` por versiones en Rust (`uutils` y `sudo-rs`) | seguridad: `sudo` corre como root |
| Linux | código en Rust dentro del kernel desde la 6.1 (2022), con drivers reales; en diciembre de 2025 dejó de ser «experimental» | drivers sin fallos de memoria |
| Git | partes en Rust desde la 2.49; activadas por defecto desde la 2.53, y obligatorias en Git 3.0 | seguridad y mantenimiento |
| Windows | partes del kernel (`win32kbase_rs.sys`) | lo mismo, en otro kernel |
| Cloudflare | Pingora, el proxy que sustituyó a NGINX en su red | rendimiento y menos fallos |
| AWS | Firecracker, las micro-VM de Lambda y Fargate | aislamiento seguro y arranque en milisegundos |
| Discord | el servicio de «mensajes leídos», antes en Go | el GC de Go provocaba picos de latencia cada pocos minutos |
| Figma | el servidor de edición multijugador, antes en TypeScript | rendimiento y memoria predecibles |
| fish shell | la versión 4.0, reescrita entera desde C++ | mantenimiento y seguridad |
| Herramientas de Python | `uv`, `ruff`, `pydantic-core`, `polars`, `cryptography` | 10 a 100 veces más rápidas que sus equivalentes en Python |
| Herramientas de JS/TS | SWC, Rspack, Turbopack, Biome, Oxc, Rolldown, Lightning CSS, Deno, Tauri | lo mismo, para el ecosistema de Node |

Puedes comprobar lo primero ahora mismo:

```console
$ ls --version | head -1
ls (uutils coreutils) 0.12.0
$ sudo --version | head -1
sudo-rs 0.2.14-1ubuntu4.2
```

(En otra distribución verás `ls (GNU coreutils)`: es la versión en C.)

Fíjate en las dos últimas filas: **las herramientas que usas a diario en Python y TS ya están escritas en Rust**. El patrón se repite: el lenguaje cómodo para escribir la aplicación, y Rust para la pieza que tiene que ser rápida, segura o pequeña.

## Por qué los equipos migran

1. **Rendimiento predecible.** Sin GC no hay pausas. El programa usa la memoria que necesita y la libera en cuanto deja de necesitarla.
2. **Menos memoria y menos máquinas.** Un servicio en Rust suele ocupar una fracción de lo que ocupa el mismo servicio en Node o Python. En la nube, eso se nota en la factura.
3. **Un único binario.** Sin intérprete, sin `node_modules`, sin entorno virtual. Copias un archivo y funciona (lo haces en el 02). Las imágenes de contenedor pasan de cientos de MB a unos pocos.
4. **«Si compila, funciona»** (casi siempre). No hay `null` (hay `Option`), no hay excepciones invisibles (hay `Result`), y un `match` que olvida un caso no compila. Refactorizar se vuelve seguro: el compilador te lleva a cada sitio que hay que cambiar.
5. **Concurrencia sin miedo.** Las condiciones de carrera son errores de compilación.
6. **Se integra con lo que ya tienes.** Puedes reescribir **una sola función** lenta y llamarla desde Python (PyO3), desde Node (napi-rs) o desde el navegador (WebAssembly). No hace falta reescribirlo todo.
7. **Herramientas de primera.** `cargo`, `rustfmt`, `clippy`, `cargo test` y la documentación vienen de serie y todo el mundo usa las mismas.

## La «oxidación»: por qué ahora

A reescribir o sustituir piezas de software por otras en Rust se le llama **oxidar** (*oxidize*: Rust significa «óxido»). El nombre viene de Mozilla: su proyecto *Oxidation* fue cambiando partes de Firefox escritas en C++ por Rust, y la primera grande, el motor de estilos CSS (*Stylo*), llegó en Firefox 57 (2017). No se reescribió el navegador: se cambiaron piezas, una a una.

Rust existe desde 2015. ¿Por qué la ola llega ahora? Porque coincidieron cinco cosas:

| Fuerza | Qué cambió |
|---|---|
| **Las cifras** | Microsoft, Chromium y Android publicaron que ~70 % de sus fallos graves eran de memoria, y Android demostró que escribir lo **nuevo** en Rust basta para bajarlos (arriba). |
| **La presión regulatoria** | La CISA y la NSA (2023) y la Casa Blanca (informe de febrero de 2024) pidieron a los fabricantes **planes de migración** a lenguajes seguros en memoria; la CISA puso como fecha el 1 de enero de 2026. En Europa, la Cyber Resilience Act hace al fabricante responsable de las vulnerabilidades de lo que vende. |
| **La prueba en casa ajena** | Proyectos que nadie toca a la ligera (el kernel de Linux, Windows, Git, `sudo` y `coreutils` en Ubuntu) ya aceptaron Rust. Eso quita el miedo a «¿y si el lenguaje no aguanta?». |
| **Las herramientas** | `uv`, `ruff`, Biome o Turbopack enseñaron a millones de personas de Python y JS que una herramienta en Rust puede ser 10 a 100 veces más rápida, sin que tengan que aprender Rust. |
| **La IA** | Traducir código es más barato con un asistente, y en Rust el compilador y las pruebas **revisan** lo que genera la IA: si no compila, no pasa. Lo ves en el tercer taller de la serie. |

**Oxidar no es reescribir todo.** Lo que funciona es lo que hicieron Firefox y Android: lo nuevo en Rust, y lo viejo se cambia por piezas cuando hay un motivo (un fallo de seguridad, un cuello de botella). En este taller haces eso a pequeña escala con el script de Python del hilo conductor; el segundo taller de la serie lleva ese mismo núcleo a Python, Node, el navegador y un contenedor sin reescribir lo demás.

## Lo que cuesta (y cuándo no usarlo)

Conviene saberlo antes de empezar:

- **La curva de aprendizaje es real.** Las primeras semanas el *borrow checker* rechaza código que en TS funcionaría. Es normal y pasa: los errores enseñan y, al tiempo, empiezas a diseñar como el compilador espera.
- **Compila despacio.** Un proyecto grande tarda en compilar desde cero; las compilaciones siguientes son incrementales y rápidas.
- **Más ceremonia.** Hay que decidir tipos, propiedad y manejo de errores que en Python se ignoran. Para un script de 20 líneas que corre una vez, Python sigue siendo mejor.
- **Prototipos y exploración de datos:** Python y sus notebooks ganan.
- **Una UI web:** TypeScript sigue siendo el lenguaje del navegador (Rust puede aportar módulos en WebAssembly para las partes pesadas).
- **Reescribir también rompe cosas.** En Ubuntu 25.10, el `date` de `uutils` ignoraba la opción `-r` (fecha de modificación de un archivo) y devolvía la fecha actual; las actualizaciones automáticas dejaron de ejecutarse hasta que salió el arreglo. Rust evita los fallos de memoria, no los de **compatibilidad**: una reimplementación necesita la batería de pruebas del original (por eso, en el 11, Python y Rust se comparan con una prueba diferencial).
- **El factor humano.** En proyectos grandes, la llegada de Rust ha generado roces entre quienes mantienen el código en C y quienes empujan Rust. Un segundo lenguaje es también un segundo conjunto de herramientas y de personas que hay que entender.

> 💡 **Un contraejemplo instructivo.** En 2025 Microsoft anunció que el nuevo compilador nativo de TypeScript (TypeScript 7) se escribía en **Go**, no en Rust. La razón: querían **portar** el código existente casi línea a línea, y su estructura (muchos objetos que se apuntan entre sí, liberados por un GC) encajaba de forma natural en Go. En Rust habrían tenido que rediseñar. Rust brilla cuando se puede diseñar para él, y no siempre es la mejor opción para traducir literalmente.

## Del mundo de TS y Python al de Rust

| En TS / Python | En Rust | Dónde lo ves |
|---|---|---|
| `npm` / `pip`, `uv` | `cargo` | 02 |
| `package.json` / `pyproject.toml` | `Cargo.toml` | 02 |
| `package-lock.json` / `uv.lock` | `Cargo.lock` | 02 |
| npmjs.com / PyPI | crates.io (cada paquete es un *crate*) | 10 |
| Prettier / Black | `rustfmt` (`cargo fmt`) | 02 |
| ESLint / Ruff | Clippy (`cargo clippy`) | 02 |
| `tsc --noEmit` / mypy | `cargo check` (y no es opcional) | 02 |
| `const` / variable normal | `let` / `let mut` | 03 |
| `number` / `int`, `float` | `u8`…`u64`, `i8`…`i64`, `f64` | 03 |
| `string` / `str` | `String` (propio) y `&str` (prestado) | 03, 05 |
| `null`, `undefined` / `None` | `Option<T>` | 03, 07 |
| `throw` / `raise` + `try` | `Result<T, E>` y el operador `?` | 07 |
| `interface`, `type` / clases, `Protocol` | `struct` + `trait` | 06, 09 |
| uniones discriminadas / `Enum` | `enum` con datos + `match` | 06 |
| `array.map().filter()` / comprensiones | iteradores: `.iter().map().filter().collect()` | 08 |
| genéricos `<T>` / `TypeVar` | genéricos `<T>` con límites de trait | 09 |
| `import` / `import` | `use`, `mod` | 10 |
| Jest, Vitest / pytest | `cargo test` | 03, 10 |
| *garbage collector* | *ownership* y *borrowing* | 05 |
| `async`/`await` (Node, asyncio) | `async`/`await` + un *runtime* (Tokio) | segundo taller |

## Reescribir, reimplementar e ingeniería inversa

«Migrar a Rust» puede significar cosas distintas:

| Qué | Partes de… | Ejemplo |
|---|---|---|
| **Reescritura** (*rewrite*) | tu propio código, que conoces y puedes leer | fish 4.0; el script de este taller |
| **Migración incremental** | tu código: se sustituye una pieza cada vez y conviven las dos | `pydantic-core` dentro de Pydantic; Android |
| **Reimplementación compatible** | el **comportamiento** documentado y observable de otro programa | `uutils` (las coreutils de GNU), `sudo-rs` |
| **Ingeniería inversa** | un programa del que **no** tienes el código: se analiza el binario, el protocolo o el formato | formatos de archivo o protocolos cerrados, por interoperabilidad |

El método que funciona en todos los casos es el mismo: **el programa original es el oráculo**. Se escriben pruebas que alimentan a los dos (el viejo y el nuevo) con las mismas entradas y comparan las salidas. `uutils` hace exactamente eso: ejecuta la batería de pruebas de GNU contra su versión en Rust. Tú harás lo mismo en este taller con el script de Python.

> ⚠️ **Lo legal importa.** Reescribir tu código o reimplementar un comportamiento público es legítimo. Descompilar un programa ajeno puede estar prohibido por su licencia, y copiar código con una licencia (por ejemplo GPL) en un proyecto con otra puede ser una infracción aunque lo «traduzcas» a otro lenguaje. Por eso `uutils` pide a quienes contribuyen que **no lean** el código fuente de GNU: solo su documentación y su comportamiento. Es lo que se llama diseño de *sala limpia* (*clean room*). En esta serie solo se reimplementa código propio o comportamiento público, y se respetan las licencias.

## El hilo conductor: un log de accesos

En [`referencia/logstats.py`](../../referencia/logstats.py) hay un script de Python de 50 líneas que resume el log de accesos de un servidor web: cuántas peticiones, cuántos bytes, qué porcentaje de errores y qué rutas se piden más. [`referencia/genera-log.py`](../../referencia/genera-log.py) genera logs sintéticos del tamaño que quieras (siempre los mismos para el mismo tamaño):

```console
$ python3 referencia/genera-log.py 1000 > lab/accesos.log
$ head -2 lab/accesos.log
10.0.0.51 - - [15/Dec/2026:10:00:00 +0000] "GET /static/app.js HTTP/1.1" 500 39055 "-" "curl/8.20"
10.0.3.208 - - [15/Dec/2026:10:00:01 +0000] "POST / HTTP/1.1" 200 22478 "-" "python-httpx/0.28"
$ python3 referencia/logstats.py lab/accesos.log --top 3
peticiones: 1000
inválidas:  0
ips únicas: 188
bytes:      27832201
errores:    150 (15.0 %)
top 3 rutas:
       136  /static/style.css
       132  /index.html
       127  /static/app.js
```

Cada ejercicio aporta una pieza: los tipos de cada campo (03), las funciones que lo procesan (04), la línea de log como `struct` y el estado como `enum` (06), los errores al leer (07), los contadores con `HashMap` (08)… Al final reescribes el script entero en Rust, compruebas que da **exactamente** la misma salida que el de Python y mides la diferencia con un log de un millón de líneas.

## La serie de Rust

Este es el primero de tres talleres. Los otros dos están en el [ROADMAP](../../../docs/ROADMAP.md):

1. **Rust desde TS y Python** (este): el lenguaje, de la instalación a la primera migración.
2. **Rust en producción**: el mismo núcleo como API web en un contenedor, como módulo de Python y en el **navegador** con WebAssembly, al estilo de las herramientas que procesan tus archivos sin subirlos a ningún servidor.
3. **Rust e IA**: migrar con un asistente de IA sin perder el control (pruebas de caracterización primero, el compilador como revisor), reimplementar una herramienta usando la original como oráculo, y llamar a modelos de lenguaje desde Rust.

## Glosario

Los términos del taller están en el [glosario](glosario.md).
