#!/bin/sh
set -eu
# Overlay (apkovl) do perfil KDE: serviços gráficos (dbus, elogind, udev,
# NetworkManager, Bluetooth, SDDM), usuário live com login automático e
# modificações funcionais (teclado ABNT2, idioma pt_BR). O visual segue
# os temas padrão do KDE. As modificações ficam em /etc/skel, para
# valerem para o live e para usuários criados depois da instalação.

HOSTNAME="${1:-}"
if [ -z "$HOSTNAME" ]; then
	echo "usage: $0 hostname"
	exit 1
fi

cleanup() {
	rm -rf "$tmp"
}

makefile() {
	OWNER="$1"
	PERMS="$2"
	FILENAME="$3"
	cat > "$FILENAME"
	chown "$OWNER" "$FILENAME"
	chmod "$PERMS" "$FILENAME"
}

rc_add() {
	mkdir -p "$tmp"/etc/runlevels/"$2"
	ln -sf /etc/init.d/"$1" "$tmp"/etc/runlevels/"$2"/"$1"
}

tmp="$(mktemp -d)"
trap cleanup EXIT

# Diretórios do overlay precisam ser 0755: com umask restritivo no
# ambiente de build eles sairiam 0750, e o /etc sem travessia para
# usuários comuns quebra o carregamento de bibliotecas (o ld-musl
# recebe EACCES ao abrir /etc/ld-musl-x86_64.path).
umask 022
chmod 755 "$tmp"

mkdir -p "$tmp"/etc
makefile root:root 0644 "$tmp"/etc/hostname <<EOF
$HOSTNAME
EOF

ln -sf /usr/share/zoneinfo/America/Sao_Paulo "$tmp"/etc/localtime

makefile root:root 0644 "$tmp"/etc/motd <<'EOF'

  Ibex Linux 0.1.0 (KDE Plasma) — baseada em última versão estável do Alpine Linux
  Sistema live: nada é salvo no disco até você instalar.
  Para instalar: abra o Konsole e rode  setup-alpine

EOF

# Teclado ABNT2 no console. A variável do serviço loadkmap é
# KEYMAP (maiúscula) e o mapa vem direto do kbd-bkeymaps —
# /etc/keymap ninguém cria no live (mesmo padrão installer/netiso).
mkdir -p "$tmp"/etc/conf.d
makefile root:root 0644 "$tmp"/etc/conf.d/loadkmap <<EOF
KEYMAP="/usr/share/bkeymaps/br/br-abnt2.bmap.gz"
EOF

# Idioma padrão pt_BR
mkdir -p "$tmp"/etc/profile.d
makefile root:root 0644 "$tmp"/etc/profile.d/locale.sh <<EOF
export LANG=pt_BR.UTF-8
export LANGUAGE=pt_BR:pt:en
EOF

# QEMU virtio-gpu sem virgl (comum em testes headless): o driver
# virtio_gpu da Mesa nao cria a tela dri2 e o KWin fica sem
# compositing (tela preta). Nesse hardware especifico, forcar o
# caminho kms_swrast (llvmpipe). GPUs reais nao sao afetadas.
makefile root:root 0644 "$tmp"/etc/profile.d/virtio-gpu-swrast.sh <<'EOF'
for d in /sys/class/drm/card*/device; do
	v=$(cat "$d/vendor" 2>/dev/null)
	dev=$(cat "$d/device" 2>/dev/null)
	if [ "$v" = "0x1af4" ] && [ "$dev" = "0x1050" ]; then
		export LIBGL_ALWAYS_SOFTWARE=1
		export MESA_LOADER_DRIVER_OVERRIDE=kms_swrast
		break
	fi
done
EOF

# Audio: PipeWire + WirePlumber na sessao (sem isso o Plasma sobe
# sem servidor de audio e o kpipewire falha ao conectar)
mkdir -p "$tmp"/etc/xdg/autostart
makefile root:root 0644 "$tmp"/etc/xdg/autostart/pipewire.desktop <<EOF
[Desktop Entry]
Type=Application
Name=PipeWire
Exec=/usr/bin/pipewire
NoDisplay=true
X-GNOME-Autostart-Phase=Initialization
EOF
makefile root:root 0644 "$tmp"/etc/xdg/autostart/pipewire-pulse.desktop <<EOF
[Desktop Entry]
Type=Application
Name=PipeWire PulseAudio
Exec=/usr/bin/pipewire-pulse
NoDisplay=true
X-GNOME-Autostart-Phase=Initialization
EOF
makefile root:root 0644 "$tmp"/etc/xdg/autostart/wireplumber.desktop <<EOF
[Desktop Entry]
Type=Application
Name=WirePlumber
Exec=/usr/bin/wireplumber
NoDisplay=true
X-GNOME-Autostart-Phase=Initialization
EOF

# Rede pelo NetworkManager (plasma-nm na bandeja)
mkdir -p "$tmp"/etc/network
makefile root:root 0644 "$tmp"/etc/network/interfaces <<EOF
auto lo
iface lo inet loopback
EOF

mkdir -p "$tmp"/etc/NetworkManager
makefile root:root 0644 "$tmp"/etc/NetworkManager/NetworkManager.conf <<EOF
[main]
dhcp=internal
plugins=ifupdown,keyfile

[ifupdown]
managed=true
EOF

# SDDM: login automático do usuário live na sessão Plasma (Wayland).
# Só Plasma no seletor: o Weston é o compositor do greeter
# (sddm-weston) e o pacote dele instala weston.desktop em
# /usr/share/wayland-sessions — o SDDM lê sessões dos diretórios
# próprios do Ibex Linux, só com o link plasma.desktop. Greeter em
# pt-BR via /etc/conf.d/sddm (o serviço não lê /etc/locale.conf).
mkdir -p "$tmp"/etc/sddm.conf.d "$tmp"/etc/conf.d \
	"$tmp"/usr/share/ibex/wayland-sessions \
	"$tmp"/usr/share/ibex/xsessions
ln -sf ../../wayland-sessions/plasma.desktop \
	"$tmp"/usr/share/ibex/wayland-sessions/plasma.desktop
makefile root:root 0644 "$tmp"/etc/sddm.conf.d/10-autologin.conf <<EOF
[Autologin]
User=live
Session=plasma.desktop
Relogin=false

[Theme]
Current=breeze

[Wayland]
SessionDir=/usr/share/ibex/wayland-sessions

[X11]
SessionDir=/usr/share/ibex/xsessions
EOF
makefile root:root 0644 "$tmp"/etc/conf.d/sddm <<EOF
export LANG=pt_BR.UTF-8
export LANGUAGE=pt_BR:pt:en
EOF

# Visual: temas padrão do KDE, sem forçar esquema de cores nem ícones.
# (Decisão do Wilson em 21/12/2026: visual próximo do KDE padrão, sem
# retematizar.) A identidade do Ibex Linux entra pelo pacote
# ibex-wallpapers (no world abaixo): wallpapers próprios com
# Pico Aurora padrão via link wallpapers/Next, temas globais padrão
# do KDE (Breeze) via /etc/xdg/kdeglobals do pacote e fundo do SDDM.
# Sem tema global próprio (decisão de Wilson em 22/12/2026). Por isso não
# há wallpaper no /etc/skel: o padrão do sistema já cobre o usuário
# live e usuários criados depois.
# As modificações funcionais são: teclado ABNT2, idioma pt_BR e login
# automático do live — abaixo, via /etc/skel.

# --- Padrões por usuário (copiados do /etc/skel na criação da conta) ---
mkdir -p "$tmp"/etc/skel/.config

# Teclado ABNT2 no Plasma
makefile root:root 0644 "$tmp"/etc/skel/.config/kcminputrc <<EOF
[Layout]
LayoutList=br
Model=abnt2
Use=true
VariantList=abnt2
EOF

# Sem diálogo de confirmação ao sair (comportamento de live)
makefile root:root 0644 "$tmp"/etc/skel/.config/ksmserverrc <<EOF
[General]
confirmLogout=false
EOF

# PrintScreen abre o Flameshot (ação Capture = "flameshot gui" do
# org.flameshot.Flameshot.desktop). O Spectacle saiu da lista
# (decisão de Wilson em 22/12/2026), então nenhum atalho dele resta:
# sem o pacote, o vínculo padrão do Plasma não existe, e este é o
# único vínculo da tecla. No Wayland a captura passa pelo portal
# org.freedesktop.portal.Screenshot (xdg-desktop-portal-kde).
makefile root:root 0644 "$tmp"/etc/skel/.config/kglobalshortcutsrc <<EOF
[services][org.flameshot.Flameshot.desktop]
Capture=Print,none,Take screenshot
EOF

# Cria o usuário live ANTES do SDDM iniciar (o serviço "local" roda
# depois do display manager, e o autologin falhava com "user not known")
mkdir -p "$tmp"/etc/init.d
makefile root:root 0755 "$tmp"/etc/init.d/usuario-live <<'EOF'
#!/sbin/openrc-run

description="Cria o usuário live do sistema live"

depend() {
	need localmount
	before sddm
}

start() {
	ebegin "Criando usuário live"
	# O start_post do servico sddm espera /run/user/<uid do sddm>
	# por apenas 2s (ewaitfile) e marca o servico como falho
	# ("ERROR: sddm failed to start") mesmo com o daemon rodando.
	# Criar o diretorio antes evita o falso erro.
	sddm_uid=$(id -u sddm 2>/dev/null) && {
		mkdir -p "/run/user/$sddm_uid"
		chown sddm:sddm "/run/user/$sddm_uid" 2>/dev/null || true
		chmod 700 "/run/user/$sddm_uid" 2>/dev/null || true
	}
	if ! id live >/dev/null 2>&1; then
		adduser -D -g "Usuário Live" live
		for g in audio video input plugdev netdev bluetooth; do
			addgroup live "$g" 2>/dev/null || true
		done
		passwd -d live >/dev/null 2>&1 || true
	fi
	eend 0
}
EOF

# sshd do live: contas live/root nascem sem senha; senha vazia nunca
# autentica e tentativas são limitadas, explicitamente — sem depender
# do padrão do OpenSSH. Quem definir senha no live continua podendo
# entrar por SSH (fluxo de teste), mas a mídia não nasce aberta.
mkdir -p "$tmp"/etc/ssh/sshd_config.d
makefile root:root 0644 "$tmp"/etc/ssh/sshd_config.d/10-ibex-live.conf <<'EOF'
PermitEmptyPasswords no
MaxAuthTries 3
EOF

# Pacotes instalados automaticamente no boot do live.
# Precisam estar também na lista "apks" do mkimg.kde.sh / mkimg.custom.sh.
mkdir -p "$tmp"/etc/apk
makefile root:root 0644 "$tmp"/etc/apk/world <<EOF
alpine-base
bash
bash-completion
coreutils
util-linux
curl
wget
git
vim
nano
htop
tmux
openssh
chrony
doas
e2fsprogs
dosfstools
parted
ca-certificates
tzdata
plasma-desktop
plasma-workspace
kwin
kscreen
powerdevil
systemsettings
kinfocenter
kmenuedit
sddm
sddm-openrc
sddm-weston
weston-shell-kiosk
weston-backend-drm
sddm-breeze
sddm-kcm
breeze
breeze-icons
breeze-gtk
kde-gtk-config
kdeplasma-addons
ibex-wallpapers
ocean-sound-theme
plasma-welcome
plasma-nm
plasma-pa
plasma-disks
plasma-browser-integration
networkmanager
networkmanager-openrc
networkmanager-wifi
bluez
bluez-openrc
bluedevil
upower
udisks2
polkit
polkit-elogind
polkit-kde-agent-1
kwallet
kwallet-pam
kwalletmanager
ksshaskpass
pinentry-qt
xdg-desktop-portal-kde
xwayland
mesa-dri-gallium
mesa-va-gallium
eudev
eudev-openrc
dbus
dbus-openrc
elogind
openrc-settingsd
openrc-settingsd-openrc
pipewire
pipewire-pulse
wireplumber
alsa-utils
dolphin
konsole
kitty
btop
kate
ark
flameshot
gwenview
okular
kcalc
kde-cli-tools
kio-extras
kio-fuse
firefox-esr
font-noto
font-dejavu
font-noto-emoji
lang
musl-locales
xdg-user-dirs
kbd-bkeymaps
EOF

rc_add devfs sysinit
rc_add dmesg sysinit
rc_add udev sysinit
rc_add udev-trigger sysinit
rc_add udev-settle sysinit
rc_add hwdrivers sysinit
rc_add modloop sysinit

rc_add hwclock boot
rc_add modules boot
rc_add sysctl boot
rc_add hostname boot
rc_add bootmisc boot
rc_add syslog boot
rc_add loadkmap boot

rc_add udev-postmount default
rc_add dbus default
rc_add elogind default
rc_add openrc-settingsd default
rc_add networkmanager default
rc_add bluetooth default
rc_add chronyd default
rc_add sshd default
rc_add local default
rc_add usuario-live default
rc_add sddm default

rc_add mount-ro shutdown
rc_add killprocs shutdown
rc_add savecache shutdown

# Garante 0755 em todos os diretórios do overlay (ver nota do umask)
find "$tmp" -type d -exec chmod 755 {} +

tar -c -C "$tmp" etc | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
