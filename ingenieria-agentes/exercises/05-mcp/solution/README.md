# Soluciones · 05

El final del ejercicio: [`repo.ts`](repo.ts) en `mcp/`, `.mcp.json` con el servidor `luciernagas`, `docs/sugerencias.md` y `.gitignore` con `node_modules/` y `.env`, en un commit. [`ingenuo.ts`](ingenuo.ts) es la primera versión del paso 3, la que se escapa.

**1.** Dentro de `mcp/repo.ts`, otra llamada a `registerTool`:

```ts
servidor.registerTool(
  "salud",
  { description: "Cuántos jugadores hay en la partida en marcha (el juego debe estar arrancado)." },
  async () => {
    try {
      const r = await fetch("http://localhost:4321/salud");
      return { content: [{ type: "text", text: JSON.stringify(await r.json()) }] };
    } catch {
      return { isError: true, content: [{ type: "text", text: "El juego no está en marcha: arráncalo con `bun run start`." }] };
    }
  },
);
```

Sin el juego arrancado, el agente recibe el texto del `catch` y puede arrancarlo él o decírtelo. Un error que dice qué hacer ahorra vueltas, igual que el mensaje del hook en el 04.

**2.** Las tres patas aquí: datos privados (`.env`), contenido no confiable (`docs/sugerencias.md`, y cualquier cosa que lea `leer`) y salida (`curl`, o cualquier comando con red). Las dos primeras siempre van a estar en un repo de verdad; la que se puede quitar es la salida. Vuelve si quitas `Bash(curl *)` de `deny`, si añades `Bash` a `allow` sin más (`bun -e "fetch(…)"` también sale), o si añades un servidor MCP que hace peticiones web. Una herramienta que lee **y** otra que envía, en la misma sesión, completan la tríada.

**3.** Probado con `qwen3:4b` en una RTX 4050 de 6 GB, a través de Claude Code (`ANTHROPIC_BASE_URL=http://localhost:11434`) y con una variante de 32k de contexto: en 10 minutos no llegó a leer el archivo. Llamó dos veces a la herramienta `Skill` con el nombre de la herramienta MCP (`mcp__luciernagas__leer`) y las dos fallaron; con 32k de contexto, el 32 % del modelo pasó a la CPU. Un modelo de 4B no maneja el prompt y las herramientas de un harness como Claude Code: lo barato que no resuelve la tarea sale caro. Es la pregunta del 08.
