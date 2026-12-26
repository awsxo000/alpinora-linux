.PHONY: iso installer-iso netiso-iso asap-package wallpapers-package desktop-package check-asap check-desktop-sync check-release require-asap-src iso-chroot test clean

# O instalador (ASAP) vive em repositório próprio
# (github.com/awsxo000/ibex-installer). Clone os dois lado a lado e o padrão
# ../ibex-installer funciona; fora disso, aponte ASAP_SRC para o checkout.
ASAP_SRC ?= $(CURDIR)/../ibex-installer

# Build dentro de um ambiente Alpine (host/container/chroot já Alpine)
# Perfil padrão vem de config.env; sobrescreva com PROFILE=<perfil>.
iso:
	sh scripts/build-iso.sh

# Contrato de release (Fase 0A, 25/12/2026): gerar ISO com o
# instalador exige o checkout do ASAP acessível via ASAP_SRC —
# sem ele, frescura/documentação/allowlist não são conferidas e a
# ISO NÃO é gerada. Auditoria isolada continua permissiva:
# "make check-release" sem ASAP_SRC só avisa e confere a distro.
require-asap-src:
	@if [ -z "$(ASAP_SRC)" ] || [ ! -d "$(ASAP_SRC)" ] \
		|| [ ! -f "$(ASAP_SRC)/docs/MODULOS.md" ] \
		|| [ ! -f "$(ASAP_SRC)/modules/nix-home-manager.toml" ] \
		|| [ ! -f "$(ASAP_SRC)/frontend/index.html" ] \
		|| [ ! -f "$(ASAP_SRC)/backend/src/helper.rs" ]; then \
		echo "ERRO: ASAP_SRC obrigatório para gerar ISO do instalador/netiso." >&2; \
		echo "  ASAP_SRC='$(ASAP_SRC)' não é um checkout completo do ASAP" >&2; \
		echo "  (esperado: backend/, frontend/, modules/ e docs/MODULOS.md)." >&2; \
		echo "  Aponte para o checkout e tente de novo, por exemplo:" >&2; \
		echo "    make netiso-iso ASAP_SRC=/caminho/do/ibex-installer" >&2; \
		echo "  Sem gerar ISO, a auditoria isolada é: make check-release" >&2; \
		exit 1; \
	fi

# ISO instaladora direta (sem live KDE): boota no ASAP instalador.
# Pré-requisito: pacote asap no repositório local (make asap-package).
installer-iso: require-asap-src check-asap check-release
	PROFILE=installer IBEX_REQUIRE_ASAP_SRC=1 ASAP_SRC="$(ASAP_SRC)" sh scripts/build-iso.sh

# ISO netiso: instalador mínimo que baixa o sistema (KDE/GNOME)
# durante a instalação — rede obrigatória. Embute só o repo local
# pequeno (asap, wallpapers, meta desktop). Pré-requisitos:
# make asap-package,
# make wallpapers-package e make desktop-package.
# Desenho/tamanho: docs/netiso.md.
netiso-iso: require-asap-src check-asap check-release
	PROFILE=netiso IBEX_REQUIRE_ASAP_SRC=1 ASAP_SRC="$(ASAP_SRC)" sh scripts/build-iso.sh

# Frescura do tarball do ASAP vs checkout (ASAP_SRC): falha se o
# instalador mudou e o pacote nao foi regenerado. Sem checkout
# acessivel, avisa sem falhar (IBEX_REQUIRE_ASAP_SRC=1 exige).
check-asap:
	IBEX_REQUIRE_ASAP_SRC="$(IBEX_REQUIRE_ASAP_SRC)" ASAP_SRC="$(ASAP_SRC)" sh scripts/check-asap-fresh.sh

# Higiene/contrato de release: sem artefatos gerados (__pycache__,
# *.pyc, backend/target, backend/run, logs), docs/MODULOS.md
# presente no ASAP e hash do instalador Nix válido (build falha
# com IBEX_ENABLE_NIX=1 sem hash auditado em config.env).
# Isolado, sem ASAP_SRC acessível, avisa e confere só a distro
# (auditoria); nos alvos de ISO o require-asap-src barra antes.
check-release:
	IBEX_REQUIRE_ASAP_SRC="$(IBEX_REQUIRE_ASAP_SRC)" ASAP_SRC="$(ASAP_SRC)" sh scripts/check-release-clean.sh

# packages/kde-plasma.txt x depends do ibex-desktop: mesmo conjunto.
check-desktop-sync:
	sh scripts/check-desktop-sync.sh

# Meta-pacote desktop (KDE) no repositório local repo/.
# Pré-requisito da netiso (vai embutido no repo local da ISO).
desktop-package: check-desktop-sync
	sh scripts/build-local-repo.sh ibex-desktop
	@echo "Pacote ibex-desktop publicado em repo/. Agora: make netiso-iso"

# Empacota o ASAP como .apk no repositório local repo/.
# Uso: make asap-package ASAP_SRC=/caminho/do/checkout-do-asap
# O checkout precisa do binário compilado (rode "make build" no
# ASAP antes). Gera packages-src/asap/asap-src.tar.gz a partir do
# checkout, atualiza os checksums e compila com abuild.
# Roda dentro de um ambiente Alpine com abuild configurado (mesma
# exigência de scripts/build-local-repo.sh).
asap-package:
	@if [ -z "$(ASAP_SRC)" ]; then \
		echo "ERRO: informe o checkout do ASAP:"; \
		echo "  make asap-package ASAP_SRC=/caminho/do/ibex-installer"; \
		exit 1; \
	fi
	@if [ ! -x "$(ASAP_SRC)/bin/asap" ]; then \
		echo "ERRO: $(ASAP_SRC)/bin/asap não existe ou não é executável."; \
		echo "Compile antes, no checkout do ASAP:  make build"; \
		exit 1; \
	fi
	@if [ ! -f "$(ASAP_SRC)/modules/nix-home-manager/home.nix.tpl" ]; then \
		echo "ERRO: $(ASAP_SRC)/modules/nix-home-manager/home.nix.tpl não existe."; \
		echo "O backend embute esse template (include_str!) e o instalador o copia"; \
		echo "para o destino; aponte ASAP_SRC para a raiz completa do ASAP"; \
		echo "(backend/, frontend/ e modules/ lado a lado)."; \
		exit 1; \
	fi
	rm -rf packages-src/asap/asap-src
	mkdir -p packages-src/asap/asap-src/bin
	cp "$(ASAP_SRC)/bin/asap" packages-src/asap/asap-src/bin/
	cp -R "$(ASAP_SRC)/modules" "$(ASAP_SRC)/frontend" \
		packages-src/asap/asap-src/
	@test -f packages-src/asap/asap-src/modules/nix-home-manager/home.nix.tpl \
		|| { echo "ERRO: template home.nix.tpl não entrou no staging do pacote asap"; exit 1; }
	@test -f packages-src/asap/asap-src/frontend/index.html \
		|| { echo "ERRO: frontend/index.html não entrou no staging do pacote asap"; exit 1; }
	@ls packages-src/asap/asap-src/modules/*.toml >/dev/null 2>&1 \
		|| { echo "ERRO: nenhum manifesto modules/*.toml no staging do pacote asap"; exit 1; }
	cp "$(ASAP_SRC)/install-helper.sh" "$(ASAP_SRC)/LICENSE" \
		packages-src/asap/asap-src/
	# --owner/--group 0: sem isso o tarball carrega o gid do host
	# (ex.: nogroup) e o abuild falha no unpack em chroot/bwrap.
	# Deterministico (--sort=name/--mtime fixo/gzip -n): mesmo
	# conteudo = mesmo tarball = mesmo hash (frescura/checksums).
	tar --owner=0 --group=0 --numeric-owner --sort=name \
		--mtime='@0' -cf - -C packages-src/asap asap-src \
		| gzip -n > packages-src/asap/asap-src.tar.gz
	sha256sum packages-src/asap/asap-src.tar.gz
	rm -rf packages-src/asap/asap-src
	cd packages-src/asap && $${ABUILD:-abuild} checksum
	sh scripts/build-local-repo.sh asap
	@echo "Pacote asap publicado em repo/. Agora: make installer-iso"

# Empacota os wallpapers/identidade do Ibex Linux como .apk no
# repositório local repo/. Pré-requisito dos perfis kde e installer
# (ibex-wallpapers não está nos repos oficiais).
# Roda dentro de um ambiente Alpine com abuild configurado (mesma
# exigência de scripts/build-local-repo.sh).
wallpapers-package:
	sh scripts/build-local-repo.sh ibex-wallpapers
	@echo "Pacote ibex-wallpapers publicado em repo/. Agora: make iso (live KDE) ou make installer-iso"

# Build a partir de qualquer Linux com root, via chroot do minirootfs
iso-chroot:
	bash scripts/build-in-chroot.sh

# Testa a ISO mais recente no QEMU
test:
	sh scripts/test-qemu.sh

clean:
	rm -rf work aports build/rootfs
