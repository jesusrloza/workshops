# 🧩 Skills que valen la pena

> Guía breve de los skills para agentes que más aprecia la comunidad: qué hace cada uno, cómo se instala, cuándo usarlo y cuándo no. Con pruebas reales: el mismo encargo, con y sin el skill.

No depende de ninguna empresa ni de un agente concreto: los skills son un estándar abierto y sirven en Claude Code, Codex, OpenCode y otros.

## Requisitos

- Un agente de código. Los comandos usan `claude -p`; con otro, pega el mismo encargo en su sesión.
- Node.js 22.20 o posterior, git y `jq`.
- Los tres ejercicios gastan alrededor de 1 USD en total con Sonnet. Leer la guía y las fichas no cuesta nada.

## Cómo usarlo

```console
$ cd skills-agentes
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual
```

## Ruta

| # | Ejercicio | Skills |
|---|---|---|
| 00 | [Qué es un skill y cómo elegirlo](docs/md/00-conceptos.md) | instalación y seguridad |
| 01 | [Menos código](exercises/01-menos-codigo/README.md) | ponytail |
| 02 | [Método y memoria](exercises/02-metodo-y-memoria/README.md) | brainmaxxing, pstack, superpowers, los de Matt Pocock |
| 03 | [Mejores interfaces](exercises/03-interfaz/README.md) | frontend-design, impeccable, modern-web-guidance, web-design-guidelines |
| — | [Fichas](docs/md/cheatsheet.md) | todos, con su comando de instalación |

¿Quieres escribir el tuyo? Está en [Ingeniería con agentes, 03](../ingenieria-agentes/exercises/03-skill-propia/README.md).

## Para quien edita el taller

- Las páginas de `docs/` se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`. Los diagramas: `python3 scripts/gen-diagrams.py docs/assets/diagrams`.
- Los skills cambian rápido: las cifras y los comandos se comprobaron el 1 de enero de 2027. No se copia ninguno en este repo; se instalan desde el de su autor.
- Convenciones comunes a todos los talleres: ver `docs/diseno.html`.
