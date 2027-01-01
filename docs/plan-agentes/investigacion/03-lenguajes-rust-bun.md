# Lenguajes y runtimes en la era de los agentes: Rust, seguridad de memoria y Bun

> Investigación para el plan del curso «Ingeniería con agentes». Fecha: 17-12-2026. Todas las URL se abrieron al escribir esto. Nivel de fuente: **P** = primaria (quien lo hizo o lo publica oficialmente), **S** = secundaria (prensa, blogs de terceros).

## Resumen

1. Los datos de seguridad de memoria son sólidos: ~70 % de los fallos graves en Microsoft (2019) y Chromium eran de memoria. En Android bajaron de más del 70 % a menos del 20 % en 2025 al escribir lo nuevo en Rust.
2. CISA y la NSA piden lenguajes seguros en memoria. La guía *Product Security Bad Practices* pedía publicar una hoja de ruta antes de terminar 2025.
3. El kernel de Linux dejó de considerar Rust «experimental» (diciembre de 2025). Git hará Rust obligatorio en la 3.0. Ubuntu 25.10 trae sudo-rs y los coreutils de uutils por defecto.
4. La tesis «el compilador frena al agente» tiene defensores con datos: Bun («los errores del compilador son mejor bucle de realimentación que una guía de estilo») y GitHub Octoverse (94 % de los errores de compilación de los LLM son de tipos).
5. Matiz clave: el compilador no ve errores de lógica. En Bun, todos los fallos que encontró la revisión compilaban bien.
6. El caso más fuerte de 2026: Bun pasó de Zig a Rust en 11 días con agentes de Claude (535 000 líneas de Zig, ~165 000 USD en tokens, 100 % de las pruebas en verde).
7. No encontré una migración reciente de Go a Rust por picos del GC. Discord (2020) sigue siendo el caso canónico. Los casos recientes por GC vienen de la JVM: Aurora DSQL (Kotlin, 2025) y Bazel (Java, propuesta de noviembre de 2026).
8. Las reescrituras no siempre van a Rust: TypeScript 7 se portó a Go (10× más rápido) por el GC y las estructuras cíclicas. Prisma dejó su motor de Rust por TypeScript.
9. ArtCraft es una suite de apps creativas en Rust (egui y wgpu), escrita casi entera con Claude Code. Sirve de ejemplo y de advertencia: hay mucha cobertura y poca profundidad.
10. Bun es de Anthropic desde diciembre de 2025 y es el runtime de Claude Code. Bun 1.4 (agosto de 2026) es la primera versión en Rust y pasa ~97 % de las pruebas de Node en los módulos principales.

---

## 1. Seguridad de memoria: los datos

| Fuente | Dato | Fecha | Nivel |
|---|---|---|---|
| Microsoft MSRC, Gavin Thomas, [*A proactive approach to more secure code*](https://www.microsoft.com/en-us/msrc/blog/2019/07/a-proactive-approach-to-more-secure-code) | ~70 % de las vulnerabilidades a las que Microsoft asigna un CVE cada año son de seguridad de memoria | 16-07-2019 | P |
| Chromium, [*Memory safety*](https://www.chromium.org/Home/chromium-security/memory-safety/) | ~70 % de los fallos de severidad alta o crítica son de memoria (912 fallos desde 2015) | sin fecha en la página | P |
| Google, Jeff Vander Stoep, [*Rust in Android: move fast and fix things*](https://blog.google/security/rust-in-android-move-fast-fix-things/) | En 2025 los fallos de memoria bajan del 20 % del total por primera vez. Rust: ~0,2 vulnerabilidades por millón de líneas frente a ~1000 en C/C++ (más de 1000× menos). En cambios medianos y grandes, Rust tiene ~4× menos *rollbacks*, ~25 % menos tiempo de revisión y ~20 % menos revisiones. ~4 % del Rust está en bloques `unsafe`. Un desbordamiento en CrabbyAVIF (CVE-2025-48530) se arregló antes de publicarse | 13-11-2025 | P |
| CISA y otras agencias, [*The Case for Memory Safe Roadmaps*](https://www.cisa.gov/case-memory-safe-roadmaps) | Pide a los fabricantes que publiquen una hoja de ruta hacia la seguridad de memoria. Dato citado: dos tercios de las vulnerabilidades en lenguajes inseguros son de memoria | dic-2023 | P |
| CISA y FBI, [*Product Security Bad Practices*](https://cisa.gov/resources-tools/resources/product-security-bad-practices), v2.0 | «Para productos existentes, publicar una hoja de ruta de seguridad de memoria antes de terminar 2025.» La v1.0 (octubre de 2024) decía 1-1-2026. Es voluntaria | 17-01-2025 | P |
| CISA y NSA, [*Memory Safe Languages: Reducing Vulnerabilities…*](https://www.cisa.gov/news-events/alerts/2025/06/24/new-guidance-released-reducing-memory-related-vulnerabilities) | Los lenguajes seguros en memoria son «la mitigación más completa» para esta clase de fallos. Repasa los obstáculos para adoptarlos | 24-06-2025 | P |
| LWN, Jonathan Corbet, [*The (successful) end of the kernel Rust experiment*](https://lwn.net/Articles/1049831/) | En el Maintainers Summit se acordó que Rust en el kernel «ya no es experimental» | 10-12-2025 | S (crónica fiable) |
| The Register, Simon Sharwood, [sobre Galen Hunt (Microsoft)](https://www.theregister.com/2025/12/24/microsoft_rust_codebase_migration) | «Mi objetivo es eliminar cada línea de C y C++ de Microsoft para 2030». La meta es «1 ingeniero, 1 mes, 1 millón de líneas», con IA y algoritmos. Después aclaró: «Windows NO se está reescribiendo en Rust con IA», es un proyecto de investigación | 24-12-2025 | S |

**Para el curso:** la cifra del 70 % es de 2019 y se repite mucho. El dato de Android es más útil porque muestra el efecto: solo el código **nuevo** se escribe en Rust, y aun así la proporción cae.

## 2. ¿Un compilador estricto frena los errores de los agentes?

### Quién lo defiende

- **Bun (Jarred Sumner, Anthropic).** En [*Rewriting Bun in Rust*](https://bun.sh/blog/bun-in-rust) (08-07-2026, P): «Compiler errors are a better feedback loop than a style guide» y «arreglar el proceso que genera el código en vez de arreglar el código a mano». Al partir el proyecto en *crates* salieron ~16 000 errores de compilación, que se usaron **como cola de trabajo** para los agentes. Detalle en el §6.
- **GitHub Octoverse 2025** ([P](https://github.blog/news-insights/octoverse/octoverse-a-new-developer-joins-github-every-second-as-ai-leads-typescript-to-1/), 28-10-2025). TypeScript pasa a ser el lenguaje más usado en GitHub (agosto de 2025). Lo atribuyen en parte a que los lenguajes tipados «hacen más fiable el código asistido por agentes» y citan un estudio de 2025: el 94 % de los errores de compilación generados por LLM eran fallos de tipos.
- **Anders Hejlsberg** ([GitHub Blog, Aaron Winston](https://github.blog/developer-skills/programming-languages-and-frameworks/typescripts-rise-in-the-ai-era-insights-from-lead-architect-anders-hejlsberg), 06-11-2025, S con citas). Para él, la IA escribe mejor un lenguaje cuanto más lo ha visto. Para traducir medio millón de líneas, recomienda pedirle a la IA **un programa traductor determinista** en vez de la traducción directa. Su idea: «encajonar los flujos de IA con justo la determinación necesaria».
- **Investigación.**
  - [Mündler et al., *Type-Constrained Code Generation*](https://arxiv.org/abs/2504.09246) (ETH, abril de 2025, P): decodificar con restricciones de tipos reduce los errores de compilación a menos de la mitad.
  - [*Generative Compilation*](https://arxiv.org/abs/2607.13921) (Mündler-Sasahara, Venev, Song, Vechev, He, julio de 2026, P): da realimentación del compilador de Rust **mientras** se genera el código, no al final.
  - [Weiss et al.](https://arxiv.org/abs/2512.02567) (Bosch, C→Rust, diciembre de 2025, P): con bucles de compilación y equivalencia, «las diferencias entre modelos se reducen».
- **ArtCraft (Brandon Thomas).** En su charla ([Latent Space](https://latent.space/p/artcraft/), 12-11-2026, S) dijo: «Rust fue probablemente esencial para el éxito del producto» y «tus agentes lo manejarán bien», aunque el ingeniero no sepa Rust. Recomienda dejar a los agentes las apps de escritorio y los juegos, pero mantener humanos en backend, migraciones de esquema y diseño de APIs.

### Matices y contraargumentos

- **El compilador no ve la lógica.** En Bun, todos los fallos que encontró la revisión adversaria compilaban: un *use-after-free* en `uv_close`, un `nsec` negativo o un `unwrap_or` que entraba en pánico. Hubo además 19 regresiones del port, por ejemplo un `debug_assert!` con efecto secundario que desaparece en *release*.
- **Restringir no siempre ayuda.** [*When Constraints Backfire*](https://arxiv.org/abs/2606.21619) (Biagiola et al., junio y diciembre de 2026, P): si el restrictor rechaza programas válidos, la corrección funcional cae hasta un 81 %. Si es completo, mejora hasta un 54 %. Lo que importa es el alineamiento, no restringir por restringir.
- **`unsafe` y FFI siguen siendo frontera.** Bun tiene ~13 000 `unsafe` (~4 % del código). FORGE Lab de Microsoft ([Yechan Bae](https://www.microsoft.com/en-us/security/blog/2026/11/09/forge-lab-uses-agentic-tools-to-identify-memory-safety-issues-in-rust/), 09-11-2026, P) encontró con agentes fallos de seguridad de memoria en la biblioteca estándar de Rust. Algunos se disparan desde código seguro, por ejemplo `str::replace` con un `Pattern` propio.
- **Traducir no es revisar.** Andrew Kelley, creador de Zig ([blog](https://andrewkelley.me/post/my-thoughts-bun-rust-rewrite.html), 09-07-2026, P de la crítica), pregunta por qué una batería de pruebas que no atrapó los fallos en Zig atraparía los de un millón de líneas de Rust sin revisar. También atribuye parte de la mejora a LTO, que Zig ya tenía. [The Register](https://www.theregister.com/devops/2026/07/14/zig-creator-calls-buns-claude-rust-rewrite-unreviewed-slop/5270743) (Joab Jackson, 14-07-2026, S) lo resume como «slop sin revisar».
- **Los propios proyectos de Rust desconfían.** Según la búsqueda, `rust-lang/rust` restringió en 2026 las contribuciones hechas con LLM. **No pude abrir la fuente** (ver «Dudas»).

**Conclusión para el curso:** el compilador es una **puerta barata y determinista**, no un revisor. El patrón que funciona es este: compilador + Clippy + pruebas independientes del lenguaje (oráculo) + revisión adversaria + fuzzing o pruebas diferenciales.

## 3. De Go a Rust por las pausas del GC

- **Discord, Read States** ([P](https://discord.com/blog/why-discord-is-switching-from-go-to-rust), Jesse Howarth, 04-02-2020). Go 1.9.2 forzaba un GC al menos cada 2 minutos. Ese GC recorría una caché LRU enorme y producía picos de latencia y CPU. Ni Go 1.8–1.10 ni reducir la caché lo arreglaron: con caché pequeña subía el p99 por las lecturas a la base de datos. La versión en Rust no tenía picos y, ya optimizada, ganó en latencia, CPU y memoria. Después subieron la caché a 8 millones de entradas. Ojo: el post solo da las latencias en gráficas. Las cifras como «95 ms → 5 ms» que circulan vienen de blogs secundarios y no las pude verificar.
- **No encontré el caso reciente de Go a Rust por picos del GC** que recuerda el usuario. Candidatos parecidos (verificados):
  - **Amazon Aurora DSQL** ([P](https://www.allthingsdistributed.com/2025/05/just-make-it-scale-an-aurora-dsql-story.html), Werner Vogels con Niko Matsakis y Marc Bowes, 27-05-2025). Pasaron de **Kotlin/JVM** a Rust. Kotlin, tras años de ajustes, daba ~2000–3000 TPS; la primera versión en Rust, hecha por desarrolladores de Java novatos, ~30 000 TPS. El motivo de fondo era la **latencia de cola**: con muchos hosts, casi toda transacción se topa con alguna pausa. Con todo en Rust, el p99 quedó cerca del p50. Reconocen la curva: «con Rust la resaca va primero».
  - **Bazel, «Project Skymetal»** ([issue #32824](https://github.com/bazelbuild/bazel/issues/32824), 19-11-2026, P). Proponen portar Bazel de **Java** a Rust por el coste de CPU y pausas del GC, el sobrecoste por objeto y el arranque de la JVM. Objetivos: −50 % de RSS pico y −25 % de CPU. Descartan Go porque «aún tiene sobrecoste de GC en montículos grandes». El port es incremental, con la versión en Java como oráculo.
  - **Grab, Counter Service** ([P](https://engineering.grab.com/counter-service-how-we-rewrote-it-in-rust), 20-06-2025). Este sí va **de Go a Rust**, pero no por picos: a 1000 QPS, Go usaba 20 núcleos y Rust 4,5 (~70 % de ahorro). El p99 quedó **igual o algo peor**. Lecciones: no traducir línea a línea, y el borrow checker cuesta menos que *async*.
- **Contrapeso.** Un servicio con GC moderno y poca presión de memoria puede no tener ningún problema. El ejercicio del curso debe **medir**, no suponer.

## 4. Reescrituras notables

| Proyecto | Qué | Datos y fuente |
|---|---|---|
| **Compilador de TypeScript → Go** | TypeScript 7.0 estable el 08-07-2026 | [Anuncio](https://devblogs.microsoft.com/typescript/announcing-typescript-7-0/) (Daniel Rosenwasser, P): build de VS Code 125,7 s → 10,6 s (11,9×) y 6–26 % menos memoria. Sale sin API programática (llegará en la 7.1). **Por qué Go:** [*Why Go?*](https://github.com/microsoft/typescript-go/discussions/411) (Ryan Cavanaugh, 05-03-2025, P): es un **port**, no una reescritura; Go se parece al código existente, tiene GC (el coste es pequeño en un compilador) y recorre bien grafos y árboles polimórficos. Los lenguajes que obligan a repensar la memoria encajan peor |
| **uv / Ruff** (Astral) | Herramientas de Python en Rust | [uv](https://astral.sh/blog/uv) (Charlie Marsh, 15-02-2024, P): 8–10× más rápido que pip sin caché y 80–115× con caché. OpenAI [anunció la compra de Astral](https://openai.com/index/openai-to-acquire-astral) (19-03-2026, P) para Codex |
| **Rolldown / Oxc** (VoidZero) | Empaquetador en Rust dentro de Vite | [Vite 8](https://vite.dev/blog/announcing-vite8) (12-03-2026, P): Rolldown sustituye a esbuild y Rollup, con builds «hasta 10–30× más rápidos». Linear pasó de 46 s a 6 s |
| **fish 4.0** | De C++ a Rust por partes («Fish of Theseus») | [Blog](https://fishshell.com/blog/rustport/) (28-12-2024, P): ~57 000 líneas de C++ → ~75 000 de Rust en casi 2 años, con el shell funcionando en cada paso. Motivos: herramientas, `Send`/`Sync` y atraer contribuidores. Costes: perdieron Cygwin, la localización se complicó y algún `unwrap()` hizo saltar pánicos. [Beta](https://fishshell.com/blog/fish-4b/) el 17-12-2024 |
| **Git** | Rust obligatorio en 3.0 | [BreakingChanges](https://git-scm.com/docs/BreakingChanges.html) (P): Rust opcional desde 2.49, activado por defecto en 2.55 y obligatorio en 3.0. Habrá una versión LTS antes de la 3.0 y se puede aplazar si afecta mucho a las distribuciones |
| **Ubuntu: uutils y sudo-rs** | Por defecto en 25.10 | [Propuesta](https://discourse.ubuntu.com/t/carefully-but-purposefully-oxidising-ubuntu/56995) (12-03-2025, P): el motivo es la resiliencia, no la velocidad; `oxidizr` permite volver atrás. **Lección:** un fallo en `date -r` de rust-coreutils [rompió las actualizaciones automáticas](https://discourse.ubuntu.com/t/enabling-updates-on-ubuntu-25-10-systems/70773) (23-10-2025, P). Es seguro en memoria, pero no compatible en comportamiento |
| **Prisma (al revés)** | Del motor en Rust a TypeScript | [Blog](https://www.prisma.io/blog/from-rust-to-typescript-a-new-chapter-for-prisma-orm) (Jon Harrell, 30-01-2025, P): había que saber Rust **y** TS para contribuir, hacía falta un binario por SO y versión de OpenSSL, no funcionaba en el *edge* y había que serializar entre lenguajes |
| **C → Rust con LLM** | DARPA TRACTOR, Google giflib, IFP | [TRACTOR](https://www.darpa.mil/research/programs/translating-all-c-to-rust) (P): combina análisis estático y dinámico con LLM; lo evalúa [MIT Lincoln Lab](https://www.ll.mit.edu/tractor) (P), con baterías cada 6 meses y proyectos hito (Perlin, SPHINCS). [InfoQ](https://infoq.com/news/2026/09/c-rust-rewrite/) (Olimpiu Pop, 27-09-2026, S): Google tradujo giflib (~3000 líneas) con Gemini; el FFI generado era incorrecto y lo arreglaron humanos. Validaron con 30 millones de GIF y 6 días de fuzzing diferencial. [IEEE Spectrum](https://spectrum.ieee.org/ai-code-rust-great-refactor) (Edd Gent, 28-01-2026, S): la propuesta «Great Refactor» (100 millones de líneas para 2030, 100 millones de USD). La IA traduce bien programas de menos de 1000 líneas, y de hasta 5000 con supervisión |

## 5. ArtCraft

- **Qué es.** [storytold/artcraft](https://github.com/storytold/artcraft) (P, ~43 900 estrellas, MIT o Apache-2.0) se presenta como «el IDE para artistas»: imagen y vídeo con IA (composición 2D, escena 3D y modelos en la nube como Grok, Midjourney o Sora). Según su [README](https://raw.githubusercontent.com/storytold/artcraft/HEAD/README.md), forma parte de una familia de «Crafting Apps»: PhotoCraft, FilmCraft, CADCraft, GridCraft… El repo lista 21.
- **Stack.** Según su [AGENTS.md](https://raw.githubusercontent.com/storytold/artcraft/HEAD/AGENTS.md) (P), la app publicada usa **Tauri + React/Vite**, y la nueva (`artcraft-native/`) es **Rust con egui**. La regla 11 dice: «las apps DEBERÍAN ser solo Rust: sin JS/TS escrito a mano, ni Tauri, ni Electron, ni webview». En el [AGENTS.md de PhotoCraft](https://github.com/storytold/photocraft/blob/main/AGENTS.md) (P) ves egui/eframe + wgpu, `unsafe` prohibido en el workspace, `clippy -- -D warnings` obligatorio, `cargo xtask parity` para medir la paridad y la regla «no informes como pasada una comprobación que no se ejecutó».
- **Cómo se hizo.** [Techaeris](https://techaeris.com/2026/10/07/artcraft-launches-7-open-source-creative/) (07-10-2026, S): 7 apps «enteramente en Rust», 6 de ellas compilan a WebAssembly. [SysKB](https://syskb.com/artcraft-claude-code-rust/) (15-10-2026, S): Claude Code «vanilla» con Opus 5.5. Un commit «one-shot» de PhotoCraft añadió 42 241 líneas. CADCraft: ~51 000 líneas en ~11,5 horas-agente. [Jacar](https://jacar.es/en/artcraft-crafting-apps-open-source-rust/) (13-10-2026, S, con pruebas propias): PhotoCraft y PdfCraft están en «alpha temprana», el resto «en desarrollo». Las versiones de PhotoCraft fueron de 0.1.0 a 0.8.2 en 10 días.
- **Para el curso:** sirve de ejemplo de **interfaz pensada para agentes**: el mismo comando por GUI, CLI, JSON y MCP. También muestra que hay que **medir la paridad con una herramienta, no a ojo**. El propio autor habla de ~60 % de paridad y de que «la CI se cae». Es un buen caso para discutir que la cobertura rápida no es profundidad.

## 6. Bun

- **Adquisición.** [Anthropic](https://www.anthropic.com/news/anthropic-acquires-bun-as-claude-code-reaches-usd1b-milestone) (P, diciembre de 2025; Wikipedia la fecha el 2-12-2025) compró Bun. Bun sigue siendo MIT. Claude Code se distribuye como ejecutable de Bun, y la colaboración dio lugar a su instalador nativo. Bun tenía más de 7 millones de descargas al mes.
- **Reescritura en Rust** ([P](https://bun.sh/blog/bun-in-rust), 08-07-2026):
  - Motivo: Bun mezcla valores de JS con GC y memoria manual, lo que provocaba *use-after-free*, dobles liberaciones y fugas (13 arreglos solo en la 1.3.14).
  - Método: port mecánico con Claude Code (un modelo previo a su lanzamiento), con un ciclo *implementar → revisión adversaria → aplicar*. Hasta ~64 agentes en paralelo en 4 *worktrees*. Antes, ~3 h de plan (`PORTING.md` y `LIFETIMES.tsv`).
  - Números: del 3 al 14 de mayo; 535 496 líneas de Zig y +1 009 272 de diff; ~165 000 USD a precio de API. Sin saltar ni borrar ninguna prueba (~60 600 pruebas en Linux x64) en 6 plataformas. Además Miri, LeakSanitizer y fuzzing continuo.
  - Resultados: la fuga de `Bun.build()` pasó de 6745 MB a 609 MB tras 2000 builds; binario ~20 % más pequeño; 2–5 % más rápido. Claude Code arranca ~10 % antes en Linux.
  - Reglas para los agentes que vale la pena copiar: nada de `git stash`, `git reset` ni `cargo` dentro de los bucles de agentes. Y «si necesitas un párrafo para justificar el apaño, el código está mal».
- **Versiones.** Bun 1.4 ([P](https://bun.sh/blog/bun-v1.4), 20-08-2026) es la primera versión en Rust: +1517 pruebas de Node que pasan, 5× menos CPU en reposo y Claude Code con la mitad de CPU (p99 del 24 % al 10 %). La última que vi es la [1.4.5](https://bun.sh/blog) (19-11-2026, de seguridad).
- **Compatibilidad con Node** ([docs](https://bun.sh/docs/runtime/nodejs-compat), P, frente a Node 26). Completos: `fs`, `http`, `net`, `stream`, `zlib`, `vm`… Parciales: `crypto` (faltan curvas por BoringSSL), `async_hooks` (`createHook` es un stub), `worker_threads`, `tls`, `node:test`. Sin implementar: `sea`.
- **Node también avanza.** Ejecuta TypeScript sin flags: [*type stripping*](https://nodejs.org/api/typescript.html) es estable desde la 24.12/25.2 (P). Pero no comprueba tipos, ignora `tsconfig` y no admite `enum` ni `.tsx`. **Deno** sigue en la rama 2.x (no lo verifiqué a fondo).
- **Cuándo elegir Bun:**
  - **Sí:** proyectos nuevos de TS donde importan el arranque, la instalación y las herramientas en uno (runtime, gestor de paquetes, tests y bundler), CLIs distribuidas como un solo binario (`bun build --compile`), y equipos que usan Claude Code.
  - **Con cuidado:** dependencias que usan `async_hooks.createHook`, criptografía poco común o módulos nativos.
  - **Node:** cuando se necesite el comportamiento de referencia o LTS largos.
  - Bun 1.4 es muy reciente y su código en Rust es muy joven: conviene fijar versiones.

## 7. Cuándo NO conviene Rust y cómo elegir lenguaje con agentes

**Señales en contra (con fuente):**
- **Tiempos de compilación:** siguen «cerca de lo más alto» de los problemas según la [encuesta 2025 del proyecto Rust](https://blog.rust-lang.org/2026/03/02/2025-State-Of-Rust-Survey-results) (02-03-2026, P). Con agentes pesa doble, porque el bucle compilar–corregir se repite cientos de veces. Kelley echa en falta en el post de Bun los tiempos de compilación tras la reescritura.
- **Estructuras cíclicas y ports fieles:** son el argumento de TypeScript→Go.
- **Ecosistema, despliegue y contribuidores:** el caso Prisma.
- **Curva y equipo:** Aurora DSQL habla de semanas peleando con el compilador y del coste de ser «el único equipo de Rust» en una organización de Java. Grab dice que *async* fue lo difícil.
- **Prototipos y CRUD:** Thomas (ArtCraft) deja el backend y las migraciones a humanos. El plano de control de DSQL empezó en Kotlin.

**Criterios para elegir lenguaje si el código lo escriben sobre todo agentes:**
1. ¿Hay un **verificador barato y determinista**? Compilador con tipos fuertes, linter estricto, pruebas rápidas. Cuanto más fuerte, mejor encaja con el agente.
2. ¿Hay un **oráculo**? Una suite de pruebas independiente del lenguaje o la versión anterior para hacer pruebas diferenciales. Sin oráculo, no conviene migrar.
3. ¿Cuánto material ve el modelo? Los lenguajes populares rinden más (Hejlsberg).
4. ¿Qué cuesta el ciclo? El tiempo de compilación por iteración, multiplicado por el número de iteraciones del agente.
5. ¿El problema es de **cola de latencia o de memoria**? Rust o un lenguaje sin GC. ¿Es de **lógica de negocio que cambia mucho**? TS, Go o Python con tipos.
6. ¿Quién **revisa**? Si nadie en el equipo lee Rust, el código generado es deuda (Triplett y Ji en IEEE Spectrum).

---

## Qué debería enseñar el curso

**Cómo encaja con el repo.** 9a ya enseña el lenguaje y una migración Python→Rust con prueba diferencial. 9c ya planea «migrar con IA», caracterización e implementación con oráculo. Para no duplicar, este curso **no enseña Rust**: enseña a **decidir y verificar**. Los ejercicios usan `logstats` de 9a como material y remiten a 9b/9c para profundizar.

Propuesta de lecciones (cada una con un `check.sh` verificable):

1. **«Los números de la seguridad de memoria»** (conceptual, 30 min). Leer Android 2025 frente a MSRC 2019 y explicar por qué basta con escribir lo nuevo en un lenguaje seguro. Check: un cuestionario corto con las cifras y su fuente.
2. **Medir la cola, no la media.** Dos servicios mínimos que mantienen una caché grande en memoria: uno en Go y otro en Rust (Axum), en contenedores de Podman. Carga con `oha` o `wrk2` y se reportan p50, p99 y p99.9. En Go se repite con `GOGC` y `GOMEMLIMIT` distintos y con `GODEBUG=gctrace=1`. Check: un script que extrae el p99 de ambos y comprueba que el informe del alumno explica la diferencia, **sea cual sea**. Es posible que Go moderno no tenga picos, y esa también es una lección. Se hace en un entorno aislado, con recursos `rl-*` o del taller.
3. **Dejar que el compilador frene al agente.** Se pide a un agente que porte un módulo pequeño de Python a Rust con dos reglas: `#![forbid(unsafe_code)]` y `clippy -D warnings`. Se registran cuántos errores de compilación salieron y cuántos `clone()` y `unwrap()` añadió. Check: compila, Clippy limpio, prueba diferencial en verde y un contador de `unwrap()` por debajo de un umbral.
4. **Lo que el compilador no ve.** Se siembra un fallo de lógica que compila (al estilo del `debug_assert!` con efecto secundario de Bun). Check: la prueba de caracterización lo detecta y `cargo build` no.
5. **Port con oráculo y revisión adversaria.** Un mini «Bun en pequeño»: archivo `PORTING.md`, un agente implementa, otro revisa **solo el diff** y la suite original actúa de árbitro. Check: el 100 % de las pruebas del oráculo pasan sin borrar ninguna (`git diff --stat tests/` vacío). Esto encaja con el módulo 03 de 9c: aquí se ve la orquestación y allí la técnica.
6. **Elegir runtime de JS/TS.** El mismo servicio pequeño con Node (con *type stripping*) y con Bun: arranque, instalación, `bun build --compile` y un módulo que falla en Bun (por ejemplo `async_hooks.createHook`). Check: una tabla de tiempos generada por el script y una decisión razonada. Enlaza con el borrador `elysia-lab` del ROADMAP.
7. **Debate guiado: ¿reescribir?** Se comparan TypeScript→Go, Prisma Rust→TS, Bun Zig→Rust y Ubuntu uutils (con el fallo de `date`). El alumno rellena la lista de criterios del §7 para un proyecto propio.

## Dudas y cosas que no pude verificar

- **El caso reciente de Go a Rust por picos del GC** que recuerda el usuario: no lo encontré. Los blogs secundarios repiten Discord con cifras que no coinciden entre sí. Los casos recientes verificados por GC son de la JVM (Aurora DSQL, Bazel). Grab sí es Go→Rust, pero por coste y no por latencia. Vale la pena preguntar al usuario si se refiere a uno de estos o a Bun, que mezcla GC y memoria manual.
- **Android en 2019 (76 %):** solo lo vi en un resumen de búsqueda. El post de 2025 da la gráfica, pero no la cifra exacta de 2019.
- **Primer CVE de Rust en el kernel (CVE-2025-68260, Binder):** la búsqueda indica que es una condición de carrera dentro de un bloque `unsafe`, publicada el 16-12-2025. La página del NVD no cargó y no lo verifiqué.
- **Política de LLM en `rust-lang/rust`:** el artículo de socket.dev no cargó.
- **Biome v2 y Oxc:** no pude abrir sus blogs. El anuncio de Vite 8 no dice en qué lenguaje está Oxc.
- **Post original de Microsoft sobre el port nativo de TS** (marzo de 2025) y la entrevista de The New Stack: no cargaron. Uso la discusión #411 y el anuncio de TS 7.
- **ArtCraft:** el número de apps varía según la fuente (7, 13, 21) porque la suite crece. La afirmación de «sala limpia» es del autor y nadie la ha auditado. No pude abrir Ars Technica.
- **Bun:** el post da dos cifras de commits (6502 y 6778). La fecha de la adquisición es 2 o 3 de diciembre de 2025 según la fuente. La crítica de Kelley incluye acusaciones personales que dejé fuera a propósito.
- **Deno:** solo vi resúmenes (2.7 y 2.9 en 2026). No abrí las notas oficiales.
- **Benchmarks de Go frente a Rust de 2026** (pasarelas de inferencia, Green Tea GC): solo resúmenes de búsqueda, de calidad dudosa. Por eso el ejercicio 2 pide medir en vez de citar.
