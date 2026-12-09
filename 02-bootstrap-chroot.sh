#!/usr/bin/env bash
# Cria o chroot Debian i386 e executa os scripts 03 (pacotes/temas) e 04 (ajustes).
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/config.env"
[ "$EUID" -eq 0 ] || { echo "Rode como root (sudo)."; exit 1; }

# O overlay pode vir como pasta (git clone) ou como overlay.tar.gz (upload pelo navegador do GitHub,
# que costuma perder pastas ocultas como .config). Se o tar existir, ele tem prioridade.
if [ -f "$ROOT_DIR/overlay.tar.gz" ]; then
  rm -rf "$ROOT_DIR/overlay"
  tar xzf "$ROOT_DIR/overlay.tar.gz" -C "$ROOT_DIR"
fi
[ -d "$ROOT_DIR/overlay/etc" ] || { echo "ERRO: pasta overlay/ ausente. Envie overlay.tar.gz para a raiz do repositório."; exit 1; }

mkdir -p "$WORKDIR"
cleanup() {
  for m in dev/pts dev sys proc; do
    if mountpoint -q "$CHROOT/$m"; then umount -l "$CHROOT/$m"; fi
  done
  true
}
trap cleanup EXIT

if [ ! -d "$CHROOT/etc" ]; then
  echo ">> debootstrap ($SUITE/$ARCH, minbase)"
  debootstrap --arch="$ARCH" --variant=minbase \
    --include=ca-certificates,locales "$SUITE" "$CHROOT" "$MIRROR"
fi

cat > "$CHROOT/etc/apt/sources.list" <<EOF
deb $MIRROR $SUITE main contrib non-free-firmware
deb $MIRROR $SUITE-updates main contrib non-free-firmware
deb $SECMIRROR $SUITE-security main contrib non-free-firmware
EOF
cp /etc/resolv.conf "$CHROOT/etc/resolv.conf"

rm -rf "$CHROOT/tmp/macslim"; mkdir -p "$CHROOT/tmp/macslim"
cp -a "$ROOT_DIR/config.env" "$ROOT_DIR/overlay" \
      "$ROOT_DIR/03-chroot-install.sh" "$ROOT_DIR/04-chroot-tweaks.sh" "$CHROOT/tmp/macslim/"

mount -t proc proc "$CHROOT/proc"
mount -t sysfs sys "$CHROOT/sys"
mount --bind /dev "$CHROOT/dev"
mount -t devpts devpts "$CHROOT/dev/pts"

echo ">> Instalando pacotes e temas"
linux32 chroot "$CHROOT" /bin/bash /tmp/macslim/03-chroot-install.sh
echo ">> Aplicando ajustes de performance e visual"
linux32 chroot "$CHROOT" /bin/bash /tmp/macslim/04-chroot-tweaks.sh

rm -rf "$CHROOT/tmp/macslim"
echo "Chroot pronto. Próximo passo: sudo ./05-build-iso.sh"
