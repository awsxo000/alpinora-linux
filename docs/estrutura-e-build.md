# Estrutura dos repositórios e como compilar

O projeto vive em **dois repositórios**:

- [`alpinora-linux`](https://github.com/awsxo000/ibex-linux) — a
  distro: perfis mkimage, listas curadas de pacotes, APKBUILDs próprios,
  scripts de build/teste e documentação.
- [`asap`](https://github.com/awsxo000/ibex-installer) — o nosso instalador
  próprio, em repo separado; a distro o consome como pacote `.apk` no
  repositório local da ISO.

Estrutura deste repo:

```
.                    # distro Ibex Linux
├── config.env       # nome, versão, branch do Alpine, localização
├── profiles/        # perfis de imagem (installer, netiso, kde, custom, desktop)
├── packages/        # listas curadas de pacotes
├── packages-src/    # APKBUILDs próprios (asap, wallpapers, desktop)
├── overlay/         # arquivos do sistema instalado
├── scripts/         # build da ISO, repo local, teste em QEMU
└── docs/            # estudos, decisões, protótipos e relatórios
```

## Compilar a ISO instaladora

Pré-requisitos: ambiente Alpine com ferramentas de build e `abuild`
configurado (chave própria), Rust/cargo do Alpine.

Clone os dois repos lado a lado (o `Makefile` procura o ASAP em
`../ibex-installer` por padrão; fora disso, passe `ASAP_SRC=/caminho/do/ibex-installer`):

```sh
git clone https://github.com/awsxo000/ibex-linux
git clone https://github.com/awsxo000/ibex-installer
cd ibex-linux

# 1. Compilar o instalador (gera ../ibex-installer/bin/asap)
make -C ../ibex-installer build

# 2. Empacotar ASAP e wallpapers no repositório local repo/
make asap-package
make wallpapers-package

# 3. Gerar a ISO instaladora direta (sem live KDE)
make installer-iso
```

## Compilar a netiso

A netiso é a ISO mínima que baixa o sistema (KDE/GNOME)
durante a instalação — rede obrigatória, ~1,0–1,15 GiB estimados.
Desenho completo em [`netiso.md`](netiso.md):

```sh
make asap-package && make wallpapers-package && make desktop-package
make netiso-iso
```

A ISO sai em `out/`. Para testar em VM: `make test` (QEMU) ou boote a
ISO num disco descartável (≥ 25 GB, UEFI, 2 GB+ de RAM).

## O que não está no repo

Artefatos gerados e binários ficam fora do Git (ver `.gitignore`):
ISOs e partes (`out/`), pacotes `.apk` e índices (`repo/`), caches de
build (`build/`) e o tarball de fontes do ASAP gerado pelo
`make asap-package`. O tarball dos wallpapers
(`packages-src/ibex-wallpapers/*.tar.gz`, referenciado pelo
APKBUILD) também é binário e fica fora: quem clonar precisa regenerá-lo
a partir das imagens do pacote. Os binários do instalador seguem a mesma regra no repo dele.
