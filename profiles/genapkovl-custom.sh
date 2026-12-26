#!/bin/sh
set -eu
# Gera o overlay (apkovl) do perfil custom: configurações aplicadas no boot
# do sistema live, antes do login. Baseado no genapkovl-dhcp.sh do aports.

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

# Fuso horário (America/Sao_Paulo) via symlink para a zona do tzdata
ln -sf /usr/share/zoneinfo/America/Sao_Paulo "$tmp"/etc/localtime

makefile root:root 0644 "$tmp"/etc/motd <<'EOF'

  Ibex Linux 0.1.0 — baseada em última versão estável do Alpine Linux
  Sistema live: nada é salvo no disco até você instalar.
  Para instalar:  setup-alpine
  Para rede:      o DHCP já deve ter configurado a eth0 (ip a)

EOF

mkdir -p "$tmp"/etc/network
makefile root:root 0644 "$tmp"/etc/network/interfaces <<EOF
auto lo
iface lo inet loopback

auto eth0
iface eth0 inet dhcp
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
# Precisam estar também na lista "apks" do mkimg.custom.sh.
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
EOF

rc_add devfs sysinit
rc_add dmesg sysinit
rc_add mdev sysinit
rc_add hwdrivers sysinit
rc_add modloop sysinit

rc_add hwclock boot
rc_add modules boot
rc_add sysctl boot
rc_add hostname boot
rc_add bootmisc boot
rc_add syslog boot

rc_add networking default
rc_add chronyd default
rc_add sshd default

rc_add mount-ro shutdown
rc_add killprocs shutdown
rc_add savecache shutdown

find "$tmp" -type d -exec chmod 755 {} +

tar -c -C "$tmp" etc | gzip -9n > "$HOSTNAME.apkovl.tar.gz"
