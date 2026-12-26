#!/bin/sh
set -eu
# Overlay (apkovl) do perfil desktop: tudo do perfil custom + serviços
# gráficos (dbus, elogind, udev, NetworkManager, LightDM) e um usuário
# "live" com login automático no Xfce.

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

# Diretórios do overlay precisam ser 0755 (umask restritivo no build
# geraria 0750 e quebraria usuários comuns; ver genapkovl-kde.sh)
umask 022
chmod 755 "$tmp"
trap cleanup EXIT

mkdir -p "$tmp"/etc
makefile root:root 0644 "$tmp"/etc/hostname <<EOF
$HOSTNAME
EOF

ln -sf /usr/share/zoneinfo/America/Sao_Paulo "$tmp"/etc/localtime

makefile root:root 0644 "$tmp"/etc/motd <<'EOF'

  Ibex Linux 0.1.0 (Desktop) — baseada em última versão estável do Alpine Linux
  Sistema live: nada é salvo no disco até você instalar.
  Para instalar: abra um terminal e rode  setup-alpine

EOF

# Rede: quem manda é o NetworkManager (ícone na bandeja do Xfce).
# Mantemos o lo no interfaces; o eth0 fica por conta do NM.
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

# Login automático do usuário live no LightDM, sessão Xfce
mkdir -p "$tmp"/etc/lightdm/lightdm.conf.d
makefile root:root 0644 "$tmp"/etc/lightdm/lightdm.conf.d/10-autologin.conf <<EOF
[Seat:*]
autologin-user=live
autologin-user-timeout=0
user-session=xfce
greeter-session=lightdm-gtk-greeter
EOF

# Cria o usuário live no primeiro boot (o apkovl não cria usuários sozinho)
mkdir -p "$tmp"/etc/local.d
makefile root:root 0755 "$tmp"/etc/local.d/10-usuario-live.start <<'EOF'
#!/bin/sh
if ! id live >/dev/null 2>&1; then
	adduser -D -g "Usuário Live" live
	for g in audio video input plugdev netdev; do
		addgroup live "$g" 2>/dev/null || true
	done
	# sem senha: o LightDM entra direto (autologin); o usuário pode
	# definir uma senha com "passwd" se quiser travar a sessão.
	passwd -d live >/dev/null 2>&1 || true
fi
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
# Precisam estar também na lista "apks" do mkimg.desktop.sh / mkimg.custom.sh.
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
xorg-server
xf86-input-libinput
xf86-video-vesa
mesa-dri-gallium
mesa-va-gallium
eudev
eudev-openrc
dbus
dbus-openrc
elogind
polkit
xfce4
xfce4-terminal
xfce4-whiskermenu-plugin
lightdm
lightdm-openrc
lightdm-gtk-greeter
firefox-esr
font-dejavu
font-noto
alsa-utils
pipewire
wireplumber
networkmanager
networkmanager-openrc
networkmanager-wifi
gvfs
xdg-user-dirs
mousepad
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

rc_add udev-postmount default
rc_add dbus default
rc_add elogind default
rc_add networkmanager default
rc_add chronyd default
rc_add sshd default
rc_add local default
rc_add lightdm default

rc_add mount-ro shutdown
rc_add killprocs shutdown
rc_add savecache shutdown

find "$tmp" -type d -exec chmod 755 {} +

tar -c -C "$tmp" etc | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
