// Servidor MCP del repo: una herramienta, `leer`, que solo entrega archivos de dentro del repo.
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StdioServerTransport } from "@modelcontextprotocol/sdk/server/stdio.js";
import { realpathSync } from "node:fs";
import { relative, resolve, isAbsolute } from "node:path";
import { z } from "zod";

const RAIZ = realpathSync(resolve(import.meta.dir, ".."));
const MAX = 64 * 1024;

// La ruta real (con los enlaces simbólicos resueltos) tiene que quedar dentro de RAIZ.
// Comparar con startsWith(RAIZ) no basta: "/repo-malo" empieza por "/repo".
export function dentro(ruta: string): string {
  const revisar = (p: string) => {
    const rel = relative(RAIZ, p);
    if (rel.startsWith("..") || isAbsolute(rel)) throw new Error(`fuera del repo: ${ruta}`);
    if (rel.split("/").some((s) => s === ".git" || s.startsWith(".env"))) throw new Error(`no permitido: ${ruta}`);
  };
  revisar(resolve(RAIZ, ruta)); // antes de tocar el disco: ../ y rutas absolutas
  const real = realpathSync(resolve(RAIZ, ruta));
  revisar(real); // después: un enlace simbólico que apunta fuera
  return real;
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
