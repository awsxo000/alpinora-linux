#!/bin/sh
# Compila os pacotes de packages-src/ e publica no repositório local repo/.
# Roda dentro de um ambiente Alpine com abuild configurado (chave gerada).
# O build da ISO (scripts/build-iso.sh) detecta repo/ e o coloca antes
# dos repositórios oficiais, então nossas correções têm prioridade.
#
# ABUILD pode ser sobrescrito (ex.: ABUILD="abuild -F" dentro de um
# chroot como root, onde o abuild recusa rodar sem -F).
set -eu

cd "$(dirname "$0")/.."
. ./config.env

ABUILD="${ABUILD:-abuild}"
REPO_DIR="$PWD/repo"
mkdir -p "$REPO_DIR/$ARCH"

export REPODEST="$REPO_DIR"

# Sem argumentos compila todos; com argumentos, só os pacotes
# nomeados (ex.: sh scripts/build-local-repo.sh asap).
for dir in packages-src/*/; do
	[ -f "$dir/APKBUILD" ] || continue
	if [ $# -gt 0 ]; then
		case " $* " in
		*" $(basename "$dir") "*) ;;
		*) continue ;;
		esac
	fi
	echo "==> Compilando $dir"
	# -d (sem checar/instalar dependências): nenhum pacote daqui tem
	# makedepends (asap é binário pronto, wallpapers é tarball,
	# ibex-desktop é meta-pacote). O -r antigo instalava os depends
	# de RUNTIME no host de build e quebrava no meta-pacote (KDE
	# inteiro; conflito mesa/pulseaudio no host, erro real em
	# 25/12/2026 na AlpineX). Se um pacote ganhar makedepends de
	# verdade, instale-as no ambiente de build antes daqui.
	(cd "$dir" && $ABUILD -d)
done

# O abuild publica em $REPODEST/<nome-do-diretório-pai>/$ARCH — aqui,
# repo/packages-src/$ARCH. Mas o mkimage espera o repositório em
# repo/$ARCH/APKINDEX.tar.gz (build-iso.sh passa --repository repo).
# Achata a publicação e regenera o índice assinado no lugar certo.
if [ -d "$REPO_DIR/packages-src/$ARCH" ]; then
	cp "$REPO_DIR/packages-src/$ARCH"/*.apk "$REPO_DIR/$ARCH/"
	rm -rf "$REPO_DIR/packages-src"
	(cd "$REPO_DIR/$ARCH" && apk index -o APKINDEX.tar.gz ./*.apk \
		&& abuild-sign APKINDEX.tar.gz)
fi

# Pacotes noarch (ex.: ibex-wallpapers) ficam no índice de
# $ARCH, mas o apk fetch procura o arquivo em repo/noarch/. Sem a
# cópia lá, o mkimage falha com "No such file or directory" mesmo
# com o .apk presente em repo/$ARCH (erro real em 22/12/2026, na
# máquina do Wilson; no chroot daqui o cache mascarava).
for apk_file in "$REPO_DIR/$ARCH"/*.apk; do
	[ -f "$apk_file" ] || continue
	if tar -xzOf "$apk_file" .PKGINFO 2>/dev/null \
		| grep -qx 'arch = noarch'; then
		mkdir -p "$REPO_DIR/noarch"
		cp "$apk_file" "$REPO_DIR/noarch/"
		echo "==> Pacote noarch copiado para repo/noarch/: $(basename "$apk_file")"
	fi
done

echo "==> Repositório local atualizado:"
ls -lh "$REPO_DIR/$ARCH"/
echo "Publicacao HTTPS (quando houver host/URL):"
echo "  sh scripts/publish-repo.sh   # ver docs/repositorio-apk.md"
