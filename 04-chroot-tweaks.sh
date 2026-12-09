#!/usr/bin/env bash
# EXECUTA DENTRO DO CHROOT. Aplica overlay (sysctl, zram, tint2, xfwm4...), serviços e limpeza.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
source /tmp/macslim/config.env

cp -a /tmp/macslim/overlay/. /
chmod +x /usr/local/bin/macslim-session /usr/local/sbin/macslim-install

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

# --- initramfs com live-boot (MODULES=most para rodar em hardware variado)
update-initramfs -u -k all
