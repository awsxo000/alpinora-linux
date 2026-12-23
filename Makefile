.PHONY: iso installer-iso asap-package wallpapers-package iso-chroot test clean

# O instalador (ASAP) vive em repositório próprio
# (github.com/awsxo000/asap). Clone os dois lado a lado e o padrão
# ../asap funciona; fora disso, aponte ASAP_SRC para o checkout.
ASAP_SRC ?= $(CURDIR)/../asap

# Build dentro de um ambiente Alpine (host/container/chroot já Alpine)
# Perfil padrão vem de config.env; sobrescreva com PROFILE=<perfil>.
iso:
	sh scripts/build-iso.sh

# ISO instaladora direta (sem live KDE): boota no ASAP instalador.
# Pré-requisito: pacote asap no repositório local (make asap-package).
installer-iso:
	PROFILE=installer sh scripts/build-iso.sh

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
		echo "  make asap-package ASAP_SRC=/caminho/do/asap"; \
		exit 1; \
	fi
	@if [ ! -x "$(ASAP_SRC)/bin/asap" ]; then \
		echo "ERRO: $(ASAP_SRC)/bin/asap não existe ou não é executável."; \
		echo "Compile antes, no checkout do ASAP:  make build"; \
		exit 1; \
	fi
	rm -rf packages-src/asap/asap-src
	mkdir -p packages-src/asap/asap-src/bin
	cp "$(ASAP_SRC)/bin/asap" packages-src/asap/asap-src/bin/
	cp -R "$(ASAP_SRC)/modules" "$(ASAP_SRC)/frontend" \
		packages-src/asap/asap-src/
	cp "$(ASAP_SRC)/install-helper.sh" "$(ASAP_SRC)/LICENSE" \
		packages-src/asap/asap-src/
	tar -czf packages-src/asap/asap-src.tar.gz \
		-C packages-src/asap asap-src
	rm -rf packages-src/asap/asap-src
	cd packages-src/asap && $${ABUILD:-abuild} checksum
	sh scripts/build-local-repo.sh asap
	@echo "Pacote asap publicado em repo/. Agora: make installer-iso"

# Empacota os wallpapers/identidade da Alpinora como .apk no
# repositório local repo/. Pré-requisito dos perfis kde e installer
# (minha-distro-wallpapers não está nos repos oficiais).
# Roda dentro de um ambiente Alpine com abuild configurado (mesma
# exigência de scripts/build-local-repo.sh).
wallpapers-package:
	sh scripts/build-local-repo.sh minha-distro-wallpapers
	@echo "Pacote minha-distro-wallpapers publicado em repo/. Agora: make iso (live KDE) ou make installer-iso"

# Build a partir de qualquer Linux com root, via chroot do minirootfs
iso-chroot:
	bash scripts/build-in-chroot.sh

# Testa a ISO mais recente no QEMU
test:
	sh scripts/test-qemu.sh

clean:
	rm -rf work aports build/rootfs
