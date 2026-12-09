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
# Esta etapa é "best effort": se falhar, o build continua (com Adwaita/tema padrão) e o motivo
# aparece no log com o prefixo ">>> AVISO". Assim um problema de tema não derruba a ISO inteira.
export GIT_TERMINAL_PROMPT=0
df -h / | tail -n 1

install_theme() {   # $1=nome  $2=url  $3=destino
  local name="$1" url="$2" dest="$3" dir="/tmp/$1" rc=0
  rm -rf "$dir"
  echo ">>> Clonando $name"
  git clone --depth 1 "$url" "$dir" 2>&1 || { echo ">>> AVISO: git clone de $name falhou (codigo $?)"; return 0; }
  echo ">>> Instalando $name em $dest"
  ( cd "$dir" && bash ./install.sh -d "$dest" ) > "/tmp/$name.log" 2>&1 || rc=$?
  tail -n 40 "/tmp/$name.log" || true
  if [ "$rc" -ne 0 ]; then
    echo ">>> AVISO: install.sh de $name terminou com codigo $rc (build segue sem esse tema)"
  fi
  rm -rf "$dir"
  return 0
}

install_theme WhiteSur-gtk-theme  "$WHITESUR_GTK_URL"  /usr/share/themes
install_theme WhiteSur-icon-theme "$WHITESUR_ICON_URL" /usr/share/icons
ls /usr/share/themes | grep -i whitesur || echo ">>> AVISO: nenhum tema WhiteSur em /usr/share/themes"
ls /usr/share/icons  | grep -i whitesur || echo ">>> AVISO: nenhum icone WhiteSur em /usr/share/icons"
for d in /usr/share/icons/WhiteSur*; do
  [ -d "$d" ] && gtk-update-icon-cache -f "$d" 2>/dev/null || true
done

# --- Wallpaper gerado (gradiente radial; sem arquivo pesado)
mkdir -p /usr/share/backgrounds
convert -size 1366x768 radial-gradient:'#5b86e5-#1b1f3b' /usr/share/backgrounds/macslim.png
fc-cache -f
