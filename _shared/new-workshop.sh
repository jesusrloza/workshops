#!/usr/bin/env bash
# Crea el esqueleto de un taller nuevo a partir de _shared/template/.
# Uso: bash _shared/new-workshop.sh CARPETA "Nombre visible"
#   p. ej.  bash _shared/new-workshop.sh redes-linux "Redes Linux"
set -euo pipefail
dir=${1:?uso: new-workshop.sh CARPETA \"Nombre visible\"}
name=${2:?falta el nombre visible}
repo=$(cd "$(dirname "$0")/.." && pwd)
[[ $dir =~ ^[a-z0-9-]+$ ]] || { echo "La carpeta debe ser minúsculas, números y guiones: $dir" >&2; exit 1; }
[[ -e $repo/$dir ]] && { echo "Ya existe $repo/$dir" >&2; exit 1; }
cp -r "$repo/_shared/template" "$repo/$dir"
grep -rlZ '__\(ID\|NAME\|DIR\)__' "$repo/$dir" | xargs -0 sed -i -e "s|__ID__|$dir|g" -e "s|__NAME__|$name|g" -e "s|__DIR__|$dir|g"
python3 "$repo/$dir/scripts/build-docs.py"
python3 "$repo/_shared/build-index.py"
echo "✔ Taller creado en $dir/. Siguiente: edita $dir/workshop.toml, $dir/README.md y los ejercicios."
