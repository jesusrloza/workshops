#!/usr/bin/env python3
"""Resume un log de accesos: peticiones, bytes, errores y las rutas más pedidas.

Es el programa que se reescribe en Rust a lo largo del taller.
Uso:  python3 lab/logstats.py lab/accesos.log [--top N] [--clases]
"""
import re
import sys
from collections import Counter

LINEA = re.compile(r'^(\S+) \S+ \S+ \[[^\]]+\] "(\S+) (\S+) [^"]*" (\d{3}) (\d+)')


def main() -> int:
    if len(sys.argv) < 2:
        print("uso: logstats.py ARCHIVO [--top N]", file=sys.stderr)
        return 2
    top = int(sys.argv[sys.argv.index("--top") + 1]) if "--top" in sys.argv else 5
    peticiones = bytes_total = errores = invalidas = 0
    rutas: Counter[str] = Counter()
    ips: Counter[str] = Counter()
    clases: Counter[int] = Counter()
    with open(sys.argv[1], encoding="utf-8") as f:
        for linea in f:
            m = LINEA.match(linea)
            if not m:
                invalidas += 1
                continue
            ip, _metodo, ruta, estado, bytes_ = m.groups()
            peticiones += 1
            bytes_total += int(bytes_)
            errores += int(estado) >= 400
            rutas[ruta] += 1
            ips[ip] += 1
            clases[int(estado) // 100] += 1
    pct = round(errores * 100 / peticiones, 1) if peticiones else 0.0
    print(f"peticiones: {peticiones}")
    print(f"inválidas:  {invalidas}")
    print(f"ips únicas: {len(ips)}")
    print(f"bytes:      {bytes_total}")
    print(f"errores:    {errores} ({pct} %)")
    print(f"top {top} rutas:")
    for ruta, n in sorted(rutas.items(), key=lambda kv: (-kv[1], kv[0]))[:top]:
        print(f"  {n:>8}  {ruta}")
    if "--clases" in sys.argv:
        print("por clase:")
        for clase, n in sorted(clases.items()):
            print(f"  {clase}xx  {n:>8}  ({round(n * 100 / peticiones, 1)} %)")
    if "--ips" in sys.argv:
        n_ips = int(sys.argv[sys.argv.index("--ips") + 1])
        print(f"top {n_ips} ips:")
        for ip, n in sorted(ips.items(), key=lambda kv: (-kv[1], kv[0]))[:n_ips]:
            print(f"  {n:>8}  {ip}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
