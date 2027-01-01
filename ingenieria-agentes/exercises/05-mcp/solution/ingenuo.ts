// Servidor MCP del repo: una herramienta, `leer`, que solo entrega archivos de dentro del repo.
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { resolve } from "node:path";
import { z } from "zod";

const RAIZ = resolve(import.meta.dir, "..");
const MAX = 64 * 1024;

// Primera versión: parece segura y no lo es (paso 4).
export function dentro(ruta: string): string {
  const completa = resolve(RAIZ, ruta);
  if (!completa.startsWith(RAIZ)) throw new Error(`fuera del repo: ${ruta}`);
  return completa;
}

const servidor = new McpServer({ name: "luciernagas", version: "0.1.0" });

servidor.registerTool(
  "leer",
  {
    description: "Lee un archivo de texto del repo de Luciérnagas. La ruta es relativa a la raíz del repo.",
    inputSchema: { ruta: z.string().describe("Ruta relativa, por ejemplo src/motor.ts") },
  },
  async ({ ruta }) => {
    try {
      const texto = await Bun.file(dentro(ruta)).text();
      return { content: [{ type: "text", text: texto.slice(0, MAX) }] };
    } catch (e) {
      return { isError: true, content: [{ type: "text", text: (e as Error).message.replace(RAIZ, ".") }] };
    }
  },
);

if (import.meta.main) await servidor.connect(new StdioServerTransport());
