#!/bin/sh
# Testa a ISO no QEMU do jeito rápido: KVM quando disponível e RAM
# suficiente para o live KDE (ele instala os pacotes na memória).
#
# Uso:
#   sh scripts/test-qemu.sh [iso] [args extras do qemu...]
#   RAM=6144 sh scripts/test-qemu.sh        # RAM do guest em MB
#   DISK=disco.qcow2 sh scripts/test-qemu.sh # anexa um disco p/ instalar
set -eu

ISO="${1:-$(ls -t out/*.iso 2>/dev/null | head -1)}"
[ -n "$ISO" ] || { echo "Nenhuma ISO em out/. Rode o build primeiro."; exit 1; }
[ $# -gt 0 ] && shift

RAM="${RAM:-8192}"
CPUS="${CPUS:-4}"

# KVM é a diferença entre boot em ~1 minuto e boot em 10+ minutos:
# sem ele o QEMU emula o processador (TCG) e o Plasma fica lentíssimo.
ACCEL=""
CPU="qemu64"
if [ -w /dev/kvm ]; then
	ACCEL="-enable-kvm"
	CPU="host"
	echo "==> KVM ativo: boot acelerado"
else
	echo "==> AVISO: /dev/kvm indisponível — emulação TCG (muito lenta)."
	echo "    Ative a virtualização (VT-x/AMD-V) na BIOS ou rode num host com KVM."
fi

DISK_ARG=""
if [ -n "${DISK:-}" ]; then
	[ -f "$DISK" ] || qemu-img create -f qcow2 "$DISK" 20G
	DISK_ARG="-drive file=$DISK,format=qcow2,if=virtio"
fi

# shellcheck disable=SC2086
qemu-system-x86_64 \
	$ACCEL -cpu "$CPU" \
	-m "$RAM" -smp "$CPUS" \
	-cdrom "$ISO" \
	-boot d \
	-device virtio-gpu-pci \
	-device virtio-net-pci,netdev=net0 \
	-netdev user,id=net0,hostfwd=tcp:127.0.0.1:2222-:22 \
	-device qemu-xhci \
	-device usb-tablet \
	$DISK_ARG \
	"$@"
# SSH para a VM (após definir senha do root no live): ssh -p 2222 root@localhost
# O hostfwd escuta só em 127.0.0.1 do host: a VM de teste (live com
# sshd) não fica exposta para a rede local.
# Para instalar no disco virtual: DISK=disco.qcow2 sh scripts/test-qemu.sh
# e, já no desktop, abra o Konsole e rode: setup-alpine
