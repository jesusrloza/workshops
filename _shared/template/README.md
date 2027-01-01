# 🧪 __NAME__

> Qué es este taller y para quién, en dos frases.

## Requisitos

- …

## Cómo usarlo

```console
$ cd __DIR__
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual
```

Cada ejercicio tiene un `check.sh` que verifica tu trabajo, y `check.sh --pre` que te dice si puedes empezarlo.

## Ruta

| # | Ejercicio | Aprenderás |
|---|---|---|
| 01 | [Ejemplo](exercises/01-ejemplo/README.md) | … |

## Para quien edita el taller

- Las páginas HTML se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- **Convenciones de las guías** (las comparten todos los talleres; se ven en `docs/diseno.html`):
  - bloque `console` con `$ comando` y la salida **real** debajo (el probador ejecuta las líneas con `$`);
  - bloque `anatomia` la primera vez que aparece un comando con tres o más piezas nuevas: primera línea, el comando; cada línea siguiente, `pieza → explicación`, en orden. Se dibuja con cada pieza subrayada en color, numerada y explicada debajo (para una línea de código, `anatomia-codigo`);
  - avisos con emoji al inicio de la cita: `> 💡` consejo, `> ⚠️` cuidado, `> 🐳` si vienes de Docker, `> 🔁` si vienes de otro lenguaje o herramienta, `> 🐚 **Shell · tema:**` explicación de bash plegable.
- Prueba de punta a punta: `python3 scripts/test-workshop.py --dry-run` (y sin `--dry-run`, en una VM).
