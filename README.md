# Ibex Linux

O Alpine Linux, pronto para o desktop — leve, estável e limpo.
Em desenvolvimento (alfa, sem download público ainda).
Site: https://ibex-linux.pages.dev/

O Ibex Linux é uma distribuição desktop baseada na **última versão estável do Alpine Linux**
(x86_64, OpenRC, musl, apk), com **KDE Plasma** (padrão) ou **GNOME**,
escolhidos durante a instalação — o mais limpo possível, mas completo:
temas padrão do ambiente, ferramentas fundamentais bem integradas ao
OpenRC, pacotes controlados por lista curada e correções nossas onde o
Alpine não cobre o desktop. **Nix/nixpkgs e Flatpak/Flathub são
opcionais, desligados por padrão**, ativáveis no instalador ou depois
quando a mídia traz o contrato verificado do Nix (ver `config.env`:
`IBEX_ENABLE_NIX=1` + hash auditado do instalador oficial); sem ele, o
instalador marca o Nix indisponível nesta mídia. Ativar não
pré-instala aplicativo nenhum.

## Como instala

**Netiso**: uma ISO enxuta que boota direto no **Ibex Installer**
(nosso instalador gráfico próprio, cage + Firefox em quiosque) e baixa
o sistema dos repositórios oficiais do Alpine durante a instalação —
**rede obrigatória**: sem conexão, o instalador não avança (e não
apaga disco nenhum). Instalação padrão simples: KDE, apagar o disco
com ext4, swap/boot automáticos; filesystem (ext4/XFS/Btrfs/F2FS),
LUKS, instalar ao lado e discos adicionais ficam na configuração
manual de armazenamento.

> **Secure Boot:** a ISO ainda não é assinada para Secure Boot.
> Desative o Secure Boot no firmware para instalar.
> Plano e detalhes: `docs/secure-boot-e-microcode.md`.

Estado atual e evidências de teste: `docs/netiso.md` e os relatórios
em `docs/`.

## Repositórios

- **Este repo** — a distro: perfis mkimage, listas curadas, APKBUILDs
  próprios, scripts e docs.
- [`asap`](https://github.com/awsxo000/ibex-installer): o ASAP (assistente) e o
  Ibex Installer, desenvolvidos em repo separado e consumidos aqui
  como pacote (`make asap-package ASAP_SRC=/caminho/do/ibex-installer`).
- Repositório APK próprio publicado por HTTPS: ainda não existe
  infraestrutura/URL; o ponto de configuração e o plano estão em
  `docs/repositorio-apk.md` (variáveis vazias por padrão).

## Compilar

Clone os dois repos lado a lado e siga
[`docs/estrutura-e-build.md`](docs/estrutura-e-build.md):

```sh
git clone https://github.com/awsxo000/ibex-linux
git clone https://github.com/awsxo000/ibex-installer
cd ibex-linux
make -C ../ibex-installer build
make asap-package && make wallpapers-package && make desktop-package
make netiso-iso
```

`make netiso-iso`/`installer-iso` exigem o checkout do ASAP
(`ASAP_SRC`, padrão `../ibex-installer`): sem ele, nenhum ISO do instalador é
gerado. Com ele, conferem antes se o tarball do ASAP corresponde ao
checkout (`scripts/check-asap-fresh.sh`) e a higiene/contrato de
release (`scripts/check-release-clean.sh`): se o instalador mudou e
o pacote não foi regenerado, o build para com a instrução em vez de
gerar ISO com instalador velho. Auditoria isolada da distro, sem
gerar ISO, é `make check-release` (sem `ASAP_SRC`, avisa e confere
só a distro).

## Documentação

- `docs/netiso.md` — ISO mínima que baixa o sistema (KDE/GNOME)
- `docs/controle-de-pacotes.md` — lista curada e repositório próprio
- `docs/repositorio-apk.md` — repositório HTTPS: plano e configuração
- `docs/secure-boot-e-microcode.md` — Secure Boot e microcode
- `docs/estrutura-e-build.md` — estrutura e build
- `docs/instalador-direto.md` — desenho da ISO instaladora direta
- `docs/estudo-agama-instalador.md` — estudo do Agama e plano do instalador
- `docs/idiomas-e-teclados-agama.md` — cobertura de idiomas/teclados

## Política da base Alpine

O Ibex não é preso a uma versão específica do Alpine no texto público. A política é acompanhar a última série estável do Alpine disponível no momento da construção da mídia. O canal `latest-stable` é resolvido no build, enquanto a série efetivamente usada em cada instalação deve ser registrada e mantida coerente — nunca misturada silenciosamente com outra série. Relatórios históricos podem citar a versão que foi testada naquela rodada.
