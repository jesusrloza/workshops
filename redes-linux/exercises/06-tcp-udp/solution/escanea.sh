#!/bin/bash
# Uso: bash escanea.sh IP PUERTO…   → abierto, cerrado o filtrado
ip=$1; shift
for p in "$@"; do
  timeout 2 bash -c "echo > /dev/tcp/$ip/$p"
  case $? in
    0) echo "$p abierto" ;;
    1) echo "$p cerrado" ;;
    *) echo "$p filtrado" ;;
  esac
done 2>/dev/null
