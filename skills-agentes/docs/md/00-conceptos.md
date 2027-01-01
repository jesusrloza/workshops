# 00 · Qué es un skill y cómo elegirlo

> **Objetivo:** entender qué le añade un skill a tu agente, instalar uno en el agente que uses y saber qué mirar antes de fiarte de él.

Un **skill** es una carpeta con un archivo `SKILL.md`: instrucciones en Markdown que el agente lee cuando la tarea lo pide. Puede traer también scripts y guías. No es un programa que se ejecuta aparte: es **criterio prestado**. Alguien que sabe mucho de algo escribió cómo lo hace, y tu agente lo sigue.

Es un [estándar abierto](https://agentskills.io): el mismo `SKILL.md` sirve en Claude Code, Codex, OpenCode, Cursor, Gemini CLI y muchos más.

## Cómo funciona: carga progresiva

![Carga progresiva: la descripción siempre está en contexto, el cuerpo entra cuando la tarea lo pide y los archivos solo si el cuerpo los nombra](../assets/diagrams/carga.svg)

El agente ve siempre la descripción de cada skill y, con ella, decide si abre el resto. De ahí salen dos formas de usarlos:

- **Solo:** pides algo, la descripción encaja y el agente lo carga.
- **A mano:** escribes `/nombre` en Claude Code o Cursor, `$nombre` en Codex o, en cualquiera, «usa el skill ponytail». Es lo seguro cuando quieres que se use sí o sí.

## Para qué momento sirve cada uno

![En qué momento de una tarea ayuda cada skill: pensar, construir, revisar y recordar](../assets/diagrams/mapa.svg)

No necesitas uno de cada. Empieza por **lo que más te molesta hoy** de tu agente:

| Si tu agente… | Prueba | Dónde |
|---|---|---|
| escribe código de más | ponytail | [01](../../exercises/01-menos-codigo/README.md) |
| repite errores que ya le corregiste | brainmaxxing | [02](../../exercises/02-metodo-y-memoria/README.md) |
| se lanza a programar sin entender qué querías | grill-me o superpowers | [02](../../exercises/02-metodo-y-memoria/README.md) |
| da por bueno lo que no probó | pstack o superpowers | [02](../../exercises/02-metodo-y-memoria/README.md) |
| hace páginas que se parecen todas | frontend-design, impeccable | [03](../../exercises/03-interfaz/README.md) |
| usa JavaScript para lo que el navegador ya hace | modern-web-guidance | [03](../../exercises/03-interfaz/README.md) |
| agota el límite de tu plan | repartir el trabajo con otros modelos | [fichas](cheatsheet.md#repartir-el-gasto-entre-modelos) |

## Cómo se instalan

Hay dos caminos. El primero sirve para casi todos los agentes; el segundo trae extras, como hooks y actualizaciones.

### Camino 1 — `npx skills`, para cualquier agente

La herramienta abierta [`skills`](https://github.com/vercel-labs/skills) (de Vercel) copia la carpeta donde cada agente la busca. Necesita Node.js 22.20 o posterior. Lo usarás en los ejercicios:

```text
npx skills add DietrichGebert/ponytail --skill ponytail -a claude-code -a opencode -a codex
```

```anatomia
npx skills add DietrichGebert/ponytail --skill ponytail -a claude-code -a opencode
npx skills add → descarga la herramienta y añade un skill a este proyecto (con -g, a tu usuario)
DietrichGebert/ponytail → el repositorio de GitHub de donde sale
--skill ponytail → solo ese, aunque el repo traiga más
-a claude-code -a opencode → para qué agentes; se repite una vez por cada uno
```

Deja **una sola copia** en `.agents/skills/`, que es donde miran Codex y OpenCode, y un enlace en `.claude/skills/` para Claude Code. Al subirla al repo, todo el equipo tiene el mismo skill sea cual sea su agente.

> 💡 Manda estadísticas de uso anónimas. Para evitarlo: `export DO_NOT_TRACK=1`.

### Camino 2 — El plugin de tu agente

| Agente | Cómo se instala un plugin |
|---|---|
| Claude Code | `/plugin marketplace add dueño/repo` y después `/plugin install nombre@marketplace` |
| Codex | `codex plugin marketplace add dueño/repo` y `codex plugin add nombre@marketplace`, o `/plugins` para buscar |
| OpenCode | `opencode plugin add paquete`, si el autor publica uno |
| Cursor | `/add-plugin nombre` |

El comando exacto de cada skill está en su [ficha](cheatsheet.md).

## Antes de instalar: léelo

Un skill actúa **con los permisos de tu agente**: si tu agente puede leer `.env` y usar la red, las instrucciones del skill también. No es un riesgo teórico. [Un estudio de 98 380 skills](https://arxiv.org/abs/2602.06547) de dos registros públicos encontró 157 maliciosos, entre ellos ladrones de credenciales.

Dos minutos antes de instalar:

1. **¿Quién lo publica?** Instala desde el repo del autor, no desde una copia con nombre parecido.
2. **Lee `SKILL.md`.** Suele caber en una o dos pantallas. Si no entiendes para qué pide algo, no lo instales.
3. **Mira lo que se ejecuta:** `scripts/`, hooks, cualquier `curl`.
4. **Instálalo en el proyecto**, no en tu usuario, hasta que te convenza. Así lo ves en `git diff` y lo quitas con un commit.

Las estrellas y las descargas dicen que es popular, no que sea seguro ni que te sirva a ti.

## Menos es más

Cada skill ocupa contexto y da órdenes, y dos pueden contradecirse: uno pide un plan largo y otro, lo mínimo. Regla práctica: **añade uno, úsalo una semana y quédatelo solo si notas la diferencia**. En los ejercicios verás cómo notarla: el mismo encargo, con y sin el skill.
