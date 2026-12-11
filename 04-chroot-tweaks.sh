#!/usr/bin/env bash
# EXECUTA DENTRO DO CHROOT. Aplica overlay (sysctl, zram, tint2, xfwm4...), serviços e limpeza.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
source /tmp/macslim/config.env

cp -a /tmp/macslim/overlay/. /
chmod +x /usr/local/bin/macslim-session /usr/local/sbin/macslim-install

# --- Usuário do Live criado no build (login automático do LightDM usa "live"; senha "live").
# O live-config sem o pacote user-setup não cria usuário, e por isso o login falhava.
GROUPS_OK=""
for g in sudo audio video plugdev netdev cdrom dialout; do
  getent group "$g" >/dev/null && GROUPS_OK="${GROUPS_OK:+$GROUPS_OK,}$g"
done
id live >/dev/null 2>&1 || useradd -m -s /bin/bash -G "$GROUPS_OK" live
echo "live:live" | chpasswd
echo "live ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/live
chmod 0440 /etc/sudoers.d/live

# --- Serviços: habilita o necessário, desabilita/mascara o resto
systemctl enable zramswap.service earlyoom.service NetworkManager.service lightdm.service
systemctl set-default graphical.target
systemctl disable NetworkManager-wait-online.service 2>/dev/null || true
for u in apt-daily.timer apt-daily-upgrade.timer man-db.timer e2scrub_all.timer \
         dpkg-db-backup.timer motd-news.timer; do
  systemctl mask "$u" 2>/dev/null || true
done

# --- Remove ferramentas só de build
apt-get purge -y imagemagick sassc libglib2.0-dev-bin libxml2-utils git curl || true
apt-get autoremove -y --purge
apt-get clean
rm -rf /var/lib/apt/lists/* /var/cache/apt/*.bin /usr/share/man/* /usr/share/info/*
find /usr/share/locale -mindepth 1 -maxdepth 1 ! -name 'pt*' ! -name 'en*' \
     ! -name locale.alias -exec rm -rf {} + 2>/dev/null || true
find /var/log -type f -exec truncate -s 0 {} +

# --- Firmware fora do initramfs: com MODULES=most o initrd ficava enorme (centenas de MB
# descompactados) e estourava a RAM de 512 MB no boot. O firmware continua no rootfs (/lib/firmware)
# e é carregado depois pelo udev.
cat > /etc/initramfs-tools/hooks/zz-macslim-nofirmware <<'HOOK'
#!/bin/sh
PREREQ=""
prereqs() { echo "$PREREQ"; }
case "$1" in prereqs) prereqs; exit 0;; esac
rm -rf "${DESTDIR}/usr/lib/firmware" "${DESTDIR}/lib/firmware" 2>/dev/null || true
exit 0
HOOK
chmod +x /etc/initramfs-tools/hooks/zz-macslim-nofirmware

# --- initramfs com live-boot (MODULES=most para rodar em hardware variado)
update-initramfs -u -k all
ls -lh /boot/initrd.img-* || true
