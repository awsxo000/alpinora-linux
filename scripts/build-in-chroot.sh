#!/bin/bash
# Roda num host Linux qualquer (Ubuntu/Debian etc.) como root.
# Baixa o minirootfs do Alpine, monta um chroot e chama scripts/build-iso.sh lá dentro.
# É o caminho usado para gerar a primeira ISO de teste sem Docker.
set -euo pipefail

cd "$(dirname "$0")/.."
. ./config.env

ROOTFS="$PWD/build/rootfs"
mkdir -p build out

if [ -n "${ALPINE_VERSION:-}" ]; then
	TARBALL="alpine-minirootfs-${ALPINE_VERSION}-${ARCH}.tar.gz"
else
	echo "==> Resolvendo o minirootfs mais recente em Alpine ${ALPINE_BRANCH}"
	_listing_url="https://dl-cdn.alpinelinux.org/alpine/${ALPINE_BRANCH}/releases/${ARCH}/"
	TARBALL="$(curl --proto '=https' -fsSL "$_listing_url" \
		| grep -oE "alpine-minirootfs-[0-9][0-9.]*-${ARCH}\.tar\.gz" \
		| sort -Vu | tail -n 1)"
	if [ -z "$TARBALL" ]; then
		echo "ERRO: não foi possível resolver um minirootfs em $_listing_url" >&2
		exit 1
	fi
	ALPINE_VERSION="${TARBALL#alpine-minirootfs-}"
	ALPINE_VERSION="${ALPINE_VERSION%-${ARCH}.tar.gz}"
fi
URL="https://dl-cdn.alpinelinux.org/alpine/${ALPINE_BRANCH}/releases/${ARCH}/${TARBALL}"
echo "==> Base Alpine selecionada: série/versão ${ALPINE_VERSION} (canal ${ALPINE_BRANCH})"

if [ ! -f "build/$TARBALL" ]; then
	echo "==> Baixando $TARBALL"
	curl --proto '=https' -fL -o "build/$TARBALL" "$URL"
fi
# O checksum é conferido em toda execução, não só no download: um
# tarball pré-existente (cópia manual, download interrompido, arquivo
# trocado) entra no chroot como root sem passar por verificação
# nenhuma se só o caminho de download conferir.
if [ ! -f "build/$TARBALL.sha256" ]; then
	curl --proto '=https' -fL -o "build/$TARBALL.sha256" "$URL.sha256"
fi
(cd build && sha256sum -c "$TARBALL.sha256")

if [ ! -x "$ROOTFS/bin/sh" ]; then
	echo "==> Extraindo rootfs"
	mkdir -p "$ROOTFS"
	# --no-same-owner: alguns ambientes (containers) não permitem chown
	# para gids do Alpine (ex.: shadow=42); extrair como root funciona igual.
	tar --no-same-owner -xzf "build/$TARBALL" -C "$ROOTFS"
fi

cp /etc/resolv.conf "$ROOTFS/etc/resolv.conf"
cp /etc/hosts "$ROOTFS/etc/hosts" 2>/dev/null || true

echo "==> Copiando projeto para dentro do chroot"
mkdir -p "$ROOTFS/root/alpine-distro"
tar -cf - --exclude=build --exclude=out --exclude=work --exclude=aports . \
	| tar -xf - -C "$ROOTFS/root/alpine-distro"

echo "==> Build dentro do chroot"
# bubblewrap monta /dev, /proc e /sys sem precisar de privilégios de mount
# no host (funciona até dentro de containers). Sem bwrap, cai para chroot
# clássico com mounts manuais.
if command -v bwrap >/dev/null 2>&1; then
	# SSL_CERT_FILE + bundle do host: o apk precisa apontar explicitamente
	# para o bundle, e ambientes atrás de proxy TLS só confiam na CA do host.
	CA_BIND=()
	if [ -f /etc/ssl/certs/ca-certificates.crt ]; then
		CA_BIND=(--bind /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/ca-certificates.crt)
	fi
	bwrap \
		--bind "$ROOTFS" / \
		--dev /dev \
		--proc /proc \
		--ro-bind /sys /sys \
		--bind /etc/resolv.conf /etc/resolv.conf \
		--bind /etc/hosts /etc/hosts \
		"${CA_BIND[@]}" \
		--setenv HOME /root \
		--setenv SSL_CERT_FILE /etc/ssl/certs/ca-certificates.crt \
		--setenv GIT_SSL_CAINFO /etc/ssl/certs/ca-certificates.crt \
		--setenv CURL_CA_BUNDLE /etc/ssl/certs/ca-certificates.crt \
		--chdir /root/alpine-distro \
		/bin/sh -c 'set -eu; apk update; sh scripts/build-iso.sh'
else
	cleanup() {
		for m in dev/pts dev proc sys; do
			umount -l "$ROOTFS/$m" 2>/dev/null || true
		done
	}
	trap cleanup EXIT
	mount -t proc proc "$ROOTFS/proc"
	mount --bind /sys "$ROOTFS/sys"
	mount --bind /dev "$ROOTFS/dev"
	mkdir -p "$ROOTFS/dev/pts"
	mount -t devpts devpts "$ROOTFS/dev/pts"
	HOME=/root chroot "$ROOTFS" /bin/sh -c '
		set -eu
		apk update
		cd /root/alpine-distro
		sh scripts/build-iso.sh
	'
fi

echo "==> Copiando ISO para ./out"
cp -v "$ROOTFS/root/alpine-distro/out"/*.iso out/ 2>/dev/null || true
cp -v "$ROOTFS/root/alpine-distro/out"/SHA256SUMS out/ 2>/dev/null || true
ls -lh out/
