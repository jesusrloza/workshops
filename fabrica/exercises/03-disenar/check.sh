#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/bodega
REV="python3 scripts/revisar.py"
if pre_mode; then
  title "03 · Antes de empezar"
  check "el 02 está hecho (etiqueta contrato-03)" "haz el 02: bash exercises/02-contrato/check.sh" git -C $LAB rev-parse -q --verify contrato-03
  check "claude está instalado (u otro agente)" "ver docs.claude.com/claude-code" command -v claude
  check "hay Chrome o Chromium (para abrir la maqueta y revisarla como se ve)" "instala chromium o google-chrome" \
    bash -c "command -v google-chrome || command -v chromium || command -v chromium-browser"
  pre_done
fi

title "03 · Diseñar antes de delegar"
check "la maqueta pasa la revisión (propuestas, escenarios, preguntas y exportar)" "pasos 2 y 3: $REV maqueta $LAB/docs/maquetas/cuenta-socio.html" \
  bash -c "$REV maqueta $LAB/docs/maquetas/cuenta-socio.html >/dev/null"
check "tus decisiones están en docs/maquetas/decisiones.md" "paso 4: lo que exporta «Copiar prompt»" \
  bash -c "f=$LAB/docs/maquetas/decisiones.md; [ -f \$f ] && [ \$(wc -l < \$f) -ge 20 ] && grep -q '#6' \$f"
check "el plan pasa la revisión: cada hito es un corte vertical con su prueba" "paso 5: $REV cortes $LAB/docs/planes/cuenta-socio.html --repo $LAB" \
  bash -c "$REV cortes $LAB/docs/planes/cuenta-socio.html --repo $LAB >/dev/null"
check "los commits del diseño solo traen docs/ (nadie programó todavía)" "pasos 4 y 6: sin src/, public/ ni tests/" \
  bash -c "for c in \$(git -C $LAB log --format=%h -- docs/maquetas docs/planes); do git -C $LAB show --name-only --format= \$c | grep -v '^docs/' | grep -q . && exit 1; done; exit 0"
check "la maqueta y el plan están en un commit" "git status en $LAB" \
  bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ] && git -C $LAB ls-files --error-unmatch docs/planes/cuenta-socio.html docs/maquetas/cuenta-socio.html >/dev/null 2>&1"
summary
