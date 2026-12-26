#!/bin/sh
# Checagem de higiene/contrato de release (Fase 0, 25/12/2026).
# Rejeita artefatos gerados nas árvores que vão para o pacote/ISO,
# verifica docs/MODULOS.md no checkout do ASAP e valida o contrato
# do hash do instalador do Nix. Não altera nada; só lê e falha.
#
# Uso: ASAP_SRC=/caminho/do/ibex-installer sh scripts/check-release-clean.sh
# Sem ASAP_SRC acessível, confere só a distro e avisa (auditoria
# isolada permissiva); IBEX_REQUIRE_ASAP_SRC=1 exige o checkout.
# Gerar ISO installer/netiso exige ASAP_SRC sempre (Makefile
# require-asap-src + build-iso.sh), mesmo sem a variável.
set -eu

cd "$(dirname "$0")/.."
# config.env define IBEX_ENABLE_NIX/ASAP_NIX_INSTALLER_SHA256
# (ambiente sobrescreve). Não sourceia se já vier do ambiente? A
# fonte versionada é config.env; ambiente tem prioridade porque
# config.env usa ${VAR:-padrao}.
. ./config.env

fail=0
err() { echo "ERRO: $*" >&2; fail=1; }

# 1. Artefatos gerados fora das pastas de build (out/work/repo/
#    aports/build são saída local e ficam fora do pacote).
scan_tree() {
	_label="$1"; _root="$2"
	_found="$(find "$_root" \
		\( -path "$_root/out" -o -path "$_root/work" \
		   -o -path "$_root/repo" -o -path "$_root/aports" \
		   -o -path "$_root/build" \) -prune -o \
		\( -name __pycache__ -o -name '*.pyc' -o -name '*.pyo' \
		   -o -name target -o -name run -o -name '*.log' \
		   -o -name '*.tmp' -o -name '*~' \) -print 2>/dev/null \
		| grep -v -e '/profiles/' -e '/overlay/' || true)"
	# 'run'/'target' só são artefato nos caminhos conhecidos do ASAP;
	# filtrar para não acusar diretório legítimo com esse nome.
	_found="$(printf '%s\n' "$_found" | grep -v '^$' | while IFS= read -r _p; do
		case "$_p" in
		*/__pycache__|*.pyc|*.pyo|*.log|*.tmp|*~) echo "$_p" ;;
		*/backend/target|*/backend/run) echo "$_p" ;;
		esac
	done)"
	if [ -n "$_found" ]; then
		err "artefatos gerados em $_label (remova antes do pacote/ISO):"
		printf '%s\n' "$_found" | sed 's/^/  /' >&2
	fi
}

scan_tree "distro" "$PWD"

ASAP_SRC="${ASAP_SRC:-$PWD/../ibex-installer}"
if [ -d "$ASAP_SRC" ]; then
	scan_tree "instalador (ASAP_SRC)" "$ASAP_SRC"
	# 2. Link de modules/README.md -> ../docs/MODULOS.md precisa
	#    existir no pacote distribuído (instalador/docs/).
	if [ ! -f "$ASAP_SRC/docs/MODULOS.md" ]; then
		err "$ASAP_SRC/docs/MODULOS.md não existe (link quebrado de modules/README.md)"
	fi
	# 3. Mesma fonte de verdade da política Nix: manifesto e helper
	#    referenciam ASAP_NIX_INSTALLER_SHA256 e o executor do
	#    manifesto está na allowlist do backend.
	_toml="$ASAP_SRC/modules/nix-home-manager.toml"
	if [ -f "$_toml" ]; then
		grep -q 'ASAP_NIX_INSTALLER_SHA256' "$_toml" \
			|| err "manifesto nix-home-manager.toml não referencia ASAP_NIX_INSTALLER_SHA256"
		_exec="$(sed -n 's/^executor = "\(.*\)"/\1/p' "$_toml" | head -1)"
		if [ -z "$_exec" ]; then
			err "manifesto nix-home-manager.toml sem executor (cairia no executor shell genérico)"
		elif ! grep -rq "\"$_exec\"" "$ASAP_SRC/backend/src/api.rs"; then
			err "executor '$_exec' do manifesto fora da allowlist em backend/src/api.rs"
		fi
	else
		err "manifesto $_toml não encontrado"
	fi
	grep -rq 'ASAP_NIX_INSTALLER_SHA256' "$ASAP_SRC/backend/src/helper.rs" \
		|| err "helper.rs não referencia ASAP_NIX_INSTALLER_SHA256"
	grep -rq 'IBEX_ENABLE_NIX' "$ASAP_SRC/backend/src/helper.rs" \
		|| err "helper.rs não referencia IBEX_ENABLE_NIX (política runtime da mídia)"
	grep -rq 'nix_available' "$ASAP_SRC/backend/src/installer.rs" \
		|| err "status do instalador não expõe nix_available ao frontend"
else
	echo "AVISO: checkout do ASAP não acessível em $ASAP_SRC; checagem do instalador pulada." >&2
	if [ "${IBEX_REQUIRE_ASAP_SRC:-0}" = "1" ]; then
		err "IBEX_REQUIRE_ASAP_SRC=1 e ASAP_SRC inacessível"
	fi
fi

# 4. Contrato Nix da mídia (Fase 0A): fonte única runtime é
#    IBEX_ENABLE_NIX=1 E ASAP_NIX_INSTALLER_SHA256 válido (64 hex),
#    gravados sempre em /etc/conf.d/ibex-installer pelos genapkovl
#    installer/netiso. Fonte versionada em config.env (hash vazio
#    por padrão = Nix indisponível nesta mídia, falha fechada).
#    Nix habilitado sem hash válido = build falha.
case "${IBEX_ENABLE_NIX:-0}" in
0|1) ;;
*) err "IBEX_ENABLE_NIX inválido (esperado 0 ou 1)" ;;
esac
_hash="${ASAP_NIX_INSTALLER_SHA256:-}"
case "$_hash" in
"") ;;
*[!0-9a-fA-F]*)
	err "ASAP_NIX_INSTALLER_SHA256 com caracteres inválidos (esperado 64 hex)" ;;
*)
	if [ "${#_hash}" -ne 64 ]; then
		err "ASAP_NIX_INSTALLER_SHA256 com ${#_hash} caracteres (esperado 64 hex)"
	fi ;;
esac
if [ "${IBEX_ENABLE_NIX:-0}" = "1" ] && [ -z "$_hash" ]; then
	err "IBEX_ENABLE_NIX=1 sem ASAP_NIX_INSTALLER_SHA256: defina o hash auditado em config.env (não invente um) ou desligue o Nix"
fi
_nix_available=0
if [ "${IBEX_ENABLE_NIX:-0}" = "1" ] && [ "${#_hash}" -eq 64 ]; then
	case "$_hash" in
	*[!0-9a-fA-F]*) ;;
	*) _nix_available=1 ;;
	esac
fi

# 5. Barreira estática do contrato de release (sem gerar ISO):
#    alvos de ISO exigem ASAP_SRC e os genapkovl gravam sempre o
#    conf.d do serviço com os dois valores exportados.
grep -q '^installer-iso: require-asap-src' Makefile \
	|| err "Makefile: installer-iso sem require-asap-src (ASAP_SRC opcional geraria ISO sem conferir o checkout)"
grep -q '^netiso-iso: require-asap-src' Makefile \
	|| err "Makefile: netiso-iso sem require-asap-src (ASAP_SRC opcional geraria ISO sem conferir o checkout)"
for _gen in profiles/genapkovl-installer.sh profiles/genapkovl-netiso.sh; do
	grep -q 'etc/conf.d/ibex-installer' "$_gen" \
		|| err "$_gen não grava /etc/conf.d/ibex-installer"
	grep -q 'export IBEX_ENABLE_NIX=' "$_gen" \
		|| err "$_gen não exporta IBEX_ENABLE_NIX no conf.d do serviço"
	grep -q 'export ASAP_NIX_INSTALLER_SHA256=' "$_gen" \
		|| err "$_gen não exporta ASAP_NIX_INSTALLER_SHA256 no conf.d do serviço"
	grep -q 'etc/init.d/ibex-installer' "$_gen" \
		|| err "$_gen não define o serviço ibex-installer (nome precisa casar com o conf.d)"
done

if [ "$fail" -ne 0 ]; then
	echo "check-release-clean: FALHOU" >&2
	exit 1
fi
echo "check-release-clean: OK (sem artefatos, contrato Nix válido; IBEX_ENABLE_NIX=${IBEX_ENABLE_NIX:-0}, nix_available_nesta_midia=$_nix_available)"
