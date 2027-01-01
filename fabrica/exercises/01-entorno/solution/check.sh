#!/usr/bin/env bash
# El check de Bodega: lo que tiene que pasar antes de dar algo por hecho.
# Funciona desde un clon limpio, arranca su propio servidor y sale con 1 si algo falla.
set -uo pipefail
cd "$(dirname "$0")/.."
fallos=0
paso() { local n=$1; shift; if "$@" >/tmp/bodega-check.$$ 2>&1; then echo "ok   $n"; else echo "FALLA $n"; tail -n 20 /tmp/bodega-check.$$; fallos=$((fallos+1)); fi; }

paso "pruebas (bun test)" bun test

# La app de verdad: servidor con base en memoria, en un puerto que elige el sistema (PORT=0),
# para no hablar nunca con otro servidor que ya ocupe el puerto.
BODEGA_DB=:memory: PORT=0 bun src/servidor.ts >/tmp/bodega-srv.$$ 2>&1 &
srv=$!
trap 'kill $srv 2>/dev/null; rm -f /tmp/bodega-check.$$ /tmp/bodega-srv.$$' EXIT
PUERTO=""
for _ in $(seq 50); do PUERTO=$(grep -o 'localhost:[0-9]*' /tmp/bodega-srv.$$ | cut -d: -f2); [ -n "$PUERTO" ] && break; sleep 0.1; done
paso "el servidor arranca y responde en /salud" bash -c "[ -n \"$PUERTO\" ] && kill -0 $srv && curl -sf localhost:$PUERTO/salud"
paso "la página carga" bash -c "curl -sf localhost:$PUERTO/ | grep -q '<h1>Bodega</h1>'"
paso "se puede prestar una herramienta" bash -c "curl -sf -X POST localhost:$PUERTO/api/prestamos -d '{\"herramienta\":1,\"socio\":1}' | grep -q vence"

[ $fallos -eq 0 ] && echo "check: todo en verde" || echo "check: $fallos fallo(s)"
exit $(( fallos > 0 ))
