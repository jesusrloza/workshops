# 🧩 HTML efectivo con agentes

> Documentación y planes que se leen. Aprende a pedirle a tu agente un solo archivo HTML (para explorar opciones, revisar un PR, dibujar un diagrama, explicar un concepto, reportar o editar) en vez de un muro de markdown, y a juzgar lo que te entrega.

**Estado:** en construcción (fase 11). Hechos del 00 al 05. Ya disponible: el **[catálogo](catalogo/index.html)**, con 31 tipos de pedido, cada uno con su miniatura, para qué sirve, cuándo no usarlo, sus piezas y el prompt para copiar.

## Requisitos

- Un agente de código (Claude Code u otro) y un navegador. No hay que instalar nada más.
- No depende de otros talleres. Los de la serie *Ingeniería con agentes* enlazan aquí cuando conviene pedir una página.

## Cómo usarlo

```console
$ cd html-agentes
$ xdg-open catalogo/index.html   # el catálogo: copia el prompt que necesites
$ xdg-open docs/index.html       # la guía del taller
```

## Ruta

| # | Módulo | Familias del catálogo |
|---|---|---|
| 00 | [Por qué HTML](docs/md/00-conceptos.md) | — |
| 01 | [Explorar opciones](exercises/01-explorar/README.md) | Explorar y planear |
| 02 | [Revisar un cambio](exercises/02-revisar/README.md) | Revisar y entender código |
| 03 | [Entender código](exercises/03-entender/README.md) | Revisar y entender código |
| 04 | [Diagramas e ilustraciones](exercises/04-diagramas/README.md) | Diagramas e ilustraciones |
| 05 | [Prototipos y animación](exercises/05-prototipos/README.md) | Prototipar, Diseñar |
| 06–10 | En construcción: ver el temario en el [00](docs/md/00-conceptos.md) | Todas |

## Fuente y licencia

Los patrones vienen de [«The unreasonable effectiveness of HTML»](https://thariqs.github.io/html-effectiveness/) (Apache 2.0): adaptados y traducidos. Las miniaturas, los textos y los prompts del catálogo son propios.

## Para quien edita el taller

- El catálogo está escrito a mano (`catalogo/index.html`) y toma el diseño de `docs/assets/`: las fichas están en el arreglo `F` y las miniaturas en `T`. No pasa por el build.
- Las páginas de `docs/` se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- Convenciones comunes a todos los talleres: ver `docs/diseno.html`.
