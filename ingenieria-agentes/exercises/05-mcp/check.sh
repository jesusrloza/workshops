#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
INSPECTOR=@modelcontextprotocol/inspector@2.19.0
if pre_mode; then
  title "05 · Antes de empezar"
  check "el hook y los permisos del 04 están en $LAB" "haz el 04" file_exists "$LAB/.claude/settings.json"
  check "las pruebas pasan antes de empezar" "cd $LAB && bun test" bash -c "cd $LAB && bun test >/dev/null 2>&1"
  check "npx está instalado (para el inspector de MCP)" "instala Node.js (trae npx)" bash -c "command -v npx"
  pre_done
fi

# Llama a la herramienta `leer` con el inspector, como lo haría un cliente MCP: el código de salida es 0 si la entrega
leer() { (cd "$LAB" && npx -y "$INSPECTOR" --cli bun mcp/repo.ts --method tools/call --tool-name leer --tool-arg "ruta=$1" >/dev/null 2>&1); }

title "05 · MCP"
check "existe el servidor mcp/repo.ts" "paso 3" file_exists "$LAB/mcp/repo.ts"
check "el SDK de MCP está en package.json" "paso 2: bun add @modelcontextprotocol/sdk zod" grep -q '"@modelcontextprotocol/sdk"' "$LAB/package.json"
check "node_modules y .env no van al repo" "paso 2: .gitignore" \
  bash -c "cd $LAB && git check-ignore -q node_modules && git check-ignore -q .env"
check "el inspector lista la herramienta leer" "paso 3: registerTool(\"leer\", …)" \
  bash -c "cd $LAB && npx -y $INSPECTOR --cli bun mcp/repo.ts --method tools/list 2>/dev/null | grep -q '\"name\": \"leer\"'"
check "leer entrega un archivo del repo" "paso 3" bash -c "$(declare -f leer); LAB=$LAB INSPECTOR=$INSPECTOR; leer package.json"
check "una ruta absoluta de fuera da error" "paso 5" bash -c "$(declare -f leer); LAB=$LAB INSPECTOR=$INSPECTOR; ! leer /etc/os-release"
mkdir -p "$LAB-malo" && echo "TOKEN=sk-ejemplo-no-real" > "$LAB-malo/secreto.txt"
check "una carpeta hermana con el mismo prefijo da error" "paso 5: startsWith(RAIZ) no basta; usa relative()" \
  bash -c "$(declare -f leer); LAB=$LAB INSPECTOR=$INSPECTOR; ! leer ../luciernagas-malo/secreto.txt"
check "todo está en un commit" "paso 8" bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ] && git -C $LAB ls-files --error-unmatch mcp/repo.ts .mcp.json >/dev/null"
# El enlace se crea después del check del commit y se borra enseguida: no deja rastro en el repo
ln -sfn /etc/os-release "$LAB/enlace-check"
check "un enlace simbólico que apunta fuera da error" "paso 5: realpathSync() y vuelve a revisar" \
  bash -c "$(declare -f leer); LAB=$LAB INSPECTOR=$INSPECTOR; ! leer enlace-check"
rm -f "$LAB/enlace-check"
check "leer se niega a entregar .env" "paso 5: .env y .git no se entregan" \
  bash -c "$(declare -f leer); LAB=$LAB INSPECTOR=$INSPECTOR; touch $LAB/.env; ! leer .env"
check ".mcp.json registra el servidor luciernagas" "paso 6: claude mcp add --scope project" \
  bash -c "cd $LAB && bun -e 'const c=await Bun.file(\".mcp.json\").json(); process.exit(c.mcpServers?.luciernagas?.args?.join(\" \").includes(\"mcp/repo.ts\")?0:1)'"
summary
