#!/usr/bin/env bash
source "$(dirname "$0")/../../scripts/lib.sh"
if pre_mode; then
  title "04 · Antes de empezar"
  pre_port 8080
  pre_name lab-web
  pre_name lab-web-oculto
  pre_name lab-web-p
  pre_done
fi

title "04 · Puertos web"
check "lab-web está corriendo" "paso 6" container_running lab-web
check "lab-web publica el puerto 8080 → 80" "usa -p 8080:80" \
  bash -c "podman port lab-web 80 | grep -q 8080"
check "http://localhost:8080 responde" "¿está corriendo? ¿publicaste el puerto?" curl -fsS --max-time 5 localhost:8080
check "sirve TU sitio (site/index.html), no la página por defecto" "monta ./site en /usr/share/nginx/html" \
  bash -c "curl -fsS --max-time 5 localhost:8080 | grep -q 'Hola desde un contenedor'"
check "el montaje es de solo lectura (:ro)" "añade :ro al -v" \
  bash -c "podman inspect -f '{{range .Mounts}}{{.Destination}} {{.RW}}{{end}}' lab-web | grep -q '/usr/share/nginx/html false'"
summary
