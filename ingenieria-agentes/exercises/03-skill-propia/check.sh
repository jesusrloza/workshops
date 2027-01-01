#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
LAB=lab/luciernagas
SK=$LAB/.claude/skills/partida-de-prueba
if pre_mode; then
  title "03 · Antes de empezar"
  check "el juego está en $LAB con su repo (ejercicio 01)" "haz el 01" bash -c "git -C $LAB rev-parse --verify HEAD"
  check "tiene AGENTS.md (ejercicio 01)" "ejercicio 01, paso 3" file_exists "$LAB/AGENTS.md"
  check "las pruebas pasan antes de empezar" "cd $LAB && bun test" bash -c "cd $LAB && bun test >/dev/null 2>&1"
  pre_done
fi

# Un campo del frontmatter (entre las dos primeras líneas ---) de SKILL.md
campo() { awk -v k="$1" 'NR==1&&$0!="---"{exit} NR>1&&$0=="---"{exit} NR>1&&index($0,k": ")==1{print substr($0,length(k)+3)}' "$SK/SKILL.md"; }

title "03 · Una skill propia"
check "existe .claude/skills/partida-de-prueba/SKILL.md" "paso 3" file_exists "$SK/SKILL.md"
check "empieza con un frontmatter entre dos líneas ---" "paso 3: --- / name / description / ---" \
  bash -c "[ \"\$(head -1 $SK/SKILL.md)\" = --- ] && [ \$(grep -c '^---\$' $SK/SKILL.md) -ge 2 ]"
check "name sigue la especificación y coincide con la carpeta" "paso 3: name: partida-de-prueba (a-z, 0-9 y guiones sueltos)" \
  bash -c "$(declare -f campo); SK=$SK; n=\$(campo name); [ \"\$n\" = partida-de-prueba ] && [[ \$n =~ ^[a-z0-9]+(-[a-z0-9]+)*\$ ]] && [ \${#n} -le 64 ]"
check "description dice qué hace y cuándo usarla (1–1024 caracteres)" "paso 3: incluye «Úsala cuando…»" \
  bash -c "$(declare -f campo); SK=$SK; d=\$(campo description); [ \${#d} -ge 40 ] && [ \${#d} -le 1024 ] && grep -qiE 'cuando|úsala' <<<\"\$d\""
check "el cuerpo tiene menos de 500 líneas" "paso 3: lo largo, a otros archivos" bash -c "[ \$(wc -l < $SK/SKILL.md) -lt 500 ]"
check "el cuerpo explica cómo ejecutar el script" "paso 3, «Cómo»" grep -q 'scripts/partida.ts' "$SK/SKILL.md"
check "el script mide una partida y devuelve JSON (5 jugadores, 2 s)" "paso 2: bun $SK/scripts/partida.ts --json" \
  bash -c "cd $LAB && bun .claude/skills/partida-de-prueba/scripts/partida.ts --jugadores 5 --segundos 2 --json | grep -q '\"p99\"'"
check "el script falla con un umbral imposible" "paso 2: sale con 1 si el p99 supera --umbral" \
  bash -c "cd $LAB && ! bun .claude/skills/partida-de-prueba/scripts/partida.ts --jugadores 2 --segundos 1 --umbral 1 >/dev/null"
check "AGENTS.md no carga la skill entera" "paso 1: lo ocasional va en la skill, no en AGENTS.md" \
  bash -c "! grep -q 'partida.ts' $LAB/AGENTS.md"
check "otros harnesses la ven en .agents/skills" "paso 5: ln -s ../.claude/skills .agents/skills" file_exists "$LAB/.agents/skills/partida-de-prueba/SKILL.md"
check "todo está en un commit" "paso 5: git add .claude .agents y git commit" \
  bash -c "[ -z \"\$(git -C $LAB status --porcelain)\" ] && git -C $LAB ls-files --error-unmatch .claude/skills/partida-de-prueba/SKILL.md >/dev/null"
summary
