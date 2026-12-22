# Alpinora Linux

**O Alpine, pronto para o desktop.**

A Alpinora Linux é uma distribuição baseada no [Alpine Linux](https://alpinelinux.org/),
que leva a leveza e a estabilidade do Alpine — conhecido nos servidores e roteadores —
para o computador de mesa, pronta para usar.

> ⚠️ **Em desenvolvimento.** Ainda não há ISO para download.

## Por quê

O Alpine é leve, rápido e estável, mas nasceu para servidores: faltam aplicativos de
desktop e a configuração inicial é manual. A Alpinora resolve isso entregando o sistema
pronto e suprindo a falta de aplicativos com duas fontes maduras:

- **Flatpak / Flathub** (com o Discover) para aplicativos gráficos;
- **nixpkgs**, via Nix e Home Manager, para o restante do ecossistema.

## O que vem pronto

- KDE Plasma
- PipeWire (áudio)
- Bluetooth
- NetworkManager (rede)
- Energia e swap configurados
- OpenRC como sistema de init

## ASAP

O **ASAP** (Alpine Setup Assistant Program) acompanha a Alpinora como assistente de
verificação e orientação: ele verifica o seu sistema e mostra o caminho para tarefas
pequenas — por exemplo, como usar o Nix — sem aplicar alterações por você.

## Estado do projeto

Em desenvolvimento ativo. Este repositório guarda o trabalho da distribuição;
o site do projeto vive em um repositório separado.
