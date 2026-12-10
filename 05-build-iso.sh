#!/usr/bin/env bash
# Gera o SquashFS e a ISO híbrida (CD + USB) com ISOLINUX, para BIOS legado.
set -euo pipefail
source "$(dirname "$(readlink -f "$0")")/config.env"
[ "$EUID" -eq 0 ] || { echo "Rode como root (sudo)."; exit 1; }
[ -d "$CHROOT/boot" ] || { echo "Execute 02-bootstrap-chroot.sh antes."; exit 1; }

rm -rf "$ISO_DIR"; mkdir -p "$ISO_DIR"/{live,isolinux} "$OUT"

# Kernel e initrd (último instalado)
KERNEL=$(ls -1 "$CHROOT"/boot/vmlinuz-* | sort -V | tail -1)
INITRD=$(ls -1 "$CHROOT"/boot/initrd.img-* | sort -V | tail -1)
cp "$KERNEL" "$ISO_DIR/live/vmlinuz"
cp "$INITRD" "$ISO_DIR/live/initrd.img"
ls -lh "$ISO_DIR/live"
INITRD_MB=$(( $(stat -c %s "$ISO_DIR/live/initrd.img") / 1048576 ))
echo ">> initrd: ${INITRD_MB} MB"
if [ "$INITRD_MB" -gt 90 ]; then
  echo "AVISO: initrd muito grande (${INITRD_MB} MB). Em 512 MB de RAM o boot pode travar."
fi

# SquashFS: zstd descomprime rápido (bom para CPUs antigas); blocos de 256K economizam RAM.
# O initrd não vai dentro: o instalador gera um novo (MODULES=dep) no disco do usuário.
echo ">> mksquashfs (pode demorar)"
mksquashfs "$CHROOT" "$ISO_DIR/live/filesystem.squashfs" \
  -comp zstd -Xcompression-level 19 -b 256K -noappend \
  -wildcards -e "boot/initrd.img-*" "tmp/*" "var/cache/apt/*" "root/.bash_history"

# ISOLINUX
cp /usr/lib/ISOLINUX/isolinux.bin "$ISO_DIR/isolinux/"
for f in ldlinux.c32 libcom32.c32 libutil.c32 menu.c32; do
  cp "/usr/lib/syslinux/modules/bios/$f" "$ISO_DIR/isolinux/"
done

COMMON="boot=live components username=$LIVE_USER hostname=$LIVE_HOSTNAME \
locales=$DEFAULT_LOCALE keyboard-layouts=$DEFAULT_KEYMAP timezone=$DEFAULT_TZ zswap.enabled=0"
cat > "$ISO_DIR/isolinux/isolinux.cfg" <<EOF
UI menu.c32
PROMPT 0
TIMEOUT 80
DEFAULT live
MENU TITLE MacSlim 12 (i386) - 512 MB RAM

LABEL live
  MENU LABEL Iniciar MacSlim (Live, sem alterar o disco)
  KERNEL /live/vmlinuz
  APPEND initrd=/live/initrd.img $COMMON

LABEL install
  MENU LABEL Instalar MacSlim no disco
  KERNEL /live/vmlinuz
  APPEND initrd=/live/initrd.img $COMMON macslim.install=1

LABEL safe
  MENU LABEL Modo seguro (nomodeset, sem ACPI avancado)
  KERNEL /live/vmlinuz
  APPEND initrd=/live/initrd.img $COMMON nomodeset noapic nolapic

LABEL toram
  MENU LABEL Carregar tudo na RAM (exige 1 GB ou mais)
  KERNEL /live/vmlinuz
  APPEND initrd=/live/initrd.img $COMMON toram
EOF

# ISO híbrida (grava direto em pendrive com dd)
xorriso -as mkisofs -iso-level 3 -full-iso9660-filenames -volid "$ISO_LABEL" \
  -output "$OUT/$ISO_NAME" \
  -eltorito-boot isolinux/isolinux.bin -eltorito-catalog isolinux/boot.cat \
  -no-emul-boot -boot-load-size 4 -boot-info-table \
  -isohybrid-mbr /usr/lib/ISOLINUX/isohdpfx.bin -partition_offset 16 \
  "$ISO_DIR"

( cd "$OUT" && sha256sum "$ISO_NAME" > "$ISO_NAME.sha256" )
ls -lh "$OUT/$ISO_NAME"
echo "Teste:  qemu-system-i386 -m 512 -cdrom $OUT/$ISO_NAME -boot d"
echo "USB:    sudo dd if=$OUT/$ISO_NAME of=/dev/sdX bs=4M status=progress conv=fsync"
