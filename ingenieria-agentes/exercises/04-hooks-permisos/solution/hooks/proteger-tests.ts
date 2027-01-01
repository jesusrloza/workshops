// Hook PreToolUse de Claude Code: el agente no puede cambiar las pruebas.
// Recibe por stdin el JSON de la herramienta que el agente va a usar.
// exit 2 = bloquear (el mensaje de stderr le llega al agente); exit 0 = dejar pasar.
const entrada = JSON.parse(await Bun.stdin.text());
const { tool_name: herramienta, tool_input: datos = {} } = entrada;

function bloquear(motivo: string): never {
  console.error(`Bloqueado por proteger-tests: ${motivo} Las pruebas son el contrato: si una debe cambiar, para y díselo a la persona.`);
  process.exit(2);
}

if (["Edit", "Write", "MultiEdit"].includes(herramienta) && /(^|\/)tests\//.test(datos.file_path ?? "")) {
  bloquear(`no se edita ${datos.file_path}.`);
}
if (herramienta === "Bash") {
  const cmd: string = datos.command ?? "";
  if (/--update-snapshots|(^|\s)-u(\s|$)/.test(cmd)) bloquear("los snapshots solo los actualiza la persona.");
  // shortcut: una expresión regular frena los casos típicos, no todos; la garantía es el check en CI (ejercicio 07)
  if (/tests\//.test(cmd) && /(sed\s+-i|(?<![0-9&])>(?!&)|\btee\b|\brm\b|\bmv\b|\bcp\b|\bgit\s+(checkout|restore)\b)/.test(cmd)) {
    bloquear("ese comando modifica tests/.");
  }
}
process.exit(0);
