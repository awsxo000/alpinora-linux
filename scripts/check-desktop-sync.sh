#!/bin/sh
# Confere a sincronia packages/kde-plasma.txt (lista curada) x
# depends de packages-src/ibex-desktop/APKBUILD (meta-pacote).
# Os dois precisam listar o mesmo conjunto: divergir significa
# ISO live e sistema instalado com pacotes diferentes, ou
# "apk upgrade" do meta-pacote removendo/adicionando sem querer.
set -eu

cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Lista curada: uma entrada por linha, sem comentários/vazias.
sed 's/#.*//' packages/kde-plasma.txt \
	| awk 'NF {print $1}' | sort -u > "$tmp/kde-plasma.txt"

# depends="..." do APKBUILD (bloco multilinha até a aspa final).
awk '/^depends="/ {in_dep=1; sub(/^depends="/, "")}
     in_dep {print; if (/"[[:space:]]*$/) exit}' \
	packages-src/ibex-desktop/APKBUILD \
	| tr -d '"' | tr ' \t' '\n' | awk 'NF' | sort -u \
	> "$tmp/ibex-desktop.txt"

if cmp -s "$tmp/kde-plasma.txt" "$tmp/ibex-desktop.txt"; then
	echo "==> ibex-desktop sincronizado com packages/kde-plasma.txt ($(wc -l < "$tmp/kde-plasma.txt") pacotes)"
	exit 0
fi
echo "ERRO: packages/kde-plasma.txt e ibex-desktop/APKBUILD divergem:" >&2
echo "  (< só na lista curada; > só no meta-pacote)" >&2
diff "$tmp/kde-plasma.txt" "$tmp/ibex-desktop.txt" | grep '^[<>]' >&2 || true
echo "Ajuste os dois para o mesmo conjunto (e suba o pkgrel do" >&2
echo "ibex-desktop se o depends mudar)." >&2
exit 1
