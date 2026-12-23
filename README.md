# Alpinora Linux

O Alpine Linux, pronto para o desktop — leve, estável e com Flatpak +
nixpkgs. Em desenvolvimento.

A Alpinora é uma distribuição desktop baseada no **Alpine Linux 3.25**
(x86_64, OpenRC, musl, apk), com **KDE Plasma** o mais limpo possível,
mas completo: temas padrão do KDE, ferramentas fundamentais bem
integradas ao OpenRC, pacotes controlados por lista curada e
repositório próprio, com correções nossas onde o Alpine não cobre o
desktop.

## Como instala

**ISO instaladora direta, sem live KDE** — o live do Alpine instala os
pacotes em RAM e exigiria memória demais; aqui a ISO boota num ambiente
mínimo (cage + Firefox em quiosque) com o **nosso instalador gráfico
próprio** e instala direto no disco a partir do repositório offline da
ISO, com meta de **2 GB de RAM**. O sistema já nasce pronto: áudio,
Bluetooth, rede, fontes, integração KDE/OpenRC, energia/swap, Nix +
Home Manager, Flatpak + Discover e OpenGL configurados durante a
instalação (o que depende de rede conclui sozinho no primeiro boot).

Estado atual e evidências de teste: `docs/relatorio-instalador-v7.md`.

## Repositórios

- **Este repo** (`alpinora-linux`): a distro — perfis mkimage, listas
  curadas, APKBUILDs próprios, scripts e docs.
- [`asap`](https://github.com/awsxo000/asap): o nosso instalador
  próprio, desenvolvido em repo separado e consumido aqui como pacote.

## Compilar

Clone os dois repos lado a lado e siga
[`docs/estrutura-e-build.md`](docs/estrutura-e-build.md):

```sh
git clone https://github.com/awsxo000/alpinora-linux
git clone https://github.com/awsxo000/asap
cd alpinora-linux
make -C ../asap build
make asap-package && make wallpapers-package
make installer-iso
```

## Documentação

- `docs/estudo-agama-instalador.md` — estudo do Agama e plano do instalador
- `docs/relatorio-instalador-v7.md` — implementação, testes e limites
- `docs/idiomas-e-teclados-agama.md` — cobertura de idiomas/teclados
- `docs/instalador-direto.md` — desenho da ISO instaladora direta
- `docs/controle-de-pacotes.md` — lista curada e repositório próprio
