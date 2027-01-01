#!/usr/bin/env python3
"""Genera un log de accesos sintético (formato combined de nginx), siempre el mismo para la misma semilla.

Uso:  python3 referencia/genera-log.py N > lab/accesos.log      (N líneas; 1 millón ≈ 95 MB)
"""
import random
import sys

n = int(sys.argv[1]) if len(sys.argv) > 1 else 1000
rnd = random.Random(2026)
ips = [f"10.0.{rnd.randint(0, 3)}.{rnd.randint(2, 254)}" for _ in range(200)]
rutas = ["/", "/index.html", "/api/tareas", "/api/tareas/7", "/login", "/static/app.js", "/static/style.css", "/año/señal"]
metodos = ["GET"] * 8 + ["POST", "DELETE"]
estados = [200] * 15 + [201, 301, 304, 404, 404, 500]
agentes = ["curl/8.20", "Mozilla/5.0", "python-httpx/0.28"]
out = sys.stdout
for i in range(n):
    s, m = divmod(i, 60)
    ip, ruta, metodo, estado = rnd.choice(ips), rnd.choice(rutas), rnd.choice(metodos), rnd.choice(estados)
    bytes_ = 0 if estado == 304 else rnd.randint(150, 60000)
    out.write(f'{ip} - - [15/Dec/2026:{10 + s // 60 % 14:02}:{s % 60:02}:{m:02} +0000] '
              f'"{metodo} {ruta} HTTP/1.1" {estado} {bytes_} "-" "{rnd.choice(agentes)}"\n')
