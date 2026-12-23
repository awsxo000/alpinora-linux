# Limpeza de apps — candidatos para a v0.2

Direção do Wilson (21/12/2026): manter os temas padrão do KDE e, depois,
limpar os apps desnecessários. Este documento prepara essa decisão com
tamanhos reais (pacote isolado, sem contar dependências exclusivas dele).

## Maiores pesos da ISO

| Pacote | Tamanho instalado | Observação |
|---|---|---|
| plasma-workspace-wallpapers | 294 MiB | Pacote de wallpapers do Plasma. Maior item isolado. |
| firefox-esr | 265 MiB | Navegador. Essencial num desktop, mas é o 2º maior peso. |
| kdeplasma-addons | 10 MiB | Widgets e extras do Plasma. |
| font-noto-emoji | 10 MiB | Emojis coloridos. Manter: sem ele, emoji vira quadradinho. |
| font-noto | 9 MiB | Fonte principal. Manter. |

## Candidatos a remover (decisão do Wilson)

| Pacote | Tamanho | Por que pode sair |
|---|---|---|
| ~~plasma-workspace-wallpapers~~ | ~~294 MiB~~ | **Resolvido em 22/12/2026** (ver seção abaixo): substituído pelo pacote próprio `minha-distro-wallpapers` (~1,7 MB). |
| plasma-welcome | 3,2 MiB | Tela de boas-vindas do primeiro boot. Bonita, mas dispensável. |
| ocean-sound-theme | 2,1 MiB | Sons do sistema. Muita gente desativa. |
| kdeplasma-addons | 10 MiB | Widgets extras (clima, notas etc.). O Plasma funciona sem. |
| kinfocenter | 1,4 MiB | "Sobre o sistema" detalhado. O Configurações cobre o básico. |
| plasma-browser-integration | 0,5 MiB | Integração com extensão de navegador. Pouco usado. |
| plasma-disks | 0,5 MiB | Avisos de saúde de disco (SMART). Útil, mas opcional. |
| kmenuedit | 0,35 MiB | Editor de menu. Nicho. |
| kwalletmanager | 0,7 MiB | Gerenciador gráfico da carteira. O kwallet em si fica. |

## Manter (núcleo do desktop)

Dolphin, Konsole, Kitty, btop, Kate, Ark, Flameshot, Gwenview,
Okular, KCalc, Discover via Nix (loja de apps gráfica, só Flatpak),
OBS Studio via Nix (gravador de tela), Firefox, plasma-nm,
plasma-pa, SDDM + breeze, fontes Noto.

## Decisão de Wilson (22/12/2026)

- **plasma-systemmonitor sai** (System Monitor padrão do KDE não fica);
  entra o **btop** (1.4.8-r0 no community do Alpine 3.25) como monitor.
- Terminais: **Konsole fica** e entra o **Kitty** (0.48.2-r2).
- Aplicado em packages/kde-plasma.txt, profiles/mkimg.kde.sh (o perfil
  installer herda), genapkovl-kde.sh, meta-pacote e na lista de pacotes
  do destino no backend do ASAP. Os demais aplicativos ficam para
  depois, como Wilson pediu.

## Aplicativos padrão (decisão de Wilson, 22/12/2026)

- **Spectacle sai, Flameshot entra** (14.0.0-r0, community do Alpine
  3.25) como captura de tela padrão, em todas as listas consistentes
  (packages/kde-plasma.txt, profiles/mkimg.kde.sh — o installer herda
  os apks —, world do genapkovl-kde.sh, meta-pacote
  minha-distro-desktop r1 e lista do destino no `plan.rs` do ASAP,
  incluindo `flameshot-lang` no lugar de `spectacle-lang`).
  PrintScreen abre `flameshot gui` (ação Capture do
  org.flameshot.Flameshot.desktop): padrão no `/etc/skel` do perfil
  live (`kglobalshortcutsrc`) e reaplicado pelo módulo KDE do ASAP no
  sistema instalado, removendo a seção do Spectacle dos atalhos do
  usuário. No Wayland a captura passa pelo portal
  org.freedesktop.portal.Screenshot (xdg-desktop-portal-kde já na
  lista). Sem o pacote do Spectacle, nenhum atalho quebrado dele
  resta.
- **Ark e Dolphin confirmados por padrão** em todas as listas acima;
  os padrões de abertura vêm dos próprios desktop files (Dolphin:
  inode/directory, InitialPreference=10; Ark: tipos de arquivo
  compactado, InitialPreference=3), sem mimeapps nosso.
- **Discover só Flatpak**: o Discover do Alpine saiu das listas (não
  é mais instalado no destino nem no live, em vez de instalar e
  remover depois; a remoção segura do módulo KDE fica como rede de
  segurança para Alpine limpo). A loja é o `pkgs.kdePackages.discover`
  do Home Manager, cujo build no nixpkgs não tem backend de pacotes
  do sistema (sem PackageKit): backends Flatpak, KNewStuff
  (complementos do KDE) e fwupd (firmware). Aplicativos, só
  Flatpak/Flathub do usuário.
- **OBS Studio via Nix pré-instalado**: `pkgs.obs-studio` declarado no
  mesmo fragmento do Home Manager do Discover
  (asap-flatpak-discover.nix; fragmento antigo é migrado), baixado no
  primeiro boot junto com Nix/Flatpak/OpenGL como gravador de tela
  padrão. Captura no Plasma Wayland pela fonte Screen Capture
  (PipeWire) via portal.
- **Apps Nix no menu**: ao concluir o lote do primeiro boot, o helper
  reconstrói o índice do menu como o usuário (`kbuildsycoca6
  --noincremental` com XDG_DATA_DIRS explícito do perfil
  Nix/Flatpak), best-effort e com log; o módulo Flatpak + Discover
  faz o mesmo ao aplicar. Era o índice anterior ao primeiro boot que
  escondia Discover/OBS do menu.

## Correção futura relacionada

Os pacotes `-lang` (traduções) trazem **todos** os idiomas. Se quisermos
enxugar de verdade, dá para reempacotar só pt_BR + en no nosso
repositório (ver `docs/controle-de-pacotes.md`) — é uma correção típica
do nível 3.

## Por que limpar importa além do tamanho da ISO

No modo live, os pacotes são instalados na RAM durante o boot. Cada
100 MiB a menos é boot mais rápido e menos memória exigida da máquina
do usuário. A meta é a ISO caber confortável num pendrive de 4 GB e o
live rodar bem com 4 GB de RAM.

## Wallpapers próprios da Alpinora (decisão de Wilson, 22/12/2026)

Wilson aprovou a primeira leva de wallpapers próprios e mandou
empacotar: `plasma-workspace-wallpapers` (294 MiB instalados,
309.099.121 bytes no índice do Alpine 3.25) saiu de todas as listas
(packages/kde-plasma.txt, profiles/mkimg.kde.sh — o installer herda —,
world do genapkovl-kde.sh, meta-pacote minha-distro-desktop r2 e lista
do destino no `plan.rs` do ASAP) e entrou o pacote nosso
`minha-distro-wallpapers` 0.2.0 (~1,7 MB instalados): Pico Aurora
(padrão, via link wallpapers/Next), Noite Alpina, Névoa Clara e
Facetas, e fundo do SDDM. Sem temas globais próprios: Wilson corrigiu
o rumo em 22/12/2026 à noite — KDE limpo com temas padrão Breeze;
os temas org.alpinora{.dark}.desktop da 0.2.0-r0/r1 foram removidos
na r2, e identidade extra vai pelo site do projeto. Economia: ~293 MiB instalados e ~307 MB de download na ISO.
Nenhum pacote do KDE depende de plasma-workspace-wallpapers
(conferido no APKINDEX: plasma-desktop/plasma-workspace/breeze não o
listam). Os demais candidatos acima seguem aguardando aprovação item
a item — nada mais foi removido.
