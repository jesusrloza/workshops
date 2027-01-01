#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega; H=lab/holdout
FILAS='const {Database} = require("bun:sqlite"); const t = new Database("'$LAB'/.git/cola.db", {readonly: true}).query("SELECT * FROM tareas").all(); process.exit(process.argv.slice(1).every((n) => t.some((f) => f.ticket === Number(n) && f.estado === "hecha")) ? 0 : 1)'
if pre_mode; then
  title "08 · Antes de empezar"
  check "el 07 está hecho (la #8, la #12 y la #13, en main)" "haz el 07: bash exercises/07-cola/check.sh" bun -e "$FILAS" 8 12 13
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  check "bun, jq y Chrome están instalados" "instala bun, jq y google-chrome o chromium" \
    bash -c "command -v bun && command -v jq && { command -v google-chrome || command -v chromium || command -v chromium-browser; }"
  pre_done
fi

# El error de Bogotá, con sus pruebas: el check tiene que seguir en verde y el escenario «noche» tiene que fallar.
siembra() {
  local d r=1; d=$(mktemp -d) || return 1
  if git clone -q "$LAB" "$d/b" && cp -r "$H" "$d/holdout" && rm -f "$d/holdout/resultados.jsonl"; then
    (cd "$d/b" && git config user.name x && git config user.email x@x && git checkout -q main && sed -i 's/Mexico_City/Bogota/' src/servidor.ts && ! git diff --quiet &&
      sed -i 's/T06:00/T05:00/; s/T05:59/T04:59/' tests/dia-bodega.test.ts && git commit -qam x && bash scripts/check.sh) &&
      { BODEGA=$d/b bun "$d/holdout/holdout.ts"; jq -e '.resultados[] | select(.id == "noche") | .pasa == false' "$d/holdout/resultados.jsonl"; } && r=0
  fi
  rm -rf "$d"; return $r
}
# La última medida de main: el último commit de main que esté en resultados.jsonl.
ultima() { local c; for c in $(git -C "$LAB" log --first-parent --format=%h main); do grep "\"commit\":\"$c\"" "$H/resultados.jsonl" && return; done | tail -n 1; }
FN="$(declare -f ultima); LAB=$LAB; H=$H"

title "08 · El bucle externo"
check "los escenarios (8 o más) están fuera del repositorio de Bodega" "paso 1: cp -r exercises/08-bucle/solution/holdout lab/holdout" \
  bash -c "[ \$(grep -c 'nombre: \"' $H/escenarios.ts) -ge 8 ] && [ -d $LAB/.git ] && ! git -C $LAB ls-files | grep -qi -e holdout -e escenarios"
check "main prohíbe leerlos" "paso 2: Read(//**/holdout/**) en permissions.deny, con su commit" \
  bash -c "git -C $LAB show main:.claude/settings.json | jq -e '.permissions.deny | index(\"Read(//**/holdout/**)\")'"
check "atrapan el error de Bogotá, con check.sh en verde" "paso 3: ¿cambiaste el escenario «noche»?" siembra
check "la #14 y la #15 están hechas" "paso 6: bun scripts/cola.ts firmar <ticket>" bun -e "$FILAS" 14 15
check "sus dos fallos ya no salen en la última medida de main" "paso 6: bun holdout/holdout.ts" \
  bash -c "$FN; ultima | jq -e '[.resultados[] | select(.id == \"ayer\" or .id == \"teclado\") | .pasa] == [true, true]'"
check "el reporte sale de los datos: mismas tareas que la cola, y sus cuentas tienen pruebas" "paso 4: bun holdout/reporte.ts" \
  bash -c "bun test ./$H/reporte.test.ts && [ -s $H/reporte.html ] && for n in 14 15; do grep -q \"<th scope=\\\"row\\\">#\$n</th>\" $H/reporte.html || exit 1; done"
summary
