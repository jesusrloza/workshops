# 🤖 Ingeniería con agentes

> Primer taller de la serie (10a). Para developers que ya programan y quieren que un agente de IA escriba el código sin perder el control: las pruebas son el contrato, el repo se prepara para el agente y tú revisas evidencias, no cada línea. El plan de la serie está en [docs/md/plan.md](docs/md/plan.md).

## Requisitos

- Saber programar (cualquier lenguaje) y usar git.
- Un harness de agente: Claude Code (principal) u OpenCode / Codex CLI (alternativas libres). Los ejercicios con un modelo en la nube tienen costo; los que funcionan con un modelo local van marcados.

## Cómo usarlo

```console
$ cd ingenieria-agentes
$ bash scripts/doctor.sh        # ¿está lista tu máquina?
$ xdg-open docs/index.html      # guía visual
```

Cada ejercicio tiene un `check.sh` que verifica tu trabajo, y `check.sh --pre` que te dice si puedes empezarlo.

## Ruta

| # | Módulo | Aprenderás |
|---|---|---|
| 00 | [Conceptos](docs/md/00-conceptos.md) | Qué cambia cuando el agente escribe el código, qué sigue siendo tuyo, y dónde informarte |
| 01 | [El repo amigable](exercises/01-repo-amigable/README.md) | Luciérnagas, el juego de la serie; `AGENTS.md` con comandos exactos y reglas, y `CLAUDE.md` que lo importa |
| 02 | [Pruebas primero](exercises/02-pruebas-primero/README.md) | Caracterizar con un *snapshot*, escribir la función nueva (la luz dorada) como pruebas en rojo, que el agente implemente sin tocarlas y revisar solo las pruebas que cambian |
| 03 | [Una skill propia](exercises/03-skill-propia/README.md) | `SKILL.md` con frontmatter válido y un script que mide si el servidor aguanta carga (p50, p99) y dice pasa o falla; carga progresiva y `.agents/skills` para otros harnesses |
| 04 | [Hooks y permisos](exercises/04-hooks-permisos/README.md) | Un hook `PreToolUse` que bloquea con `exit 2` cualquier cambio en `tests/` (también por Bash) y reglas `deny` para `.env` y `curl`: de pedir a impedir |

El resto del temario, en el [plan de la serie](docs/md/plan.md).

## Para quien edita el taller

- Las páginas HTML se generan: edita los `.md` y ejecuta `python3 scripts/build-docs.py`.
- **Convenciones de las guías** (las comparten todos los talleres; se ven en `docs/diseno.html`):
  - bloque `console` con `$ comando` y la salida **real** debajo (el probador ejecuta las líneas con `$`);
  - bloque `anatomia` la primera vez que aparece un comando con tres o más piezas nuevas: primera línea, el comando; cada línea siguiente, `pieza → explicación`, en orden. Se dibuja con cada pieza subrayada en color, numerada y explicada debajo (para una línea de código, `anatomia-codigo`);
  - avisos con emoji al inicio de la cita: `> 💡` consejo, `> ⚠️` cuidado, `> 🐳` si vienes de Docker, `> 🔁` si vienes de otro lenguaje o herramienta, `> 🐚 **Shell · tema:**` explicación de bash plegable.
- Prueba de punta a punta: `python3 scripts/test-workshop.py --dry-run` (y sin `--dry-run`, en una VM).
