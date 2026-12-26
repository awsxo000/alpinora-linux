#!/bin/sh
# Publica o repositório local repo/ (asap, ibex-wallpapers,
# ibex-desktop, índice assinado) num host HTTPS escolhido pelo
# Wilson. NÃO há host/URL ainda (25/12/2026): sem as variáveis
# abaixo este script só explica o que falta — não inventa destino.
#
# Pré-requisitos (docs/repositorio-apk.md):
#   IBEX_REPO_URL=https://<host>/ibex/v3.25   (URL pública, sem / final)
#   IBEX_REPO_PUBLISH_TARGET=usuario@host:/srv/www/ibex/v3.25
#   IBEX_REPO_KEY_FILE=/caminho/chave-publica.rsa.pub
# Uso:
#   sh scripts/publish-repo.sh            # dry-run (rsync -n)
#   IBEX_REPO_PUBLISH_CONFIRM=1 sh scripts/publish-repo.sh
#   IBEX_REPO_PUBLISH_DELETE=1 ...        # também apaga órfãos lá
set -eu

cd "$(dirname "$0")/.."
. ./config.env

missing=""
[ -n "${IBEX_REPO_URL:-}" ] || missing="$missing IBEX_REPO_URL"
[ -n "${IBEX_REPO_PUBLISH_TARGET:-}" ] || missing="$missing IBEX_REPO_PUBLISH_TARGET"
[ -n "${IBEX_REPO_KEY_FILE:-}" ] || missing="$missing IBEX_REPO_KEY_FILE"
if [ -n "$missing" ]; then
	echo "Repositório próprio ainda não configurado; faltam:$missing" >&2
	echo "Defina em config.env (ou no ambiente) quando houver host/URL." >&2
	echo "Passo a passo: docs/repositorio-apk.md" >&2
	exit 1
fi
case "$IBEX_REPO_URL" in
https://*) ;;
*) echo "ERRO: IBEX_REPO_URL deve ser https://... (veio: '$IBEX_REPO_URL')" >&2; exit 1 ;;
esac
[ -f "$IBEX_REPO_KEY_FILE" ] || {
	echo "ERRO: IBEX_REPO_KEY_FILE='$IBEX_REPO_KEY_FILE' não existe." >&2; exit 1; }
[ -f "repo/$ARCH/APKINDEX.tar.gz" ] || {
	echo "ERRO: repo/$ARCH/APKINDEX.tar.gz ausente; gere os pacotes antes" >&2
	echo "(make asap-package / wallpapers-package / desktop-package)." >&2
	exit 1; }
command -v rsync >/dev/null 2>&1 || {
	echo "ERRO: rsync não encontrado neste ambiente." >&2; exit 1; }

echo "==> Pacotes a publicar em $IBEX_REPO_URL ($ARCH):"
ls -1 "repo/$ARCH"/*.apk
echo "==> Chave pública: $IBEX_REPO_KEY_FILE"
echo "==> Destino rsync: $IBEX_REPO_PUBLISH_TARGET"

# Publica repo/$ARCH e repo/noarch (pacotes noarch são procurados
# em <repo>/noarch/ pelo apk) + a chave pública ao lado, para
# conferência manual. A chave privada NUNCA sai da máquina de build.
set -- -av
[ -n "${IBEX_REPO_PUBLISH_DELETE:-}" ] && set -- "$@" --delete
if [ -z "${IBEX_REPO_PUBLISH_CONFIRM:-}" ]; then
	set -- "$@" --dry-run
	echo "==> DRY-RUN (defina IBEX_REPO_PUBLISH_CONFIRM=1 para publicar de verdade)"
fi
rsync "$@" "repo/$ARCH" "repo/noarch" "$IBEX_REPO_KEY_FILE" \
	"$IBEX_REPO_PUBLISH_TARGET/"
echo "==> Pronto. Confira: $IBEX_REPO_URL/$ARCH/APKINDEX.tar.gz"
