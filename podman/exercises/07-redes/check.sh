#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "07 · Antes de empezar"
  pre_alpine
  pre_port 5000
  pre_image localhost/lab-app:1.0 "constrúyela en el ejercicio 06, paso 5"
  pre_name lab-app
  pre_name lab-redis
  pre_name lab-r0
  pre_net lab-net
  pre_net lab-net2
  pre_done
fi

title "07 · Redes"
check "existe la red lab-net" "podman network create lab-net" network_exists lab-net
check "lab-net tiene DNS activado" "créala con podman network create (no uses la red 'podman')" \
  test "$(podman network inspect -f '{{.DNSEnabled}}' lab-net 2>/dev/null)" = "true"
check "lab-redis corre en lab-net" "podman run -d --name lab-redis --network lab-net docker.io/library/redis:8-alpine" \
  bash -c "podman inspect -f '{{range \$k,\$v := .NetworkSettings.Networks}}{{\$k}} {{end}}' lab-redis | grep -qw lab-net"
check "lab-redis NO publica puertos al host" "no uses -p con redis" \
  bash -c "podman container exists lab-redis && [ -z \"\$(podman port lab-redis)\" ]"
check "lab-app corre en lab-net con REDIS_HOST=lab-redis" "paso 4" \
  bash -c "podman inspect -f '{{range .Config.Env}}{{println .}}{{end}}' lab-app | grep -qx REDIS_HOST=lab-redis"
check "la app cuenta visitas (habla con Redis)" "revisa podman logs lab-app" \
  bash -c "curl -fsS --max-time 5 localhost:5000 | grep -Eq 'Visitas: <b>[0-9]+'"
summary
