<img src="docs/portada/portada.svg" width="100%" alt="Aprende haciendo: talleres prácticos en español. Un tablero de herramientas con una ficha por taller.">

# Talleres

Talleres prácticos en español para aprender herramientas de desarrollo e infraestructura **haciendo**. Cada ejercicio trae el comando exacto, la salida esperada y un script que verifica tu trabajo.

Están hechos para compartirse: síguelos por tu cuenta, impártelos con tu equipo o adáptalos.

## Elige un taller

### Redes y seguridad

| | Taller | Duración | Estado |
|---|---|---|---|
| <img src="docs/portada/redes-linux.svg" width="44" alt=""> | **[Redes Linux](redes-linux/README.md)**<br>Montas la red de una oficina: subredes, rutas, NAT, DHCP, DNS, IPv6, VLANs, OSPF y diagnóstico | ~10 h | disponible |
| <img src="docs/portada/seguridad-redes.svg" width="44" alt=""> | **[Seguridad de redes](seguridad-redes/README.md)**<br>Atacas y defiendes esa oficina: nmap, nftables, SSH, TLS, VPN, IDS y análisis de tráfico | ~13 h | disponible |

### Contenedores y automatización

| | Taller | Duración | Estado |
|---|---|---|---|
| <img src="docs/portada/podman.svg" width="44" alt=""> | **[Podman Lab](podman/README.md)**<br>Contenedores rootless, imágenes, redes, pods, Compose y servicios con systemd | ~5 h | disponible |
| <img src="docs/portada/seguridad-contenedores.svg" width="44" alt=""> | **[Seguridad de contenedores](seguridad-contenedores/README.md)**<br>Escanear imágenes, justificar excepciones, SBOM, firmas y mínimo privilegio | ~4–5 h | en construcción |
| <img src="docs/portada/n8n.svg" width="44" alt=""> | **[n8n: automatización](n8n/README.md)**<br>De los primeros flujos a operar el servicio, con una dependencia ficticia | ~10–12 h | en construcción |

### Programación

| | Taller | Duración | Estado |
|---|---|---|---|
| <img src="docs/portada/rust.svg" width="44" alt=""> | **[Fundamentos de Rust](rust/README.md)**<br>Tipos, ownership, errores, traits y una migración de Python a Rust | ~10–12 h | disponible |

### Trabajar con agentes de IA

| | Taller | Duración | Estado |
|---|---|---|---|
| <img src="docs/portada/ingenieria-agentes.svg" width="44" alt=""> | **[Ingeniería con agentes](ingenieria-agentes/README.md)**<br>Pruebas como contrato, skills, hooks, MCP, trabajo en paralelo y costo por tarea | ~8–10 h | disponible |
| <img src="docs/portada/html-agentes.svg" width="44" alt=""> | **[HTML efectivo con agentes](html-agentes/README.md)**<br>Pedir páginas para explorar, revisar y explicar, con un catálogo de 31 prompts | ~6 h | en construcción |
| <img src="docs/portada/fabrica.svg" width="44" alt=""> | **[Fábrica de software con agentes](fabrica/README.md)**<br>Spec, cola de tareas, revisión por riesgo y medición de resultados | ~10 h | en construcción |
| <img src="docs/portada/skills-agentes.svg" width="44" alt=""> | **[Skills que valen la pena](skills-agentes/README.md)**<br>Guía breve: ponytail, brainmaxxing, pstack, superpowers y los de interfaces, probados con y sin | ~1.5 h | disponible |

¿No sabes por dónde empezar? **Podman Lab** es la base de varios talleres, y **Redes Linux** solo pide saber moverte en la terminal. Lo que viene está en el [ROADMAP](docs/ROADMAP.md).

## Cómo usar un taller

Cada taller vive en su propia carpeta y se ejecuta desde ella. La portada de todos está en [`index.html`](index.html).

```console
$ git clone https://github.com/jesusrloza/workshops.git
$ cd workshops/podman
$ bash scripts/doctor.sh      # ¿está lista tu máquina?
$ xdg-open docs/index.html    # guía visual en el navegador
```

Si el texto cambia de tamaño de una página a otra, es el zoom: Chrome guarda uno distinto por cada archivo local. Vuelve al normal con `Ctrl+0` en esas páginas y elige el tamaño que prefieras en *Configuración → Aspecto → Zoom de la página*, que vale para todas.

## Estructura común

Todos los talleres siguen el mismo esqueleto, para que quien termina uno ya sepa moverse en el siguiente:

```text
<taller>/
├── README.md            ← portada: ruta de aprendizaje, requisitos, convenciones
├── docs/
│   ├── index.html       ← guía visual (generada)
│   ├── md/              ← conceptos, cheat sheet, troubleshooting
│   └── assets/          ← CSS, JS, diagramas
├── exercises/
│   └── NN-nombre/
│       ├── README.md    ← la guía del ejercicio (fuente de verdad)
│       ├── check.sh     ← verificación automática con pistas
│       └── solution/    ← soluciones de los retos
└── scripts/             ← doctor, cleanup, generador de docs
```

Principios:

- **Markdown es la fuente de verdad.** El HTML se genera y se puede leer offline (`file://`).
- **Cada paso muestra el comando y la salida esperada**, y explica el *porqué*.
- **Verificación automática** (`check.sh`) con pistas cuando algo falla.
- **Retos con soluciones** para practicar sin guía.
- **Limpieza** al final de cada ejercicio: el taller no deja basura en tu máquina.

## Herramientas compartidas (`_shared/`)

Lo que tienen en común todos los talleres vive en un solo sitio; cada taller lo llama desde sus `scripts/`:

```text
_shared/
├── build-docs.py      ← Markdown → HTML de un taller (lee <taller>/workshop.toml)
├── build-index.py     ← index.html de la raíz: la portada de todos los talleres
├── test-workshop.py   ← prueba un taller de punta a punta (comandos + check.sh)
├── new-workshop.sh    ← crea el esqueleto de un taller nuevo desde template/
├── lib/check.sh       ← check, title, summary y el modo --pre de los check.sh
├── diagrams.py        ← mini-librería para los diagramas SVG
├── icons.py           ← íconos Lucide (ISC) en SVG; los trazos viven en lucide.json
├── vendor-lucide.py   ← añade íconos a lucide.json desde @lucide/svelte
├── theme.py           ← paleta de [theme] y revisión de contraste
├── assets/            ← style.css, app.js y fonts/ (Atkinson Hyperlegible Next, OFL); se copian a <taller>/docs/assets/
└── template/          ← el esqueleto que copia new-workshop.sh
```

Colores: todos los talleres comparten los componentes; cada uno elige su paleta en `[theme]` de su `workshop.toml` (Podman, morado; Redes, azul cielo). El build revisa el contraste (WCAG) en claro y oscuro y se detiene si un par no llega. Cada taller genera `docs/diseno.html` con sus colores, el contraste y todos los componentes; se enlaza al pie de cada página. Los íconos de `workshop.toml` son nombres de Lucide (los disponibles están en `_shared/lucide.json`).

Taller nuevo: `bash _shared/new-workshop.sh mi-taller "Mi taller"`. Tras cambiar `_shared/assets/`, regenera cada taller (`python3 <taller>/scripts/build-docs.py`) para actualizar su copia.

## Documentación

- [ROADMAP](docs/ROADMAP.md) — talleres candidatos y mejoras transversales.
- [Revisión del taller de Podman v1](docs/revisiones/podman-v1.md) — áreas de mejora detectadas tras la primera edición.

## Participar

¿Un paso no funciona en tu máquina o algo no se entiende? [Abre un issue](https://github.com/jesusrloza/workshops/issues) con el taller, el ejercicio y la salida que obtuviste. Las correcciones y las ideas para talleres nuevos son bienvenidas.

## Créditos y licencia

[MIT](LICENSE). Las guías usan Atkinson Hyperlegible Next ([SIL OFL](_shared/assets/fonts/LICENSE-OFL.txt)) e íconos de [Lucide](https://lucide.dev) ([ISC](_shared/LICENSE-lucide.txt)). Los patrones de *HTML efectivo con agentes* parten de [html-effectiveness](https://thariqs.github.io/html-effectiveness/) ([Apache 2.0](html-agentes/LICENSE-html-effectiveness.txt)).
