# 🏭 Fábrica de software con agentes

> El día a día cuando los agentes escriben y revisan casi todo el código: la persona escribe la spec y las pruebas antes, y lee la evidencia después. Aquí montas esa fábrica sobre un proyecto nuevo, Bodega, y la mides.

**Estado:** en construcción (fase 12). Hechos: el [00](docs/md/00-conceptos.md), el [01](exercises/01-entorno/README.md), el [02](exercises/02-contrato/README.md), el [03](exercises/03-disenar/README.md), el [04](exercises/04-linea/README.md), el [05](exercises/05-revisor/README.md), el [06](exercises/06-hilos/README.md), el [07](exercises/07-cola/README.md) y el [08](exercises/08-bucle/README.md). El diseño y las cuatro formas de montarla, en [`docs/plan-fabrica/`](../docs/plan-fabrica/propuestas.html).

## Requisitos

- [Ingeniería con agentes](../ingenieria-agentes/README.md) (10a) y [HTML efectivo](../html-agentes/README.md) (11).
- Bun, git, jq, curl y un agente de código (`bash scripts/doctor.sh`).

## Ruta

| # | Módulo | Estado |
|---|---|---|
| 00 | [El nuevo oficio](docs/md/00-conceptos.md) | hecho |
| 01 | [La bodega y su entorno](exercises/01-entorno/README.md) | hecho |
| 02 | [«Hecho» antes del código](exercises/02-contrato/README.md) | hecho |
| 03 | [Diseñar antes de delegar](exercises/03-disenar/README.md) | hecho |
| 04 | [Una tarea sola hasta el verde](exercises/04-linea/README.md) | hecho |
| 05 | [Revisor nuevo y riesgo](exercises/05-revisor/README.md) | hecho |
| 06 | [Varias a la vez](exercises/06-hilos/README.md) | hecho |
| 07 | [La cola y el tablero](exercises/07-cola/README.md) | hecho |
| 08 | [El bucle externo](exercises/08-bucle/README.md) | hecho |
| 09 | Reto: medir dos fábricas | ver el [ROADMAP](../docs/ROADMAP.md) |

## Para quien edita el taller

- `proyecto/` es Bodega tal como la recibe el alumno; cada ejercicio parte de una copia en `lab/bodega`.
- Las páginas de `docs/` se generan: `python3 scripts/gen-diagrams.py docs/assets/diagrams && python3 scripts/build-docs.py`.
