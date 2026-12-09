#!/usr/bin/env bash
# EXECUTA DENTRO DO CHROOT. Instala pacotes mínimos (sem Recommends) + WhiteSur.
set -euo pipefail
export DEBIAN_FRONTEND=noninteractive LC_ALL=C
source /tmp/macslim/config.env

cat > /etc/apt/apt.conf.d/99macslim-norecommends <<EOF
APT::Install-Recommends "false";
APT::Install-Suggests "false";
EOF

apt-get update
echo "grub-pc grub-pc/install_devices_empty boolean true" | debconf-set-selections
echo "keyboard-configuration keyboard-configuration/layoutcode string br" | debconf-set-selections

# --- Sistema base, kernel 686 (SEM PAE: roda em CPUs mais antigas), live e instalador
BASE="linux-image-686 live-boot live-config live-config-systemd systemd-sysv sudo
 grub-pc grub2-common initramfs-tools console-setup keyboard-configuration
 network-manager wpasupplicant dbus-x11 policykit-1 udisks2 rsync dialog parted
 e2fsprogs dosfstools squashfs-tools zram-tools earlyoom git curl xz-utils zstd
 htop pciutils usbutils firmware-linux-nonfree firmware-iwlwifi firmware-realtek
 firmware-atheros"

# --- X11 mínimo (drivers livres leves; modesetting já vem no xserver-xorg-core)
XORG="xserver-xorg-core xserver-xorg-input-libinput xinit x11-xserver-utils x11-utils
 xserver-xorg-video-fbdev xserver-xorg-video-vesa xserver-xorg-video-ati
 xserver-xorg-video-nouveau libgl1-mesa-dri"

# --- Desktop: xfwm4 (gerenciador de janelas) + tint2 (barra/dock) + rofi (Spotlight)
DESK="lightdm lightdm-gtk-greeter xfwm4 xfconf tint2 sxhkd rofi feh dmz-cursor-theme
 fonts-inter fonts-hack volumeicon-alsa alsa-utils gnome-themes-extra
 gtk2-engines-murrine imagemagick sassc libglib2.0-dev-bin libxml2-utils"

# --- Aplicativos leves
APPS="pcmanfm lxterminal mousepad netsurf-gtk mupdf gpicview mpv abiword gnumeric galculator"

apt-get install -y --no-install-recommends $BASE $XORG $DESK $APPS

# --- Locale e teclado
sed -i "s/^# *${DEFAULT_LOCALE}/${DEFAULT_LOCALE}/;s/^# *en_US.UTF-8/en_US.UTF-8/" /etc/locale.gen
locale-gen
update-locale LANG="$DEFAULT_LOCALE"
ln -sf "/usr/share/zoneinfo/$DEFAULT_TZ" /etc/localtime
echo "$DEFAULT_TZ" > /etc/timezone
cat > /etc/default/keyboard <<EOF
XKBMODEL="abnt2"
XKBLAYOUT="$DEFAULT_KEYMAP"
XKBVARIANT=""
XKBOPTIONS=""
EOF

# --- Tema macOS: WhiteSur (GTK + xfwm4 com botões semáforo) e ícones
cd /tmp
git clone --depth 1 "$WHITESUR_GTK_URL" ws-gtk
( cd ws-gtk && ./install.sh -d /usr/share/themes )
git clone --depth 1 "$WHITESUR_ICON_URL" ws-icon
( cd ws-icon && ./install.sh -d /usr/share/icons )
rm -rf /tmp/ws-gtk /tmp/ws-icon
gtk-update-icon-cache -f /usr/share/icons/WhiteSur-dark 2>/dev/null || true

# --- Wallpaper gerado (gradiente radial; sem arquivo pesado)
mkdir -p /usr/share/backgrounds
convert -size 1366x768 radial-gradient:'#5b86e5-#1b1f3b' /usr/share/backgrounds/macslim.png
fc-cache -f
