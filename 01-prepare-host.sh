#!/usr/bin/env bash
# Instala as ferramentas de build no host (Debian/Ubuntu amd64 ou i386).
set -euo pipefail
[ "$EUID" -eq 0 ] || { echo "Rode como root (sudo)."; exit 1; }
apt-get update
apt-get install -y debootstrap debian-archive-keyring squashfs-tools xorriso syslinux syslinux-common \
  isolinux rsync dosfstools util-linux qemu-system-x86
echo "Host pronto. Próximo passo: sudo ./02-bootstrap-chroot.sh"
