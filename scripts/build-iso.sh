#!/bin/sh
# Roda DENTRO de um ambiente Alpine (host Alpine, container ou chroot).
# Gera a ISO com o mkimage oficial do aports.
set -eu

cd "$(dirname "$0")/.."
. ./config.env

OUTDIR="${OUTDIR:-$PWD/out}"
WORKDIR="${WORKDIR:-$PWD/work}"
mkdir -p "$OUTDIR" "$WORKDIR" "$HOME/tmp"
export TMPDIR="$HOME/tmp"

# Pacotes nossos que não existem nos repositórios oficiais e vêm do
# repositório local: sem eles o mkimage falharia no meio com um erro
# críptico de dependência; melhor parar aqui com a instrução certa.
# - minha-distro-wallpapers: wallpapers/identidade da Alpinora, na
#   lista do KDE (perfis kde e installer).
# - asap: assistente/instalador (só perfil installer).
require_local_pkg() {
	if ! ls "$PWD"/repo/"$ARCH"/"$1"-*.apk >/dev/null 2>&1; then
		echo "ERRO: perfil '$PROFILE' exige o pacote $1 no" >&2
		echo "repositório local (repo/$ARCH/$1-*.apk não encontrado)." >&2
		echo "Gere-o antes de buildar a ISO:" >&2
		echo "  $2" >&2
		exit 1
	fi
	echo "==> Pacote $1 presente no repositório local"
}
case "$PROFILE" in
kde|installer)
	require_local_pkg minha-distro-wallpapers "make wallpapers-package"
	;;
esac
if [ "$PROFILE" = "installer" ]; then
	require_local_pkg asap \
		"make asap-package ASAP_SRC=/caminho/do/asap  # e depois: make installer-iso"
fi

echo "==> Instalando ferramentas de build"
apk add --no-cache abuild alpine-conf alpine-sdk syslinux xorriso \
	squashfs-tools grub grub-efi mtools dosfstools git bash fakeroot

if ! id build >/dev/null 2>&1; then
	echo "==> Criando usuário de build"
	adduser -D build -G abuild
fi

echo "==> Gerando chaves de assinatura (se ainda não existirem)"
# Preferimos gerar como usuário build; em ambientes restritos (ex.: chroot
# via bubblewrap, onde su não consegue trocar de grupo) caímos para root.
BUILD_AS_ROOT=0
# -n = não-interativo (sem isso o abuild-keygen espera um Enter no terminal
# e o build trava). PACKAGER define o nome do arquivo da chave.
export PACKAGER="${PACKAGER:-Minha Distro Builder <builder@minha-distro.local>}"
if ! ls /home/build/.config/abuild/*.rsa >/dev/null 2>&1 \
	&& ! ls "$HOME"/.config/abuild/*.rsa >/dev/null 2>&1; then
	if su build -c "PACKAGER='$PACKAGER' abuild-keygen -a -n" 2>/dev/null; then
		cp /home/build/.config/abuild/*.rsa.pub /etc/apk/keys/ 2>/dev/null || true
	else
		echo "   (su build indisponível; gerando chave como root)"
		BUILD_AS_ROOT=1
		abuild-keygen -a -n
		cp "$HOME"/.config/abuild/*.rsa.pub /etc/apk/keys/ 2>/dev/null || true
	fi
elif ls "$HOME"/.config/abuild/*.rsa >/dev/null 2>&1; then
	BUILD_AS_ROOT=1
fi

echo "==> Baixando aports ($APORTS_BRANCH)"
if [ -d aports/.git ]; then
	git -C aports fetch --depth=1 origin "$APORTS_BRANCH"
	git -C aports checkout -f FETCH_HEAD
else
	git clone --depth=1 --branch "$APORTS_BRANCH" \
		https://gitlab.alpinelinux.org/alpine/aports.git aports
fi

echo "==> Instalando perfis customizados"
cp profiles/mkimg.*.sh aports/scripts/
cp profiles/genapkovl-*.sh aports/scripts/ 2>/dev/null || true
chmod +x aports/scripts/genapkovl-*.sh 2>/dev/null || true

# Repositório local (nossos pacotes/correções) tem prioridade sobre os
# oficiais: entra primeiro na lista de --repository do mkimage.
LOCAL_REPO_ARG=""
if [ -f "$PWD/repo/$ARCH/APKINDEX.tar.gz" ]; then
	echo "==> Repositório local detectado: repo/$ARCH (prioridade máxima)"
	LOCAL_REPO_ARG="--repository $PWD/repo"
fi

echo "==> Gerando ISO do perfil '$PROFILE'"
# O mkimage roda a partir de aports/scripts: ele procura o script do
# apkovl (genapkovl-<perfil>.sh) no diretório atual para calcular o
# checksum da seção. Rodando de outro diretório, o checksum falha e o
# cache de seções reaproveita um apkovl antigo sem perceber mudanças.
MKIMAGE_CMD="cd $PWD/aports/scripts && sh mkimage.sh \
	--tag $ALPINE_BRANCH \
	--outdir $OUTDIR \
	--workdir $WORKDIR \
	--arch $ARCH \
	$LOCAL_REPO_ARG \
	--repository $REPO_MAIN \
	--repository $REPO_COMMUNITY \
	--profile $PROFILE \
	--hostkeys"

if [ "$(id -u)" = "0" ] && [ "$BUILD_AS_ROOT" = "0" ]; then
	chown -R build:abuild "$PWD" "$OUTDIR" "$WORKDIR" 2>/dev/null || true
	su build -c "export TMPDIR=/home/build/tmp && mkdir -p /home/build/tmp && $MKIMAGE_CMD"
else
	# Rodando como root (ex.: chroot via bubblewrap, onde o su não troca
	# de usuário): o mkimage cria o apkroot com "apk add --no-chown", e o
	# apk-tools 3 recusa esse modo (usermode) para root. Pré-criamos o
	# apkroot do jeito normal; o mkimage detecta que ele já existe e pula
	# essa etapa, usando os repositórios que deixamos configurados.
	APKROOT="$WORKDIR/apkroot-$ARCH"
	if [ ! -e "$APKROOT/etc/apk/world" ]; then
		echo "==> Pré-criando apkroot para build como root"
		mkdir -p "$APKROOT/etc/apk/cache" "$APKROOT/etc/apk/keys"
		apk --arch "$ARCH" --root "$APKROOT" add --initdb
	fi
	# O mkimage só escreve repositories/keys quando CRIA o apkroot;
	# com o cache reaproveitado, o repositório local (pacote asap) e
	# a chave do builder ficavam de fora e o apk dizia "asap (no such
	# package)" (erro real em 22/12/2026). Reescreve sempre.
	mkdir -p "$APKROOT/etc/apk/keys"
	cp /etc/apk/keys/* "$APKROOT/etc/apk/keys/" 2>/dev/null || true
	{
		if [ -f "$PWD/repo/$ARCH/APKINDEX.tar.gz" ]; then
			printf '%s\n' "$PWD/repo"
		fi
		printf '%s\n%s\n' "$REPO_MAIN" "$REPO_COMMUNITY"
	} > "$APKROOT/etc/apk/repositories"
	eval "$MKIMAGE_CMD"
fi

echo "==> ISO gerada:"
ls -lh "$OUTDIR"/*.iso
cd "$OUTDIR" && sha256sum *.iso | tee SHA256SUMS
