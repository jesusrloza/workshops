#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "05 · Antes de empezar"
  pre_alpine
  pre_name lab-pg
  pre_name lab-efimero
  pre_volume lab-datos
  pre_done
fi

title "05 · Volúmenes"
check "existe el volumen lab-datos" "podman volume create lab-datos" volume_exists lab-datos
check "lab-datos contiene log.txt con 2+ líneas" "paso 3" \
  bash -c "[ \"\$(podman run --rm -v lab-datos:/d:ro docker.io/library/alpine:3.22 sh -c 'wc -l < /d/log.txt')\" -ge 2 ]"
check "existe el volumen lab-pgdata" "paso 4" volume_exists lab-pgdata
check "lab-pg está corriendo" "paso 5" container_running lab-pg
check "lab-pg usa el volumen lab-pgdata" "-v lab-pgdata:/var/lib/postgresql/data" \
  bash -c "podman inspect -f '{{range .Mounts}}{{.Name}} {{end}}' lab-pg | grep -qw lab-pgdata"
check "la tabla frutas tiene datos (sobrevivió al rm)" "paso 4: CREATE TABLE + INSERT" \
  bash -c "podman exec lab-pg psql -U postgres -d tienda -tAc 'SELECT count(*) FROM frutas' | grep -q '^[1-9]'"
summary
