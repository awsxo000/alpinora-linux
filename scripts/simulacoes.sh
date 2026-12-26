#!/bin/sh
# Simulações automáticas do instalador em QEMU/KVM (ver simulacoes.py).
# Uso: sh scripts/simulacoes.sh ISO [cenario...]
set -eu
exec python3 "$(dirname "$0")/simulacoes.py" "$@"
