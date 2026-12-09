# MacSlim — Linux 32 bits (i686) leve, visual macOS, Live + instalador (512 MB de RAM)

> Status: scripts escritos e com a sintaxe validada (`bash -n`). **Não foram executados de ponta a ponta**
> (o ambiente onde foram gerados não tem rede nem X). Espere ajustar nomes de pacotes/flags no primeiro build
> e teste no QEMU antes de gravar em pendrive.

## 1. Arquitetura e escolha da base

| Decisão | Escolha | Motivo |
|---|---|---|
| Base | **Debian 12 "bookworm" i386** | Último Debian com kernel e instalador i386 oficiais (o Debian 13 deixou o i386 como arquitetura completa). Tem `live-boot`, `debootstrap`, `grub-pc`. Segurança via LTS (confira o prazo atual em debian.org/lts). |
| Kernel | `linux-image-686` | **Sem PAE**: roda em CPUs antigas (Pentium III/4, Athlon XP etc.). O `686-pae` só serve se a CPU tiver PAE. |
| Init | systemd | Custo de RAM pequeno e `live-config` funciona sem gambiarras. |
| Janelas | **xfwm4** (standalone) | Único WM leve que traz tema com **botões semáforo coloridos** prontos (WhiteSur) e botões à esquerda por configuração. Sem o resto do XFCE. |
| Barra/Dock | **tint2 ×2** | Uma instância no topo (menu, systray, bateria, relógio) e outra embaixo como dock (lançadores + janelas). ~5–8 MB cada. Pseudo-transparência funciona sem compositor. |
| "Spotlight" | **rofi** (`Super+Espaço`) | Só ocupa RAM enquanto aberto. |
| Tema | **WhiteSur** (GTK + xfwm4 + ícones), fonte **Inter**, cursor DMZ-White | Visual macOS mais fiel disponível. Ícones ocupam disco, não RAM. |
| Login | LightDM + gtk-greeter | Autologin no Live; senha no sistema instalado. |
| Instalador | script `dialog` (`macslim-install`) | Calamares (Qt) consome RAM demais em 512 MB. |

Alternativas consideradas: **antiX 23 32-bit** (pronta, mas sem visual macOS e sem controle da ISO), **Alpine x86**
(menor, porém musl e menos apps de desktop prontos), **LXQt** (~+40 MB que o xfwm4+tint2 e tema macOS menos fiel),
**XFCE completo** (xfce4-session/panel/settings somam ~60–90 MB a mais).
Plank/Cairo-Dock foram descartados: precisam de compositor e custam mais RAM que o tint2.

Estimativa de RAM em repouso (valores aproximados, **medir no seu hardware** com `free -m`):
kernel+systemd+dbus ≈ 45 MB · Xorg ≈ 35 MB · xfwm4 ≈ 12 MB · tint2×2 ≈ 14 MB · nm-applet+volumeicon ≈ 20 MB ·
LightDM ≈ 10 MB → **~140–180 MB usados** logo após o login. No Live soma-se o cache do SquashFS e escritas no overlay tmpfs.

## 2. Plano de otimização para 512 MB

- **zram** (`/etc/default/zramswap`): `ALGO=lz4`, `PERCENT=60`, prioridade 100. Se a CPU for >1 GHz, `ALGO=zstd` comprime melhor.
- **sysctl** (`/etc/sysctl.d/99-macslim.conf`): `vm.swappiness=100` (com zram, trocar cedo é barato), `vm.page-cluster=0`
  (obrigatório com zram), `dirty_background_ratio=5`, `dirty_ratio=15`, `min_free_kbytes=8192`.
- **zswap desligado** (`zswap.enabled=0`) para não comprimir duas vezes.
- **earlyoom**: derruba o app mais pesado (navegador/office) antes de o sistema congelar; protege Xorg/xfwm4/tint2.
- **Serviços**: timers do apt/man-db/e2scrub mascarados, `NetworkManager-wait-online` desativado, `NAutoVTs=2`,
  journald `Storage=volatile` com 16 MB, sem cups/avahi/bluetooth/ModemManager (nem são instalados).
- **Pacotes**: `--no-install-recommends` sempre, docs/man excluídos pelo dpkg, locales limitados a `pt*`/`en*`.
- **tmpfs com cautela**: no Live o overlay é tmpfs (cresce só com o que for escrito; **não use `toram`**, ele só serve com ≥1 GB).
  `/tmp` em tmpfs vem *comentado* no fstab do instalado (96 MB); ligue só se não manipular arquivos grandes.
- **Parâmetros de boot opcionais** (ganho de CPU, custo de segurança — avalie): `mitigations=off`, `nowatchdog`.
- **Initramfs**: `MODULES=most` na ISO (hardware variado) e `MODULES=dep` no disco instalado (menor e mais rápido).
- **Kernel customizado (opcional)**: o `686` do Debian já é modular e enxuto. Para ir além: baixe `linux-source-6.1`,
  rode `make localmodconfig` com o `lsmod` da máquina-alvo, desligue debug/virtualização/drivers de sobra e use
  `make -j$(nproc) bindeb-pkg`. Ganho típico: poucos MB de RAM e boot mais curto, ao custo de manutenção.

Apps escolhidos: **PCManFM** (arquivos), **LXTerminal**, **Mousepad** (editor), **NetSurf-GTK** (navegador básico, ~30–60 MB),
**mupdf** (PDF), **gpicview**, **mpv** (mídia), **AbiWord + Gnumeric** (escritório leve), **galculator**.
Firefox ESR i386 é possível (`apt install firefox-esr`), mas exige CPU com SSE2 e consome 250 MB+ com poucas abas.

## 3. Estrutura e uso

```
macslim/
├── config.env                  # variáveis (suíte, locale, temas, nome da ISO)
├── 01-prepare-host.sh          # instala debootstrap, xorriso, squashfs-tools, syslinux, qemu
├── 02-bootstrap-chroot.sh      # debootstrap i386 + chama 03 e 04 dentro do chroot
├── 03-chroot-install.sh        # pacotes (live-boot, Xorg, xfwm4, tint2...), locale, WhiteSur, wallpaper
├── 04-chroot-tweaks.sh         # aplica overlay/, habilita/mascara serviços, limpa, regenera initramfs
├── 05-build-iso.sh             # SquashFS (zstd) + ISOLINUX + ISO híbrida (xorriso)
└── overlay/                    # arquivos copiados para / do sistema
    ├── etc/sysctl.d, etc/default/{zramswap,earlyoom}, etc/systemd/*, etc/apt, etc/dpkg
    ├── etc/lightdm/*, etc/gtk-{2.0,3.0}, etc/xdg/xfce4/.../xfwm4.xml
    ├── etc/xdg/macslim/{tint2-top.tint2rc,tint2-dock.tint2rc,sxhkdrc}
    ├── etc/skel/.config/rofi/config.rasi
    └── usr/{local/bin/macslim-session, local/sbin/macslim-install, share/xsessions, share/applications}
```

Build (num Debian/Ubuntu, ≥10 GB livres, internet):

```bash
sudo ./01-prepare-host.sh
sudo ./02-bootstrap-chroot.sh     # ~15–40 min
sudo ./05-build-iso.sh            # gera out/macslim-12-i386.iso
qemu-system-i386 -m 512 -cdrom out/macslim-12-i386.iso -boot d     # teste com 512 MB
sudo dd if=out/macslim-12-i386.iso of=/dev/sdX bs=4M status=progress conv=fsync   # pendrive
```

### Fluxo Live → instalação
1. Menu ISOLINUX: *Iniciar (Live)*, *Instalar no disco*, *Modo seguro*, *toram*.
2. `live-boot` monta o SquashFS (somente leitura) + overlay tmpfs; `live-config` cria o usuário `live` (sudo sem senha).
3. *Instalar no disco* (ou ícone "Instalar MacSlim" na dock) roda `macslim-install`:
   escolhe o disco (exclui o pendrive de origem) → MBR + ext4 (+ swap opcional) → `unsquashfs` para o alvo →
   `fstab` por UUID, hostname, usuário/senha, root bloqueado → remove `live-boot/live-config` e o autologin →
   `initramfs` com `MODULES=dep` → `grub-install --target=i386-pc` + `update-grub`.
4. Dual boot: instale `os-prober` no sistema instalado se quiser que o GRUB detecte outros sistemas.

## 4. Limitações reais em 512 MB

**Funciona bem:** terminal, edição de texto, arquivos, PDFs, imagens, áudio/vídeo local (SD/480p fluem bem; 720p
depende da CPU), AbiWord/Gnumeric com documentos pequenos, navegação em páginas simples com NetSurf.

**Exige cuidado:**
- Navegador moderno: Firefox ESR com 3–4 abas já aciona zram/earlyoom; YouTube/JS pesado é lento em CPU antiga.
  Desative extensões, use uFilter/uBlock e `browser.cache.memory.capacity` baixo.
- LibreOffice é inviável (>200 MB só abrindo); use AbiWord/Gnumeric.
- Sem compositor: **sem sombras reais, transparência verdadeira, blur ou animações**. A "transparência" do tint2 é
  simulada com o wallpaper (se trocá-lo, use `feh`).
- Live: o overlay é RAM; instalar pacotes no Live pode estourar a memória. Prefira pendrive com persistência ou instale no disco.
- Vídeo: `xserver-xorg-video-fbdev/vesa` funciona em tudo, mas sem aceleração; chips ATI/NVIDIA antigos usam `radeon`/`nouveau`.
- HD mecânico: swap em disco é muito lento; mantenha o zram como swap principal e o swap em disco só como reserva.
- CPUs sem SSE2 não rodam navegadores modernos nem alguns binários. Debian 12 i386 exige no mínimo uma CPU i686.
- Segurança: Debian 12 depende do ciclo LTS; atualizações do i386 são menos testadas. Não use `mitigations=off` em máquina exposta.

## 5. Pontos a validar no primeiro build
- Nome exato dos `.desktop` nos lançadores do dock (`org.xfce.mousepad.desktop`, etc.); entradas ausentes são ignoradas pelo tint2.
- Flags do `install.sh` do WhiteSur mudam com o tempo: fixe um commit/tag em `config.env` quando estabilizar.
- `button_icon = start-here` depende do tema de ícones; troque por um PNG se quiser um logotipo próprio.
- Opção `panel_shrink`/`button_*` do tint2 exige tint2 ≥ 0.14 (bookworm traz 17.0.1).
