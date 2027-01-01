#!/usr/bin/env bash
# Los equipos y redes son los de Redes Linux (rl-*), con la imagen de este taller. Uso: igual que en Redes Linux.
RL_IMAGE=localhost/rl-sec:1 exec bash "$(dirname "$0")/../../redes-linux/scripts/topologia.sh" "$@"
