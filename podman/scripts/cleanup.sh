#!/usr/bin/env bash
# Borra TODO lo que crearon los ejercicios del lab (solo recursos con prefijo lab- o label lab=podman-lab).
# Uso: bash scripts/cleanup.sh          -> pregunta antes de borrar
#      bash scripts/cleanup.sh -y       -> sin preguntar
#      bash scripts/cleanup.sh --images -> además borra las imágenes construidas en el lab (localhost/lab-*)
set -u
YES=0; IMAGES=0
for a in "$@"; do
  case $a in -y|--yes) YES=1 ;; --images) IMAGES=1 ;; esac
done

list() {
  echo "Contenedores:"; podman ps -a --format '  {{.Names}}' --filter name='^lab-' ; podman ps -a --format '  {{.Names}}' --filter label=lab=podman-lab
  echo "Pods:";         podman pod ps --format '  {{.Name}}' --filter name='lab-'
  echo "Volúmenes:";    podman volume ls --format '  {{.Name}}' --filter name='^lab-'
  echo "Redes:";        podman network ls --format '  {{.Name}}' --filter name='^lab-'
  echo "Quadlets:";     ls ~/.config/containers/systemd/lab-* 2>/dev/null | sed 's/^/  /'
  echo "Archivos:";     ls -d /tmp/lab-shell 2>/dev/null | sed 's/^/  /'
  (( IMAGES )) && { echo "Imágenes:"; podman images --format '  {{.Repository}}:{{.Tag}}' --filter reference='localhost/lab-*'; }
}

echo "Se van a borrar estos recursos del lab:"
list | sort -u
if (( ! YES )); then
  read -rp "¿Continuar? [s/N] " r
  [[ $r =~ ^[sSyY]$ ]] || { echo "Cancelado."; exit 0; }
fi

# Servicios quadlet del ejercicio 11/12
for f in ~/.config/containers/systemd/lab-*; do
  [[ -e $f ]] || continue
  base=$(basename "$f"); name=${base%.*}; ext=${base##*.}
  case $ext in
    container|kube) unit=$name.service ;;
    *) unit=$name-$ext.service ;;
  esac
  systemctl --user stop "$unit" 2>/dev/null
done
for f in ~/.config/containers/systemd/lab-*; do
  [[ -e $f ]] && rm -v "$f"
done
systemctl --user daemon-reload 2>/dev/null
systemctl --user reset-failed "lab-*" 2>/dev/null

podman pod ps -q --filter name='lab-' | xargs -r podman pod rm -f   # incluye pod_lab-compose
podman ps -aq --filter name='^lab-' | xargs -r podman rm -f
podman ps -aq --filter label=lab=podman-lab | xargs -r podman rm -f
podman volume ls -q --filter name='^lab-' | xargs -r podman volume rm -f
podman network ls -q --filter name='^lab-' | xargs -r podman network rm -f
# red que crea 'podman kube play' (solo se borra si nadie la usa)
podman network rm podman-default-kube-network >/dev/null 2>&1
if (( IMAGES )); then
  podman images -q --filter reference='localhost/lab-*' | sort -u | xargs -r podman rmi -f
fi
rm -rf /tmp/lab-shell   # módulo 00b
echo "✔ Limpieza terminada."
