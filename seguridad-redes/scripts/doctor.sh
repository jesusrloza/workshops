#!/usr/bin/env bash
# Revisa que tu máquina esté lista para Seguridad de redes.  Uso: bash scripts/doctor.sh
# Lo básico (Podman rootless, netavark…) lo revisa el doctor de Redes Linux.
bash "$(dirname "$0")/../../redes-linux/scripts/doctor.sh" | sed '/Todo listo/d'
source "$(dirname "$0")/lib.sh"
title "Seguridad de redes"
pre_image
summary "✅ Todo listo. Empieza por docs/index.html o exercises/01-reconocimiento/"
