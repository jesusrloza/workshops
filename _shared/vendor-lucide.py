#!/usr/bin/env python3
"""Copia a _shared/lucide.json los íconos de Lucide (licencia ISC) que usan los talleres.

Uso:  python3 _shared/vendor-lucide.py <carpeta dist/icons de @lucide/svelte, o icons/ de lucide-static> [nombre ...]
      Sin nombres, vuelve a copiar los que ya están en lucide.json. Con nombres, solo añade esos.
      lucide-static sin instalar nada: `npm pack lucide-static && tar xzf lucide-static-*.tgz` → package/icons.
Los talleres no dependen de npm: el JSON va en el repo y build-docs.py dibuja el SVG en línea.
"""
import json
import re
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parent / "lucide.json"
src = Path(sys.argv[1])
have = json.loads(OUT.read_text()) if OUT.exists() else {}
names = sys.argv[2:] or sorted(have)
icons = dict(have)
for n in names:
    if (src / f"{n}.svelte").exists():
        m = re.search(r"__iconData = (\{.*?\});\n", (src / f"{n}.svelte").read_text())
        data = json.loads(m.group(1))
        icons[n] = "".join(f"<{tag} " + " ".join(f'{k}="{v}"' for k, v in attrs.items()) + "/>"
                           for tag, attrs in data["node"])
    else:  # lucide-static: el SVG tal cual; se guarda lo de dentro, sin saltos ni espacios de más
        cuerpo = re.search(r"<svg[^>]*>(.*)</svg>", (src / f"{n}.svg").read_text(), re.S)[1]
        icons[n] = re.sub(r"\s*/>", "/>", re.sub(r"\s+", " ", cuerpo).replace("> <", "><")).strip()
icons = dict(sorted(icons.items()))
OUT.write_text(json.dumps(icons, indent=1, ensure_ascii=False) + "\n")
print(f"✔ {len(icons)} íconos en {OUT.name}")
