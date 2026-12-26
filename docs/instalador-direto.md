# Decisão: ISO instaladora direta (sem live KDE)

Data: 22/12/2026. Decisão tomada com Wilson, que delegou a escolha.

## Problema

No modo live atual (apkovl + `/etc/apk/world`), o boot instala todos os
pacotes do KDE (~3,6 GiB) numa tmpfs em RAM. Resultado: o live pede
6 GB de RAM no mínimo (8 GB recomendado) e quebra em máquinas menores.
Um live que bootasse bem com 2 GB exigiria trocar o modelo do Alpine
por um rootfs squashfs somente-leitura com overlay — viável, mas é um
initramfs próprio para manter, e ainda assim faltaria o instalador.

## Decisão

A ISO boota direto no **instalador**, sem desktop live:

1. **Instalador gráfico bonito, estilo Agama (openSUSE) / Anaconda
   (Fedora)** — pedido explícito do Wilson em 22/12/2026. A base é o
   próprio ASAP, cuja interface já nasceu inspirada no Agama: backend
   Rust + SPA local, exibida em modo quiosque num compositor Wayland
   mínimo (cage/weston) com navegador, sem carregar o KDE. Só pacotes
   do instalador no `world` do apkovl. Meta: bootar e instalar com
   1–2 GB de RAM.
2. **Pacotes do KDE continuam na ISO** (lista `apks` do perfil), como
   repositório local offline. Eles não são instalados na RAM; são
   instalados direto no disco de destino.
3. **Instalação no disco** — particionamento (UEFI/GPT: ESP + raiz;
   ext4 na primeira versão), `apk add --root <destino>` com a lista
   curada, configurações do overlay aplicadas no destino (usuário,
   ABNT2, pt_BR, fuso, serviços OpenRC, SDDM), bootloader e fstab.
4. **Módulos aplicados durante a instalação** — pedido explícito do
   Wilson: o sistema já nasce com todos os módulos do ASAP
   configurados (KDE/OpenRC, áudio, Bluetooth, rede, energia/swap,
   fontes, Nix + Home Manager, Flatpak + Discover, OpenGL), sem o
   usuário precisar executar o assistente depois. O instalador mostra
   os módulos no resumo e aplica cada um no sistema de destino.
   Ressalva técnica: Nix, Flatpak/Flathub e Mesa via Nix dependem de
   rede (canais, cache binário, builds); com rede na instalação, tudo
   termina ali; sem rede, o instalador deixa a conclusão agendada para
   rodar automaticamente no primeiro boot, sem ação manual do usuário.
5. **Menu de boot** mantém uma opção de resgate/console para
   manutenção. Live gráfico, se um dia voltar, será via squashfs e
   como opção secundária — não é o caminho principal.

## Por que não live squashfs agora

- Resolve a RAM do live, mas não resolve a instalação: continuaríamos
  precisando de um instalador.
- Initramfs próprio = mais superfície para quebrar a cada atualização
  do Alpine/kernel.
- O instalador direto reaproveita o que já funciona: perfil mkimage,
  lista curada e overlay viram a receita do sistema instalado.

## Próximos passos

1. Novo perfil `installer` (mkimg + genapkovl mínimo) reaproveitando a
   lista de pacotes do perfil `kde`.
2. Instalador gráfico baseado no ASAP (telas: boas-vindas/idioma/
   teclado, rede, disco, usuário, resumo com os módulos, progresso,
   conclusão; confirmação explícita antes de apagar o disco). Backend
   ganha operações fixas de particionamento/instalação no destino,
   reaproveitando os executores dos módulos apontados para o root
   instalado (chroot/`--root`).
3. Testar em VM com 2 GB de RAM: boot → instalar → reboot → KDE.
4. Empacotar o ASAP como .apk próprio: ele é o instalador na ISO e
   continua no sistema instalado como verificador/reparador.
5. Build passa a ser feito também na máquina do Wilson (Alpine
   instalado): baixar o fonte (poucos MB), `make iso`, testar local.

## Estado em 22/12/2026 (integração implementada, boot não validado)

Implementado nesta rodada:

- Perfil `installer`: `profiles/mkimg.installer.sh` (herda `kde` →
  `custom`; KDE/módulos na ISO como repositório offline, fora do
  `world` do boot) + `profiles/genapkovl-installer.sh` (world mínimo:
  cage + seatd + Firefox ESR em quiosque + ASAP como root via OpenRC +
  NetworkManager; usuário `installer` sem senha só para a sessão
  gráfica; teclado ABNT2; resgate root sem senha em Ctrl+Alt+F2, sem
  sshd). `packages/installer.txt` espelha world + extras offline.
- Pacote `asap` em `packages-src/asap/APKBUILD` (binário musl +
  `/usr/libexec/asap-helper` + módulos + frontend, a partir de tarball
  local gerado por `make asap-package ASAP_SRC=...`). Compilar o Rust
  dentro do abuild ficou para depois.
- Modo instalador no ASAP (`--installer`/`ASAP_INSTALLER=1`): API fixa
  e validada (status/discos/instalar), telas do protótipo v2 na casca
  real, particionamento GPT (ESP+ext4, `bios_grub` em BIOS), base +
  KDE curado + `asap` via `apk --root /mnt` do repositório local,
  usuário/senha (stdin do `chpasswd`, nunca em log/argv), fstab por
  UUID, GRUB EFI (com caminho removível) ou BIOS, SDDM sem autologin.
- Módulos no destino: rede, áudio, Bluetooth, fontes, KDE/OpenRC e
  energia/swap aplicados direto em `/mnt`; Nix + Home Manager,
  Flatpak/Discover e OpenGL têm dependências instaladas e conclusão
  automática agendada no primeiro boot (serviço `asap-firstboot`,
  log em `/var/log/asap-firstboot.log`, tenta de novo a cada boot até
  concluir) — não foram validados em chroot/boot real.
- RAM: world do instalador ~970 MiB instalados; alvo realista
  **2 GB** (1 GB não fecha com Firefox+Mesa+firmware Wi-Fi).

Validado neste ambiente: `sh -n` nos scripts novos/alterados,
apkovl gerado e listado (world com 51 pacotes, sem
plasma-desktop/sddm/dolphin/kwin; com cage/firefox-esr/asap/seatd/
networkmanager/sfdisk), `cargo test` 90/90, clippy `-D warnings`
limpo, `cargo fmt --check` limpo, `node --check` no frontend e smoke
test do servidor em modo instalador (health/status/discos, pedido
inválido → 400 sem job, fora do modo → 409, porta liberada ao sair).

**Não validado:** geração da ISO instaladora, boot em VM (cage/seatd/
Firefox, ordem de serviços, VT), instalação completa em disco
virtual, assinatura do `.apk` do ASAP com a chave do build e os
módulos Nix/Flatpak/OpenGL no primeiro boot. Próximo passo: Wilson
rodar `make asap-package` + `make installer-iso` no Alpine dele e
testar em VM com 2 GB (disco virtual descartável).

## Estado em 22/12/2026 (compilado e testado em VM neste ambiente)

Wilson pediu para compilar/testar aqui em vez de no Alpine dele. Feito,
com evidências em `hidden_files/vm-installer/` do goal e logs de build
em `hidden_files/build-*.log`:

- ASAP recompilado (musl, 2,6 MB), `cargo test` 90/90, clippy/fmt
  limpos; pacote `asap-0.1.0-r0.apk` gerado e publicado no repo local
  assinado (`repo/x86_64/`). Correções de build: `build-local-repo.sh`
  achata `repo/packages-src/<arch>` para `repo/<arch>` e reassina o
  índice (aceita filtro de pacote e `ABUILD="abuild -F"` no chroot);
  `build-iso.sh` reescreve `repositories`/chaves do `apkroot` em cache
  (senão o repo local ficava fora e o `asap` "não existia");
  `mkimg.custom.sh` remove `network-extras` (conflito `vlan` x
  `ifupdown-ng` do OpenRC atual).
- ISO instaladora gerada: `out/ibex-installer-v3.25-x86_64.iso`
  (~3,0 GB). A ISO testada na instalação completa abaixo tem SHA256
  `a173222844eed104fd60b615920f31a330eff0e0215719ecac1c898f36efc2be`.
- Boot em QEMU (TCG, sem KVM, guest com **2 GB** de RAM, disco qcow2
  esparso de 40 GiB): world do instalador instala na RAM, OpenRC sobe
  NetworkManager/ASAP/seatd e a interface gráfica (cage + Firefox em
  quiosque) abre na tela Boas-vindas. Correções de quiosque:
  `/var/log/installer-kiosk.log` criado com dono `installer`,
  `/home/installer` criado com dono certo e telemetria/sync do Firefox
  desligados via `user.js`.
- Instalação real via API do instalador (9 módulos, usuário de teste,
  `confirm_erase`): particionamento, base+KDE offline, configuração,
  GRUB e os 9 módulos concluíram. Bugs reais encontrados e corrigidos
  no ASAP: (1) `setup-keymap` no chroot rodava `apk add` e caía em
  prompt interativo infinito — substituído por cópia direta do
  `.bmap.gz` (`kbd-bkeymaps` na base e nos apks da ISO, serviço
  `loadkmap` habilitado); (2) verificação final seguia links absolutos
  do destino na raiz do instalador e reprovava SDDM/`asap-firstboot`
  bons — `Target::exists` passou a usar `symlink_metadata`;
  (3) `asap-firstboot` agora espera o DNS (até ~2 min) antes de
  concluir Nix/Flatpak/OpenGL.
- Reboot do disco instalado (sem ISO, 2 GB): GRUB → kernel → OpenRC
  com hostname configurado, NetworkManager, Bluetooth, CUPS, elogind,
  polkit, SDDM e `asap-firstboot` iniciados; login do usuário no
  console e via SDDM funcionou e a sessão **KDE Plasma Wayland**
  subiu (`kwin_wayland`, `plasmashell`, `startplasma-wayland` em
  execução). O greeter/desktop não apareceram no screendump do QEMU
  (scanout virtio-gpu sem virgl); a evidência é por log/processos.
- Primeiro boot: `asap-firstboot` rodou e falhou por DNS transitório
  (rede ainda subindo), registrando nova tentativa no próximo boot —
  comportamento previsto; a espera de DNS acima corrige a causa.
  Nix/Flatpak/OpenGL concluídos de fato ainda não validados (dependem
  de rede externa do guest).

Pendente: rebuild final da ISO com as correções (2) e (3) e repetição
da instalação até o job terminar `succeeded` na verificação; validar a
conclusão Nix/Flatpak/OpenGL no primeiro boot com rede; screenshot do
desktop (limite do screendump/virtio-gpu neste ambiente).

## Rebuild final e reteste completo (22/12/2026, aprovado por Wilson)

- Rebuild da ISO instaladora com as correções da verificação final
  (`symlink_metadata`) e da espera de DNS do `asap-firstboot`:
  `out/ibex-installer-v3.25-x86_64.iso`, 3.151.036.416 bytes,
  SHA256 `eb7ae489054a4e7d8c5702f18fd1418f26a4214d183ac141e420a5a0ac3e23c1`.
  O `.apk` do ASAP dentro da ISO é idêntico ao do repo local
  (SHA256 `6171c9582d92938f6660a614004f95bd40d5f554ed0c288d5a3cfa1e0b4ae88b`).
- Boot em QEMU TCG (sem KVM), guest com **2 GB de RAM**, 2 vCPUs,
  UEFI/OVMF, disco virtio descartável novo de 40 GiB: instalador
  abriu na tela de Boas-vindas (screenshot em
  `hidden_files/vm-installer2/boot7.png` do goal).
- Instalação completa via API do instalador (9 módulos, usuário de
  teste): job terminou **`succeeded`** limpo, incluindo a etapa
  `verify` (kernel/initramfs, grub.cfg, fstab por UUID, usuário,
  SDDM sem autologin, swapfile 12 GiB 0600, firstboot agendado).
  Módulos concluídos na instalação: rede, áudio, Bluetooth, fontes,
  KDE/OpenRC, energia/swap. Agendados: Nix/Home Manager,
  Flatpak/Discover, OpenGL. Evidência em
  `hidden_files/vm-installer2/results/` (`job.json`, `job-log.txt`).
- Reboot sem a ISO: GRUB EFI ("ASAP") → OpenRC (hostname, dbus,
  elogind, NetworkManager com DHCP, Bluetooth, CUPS, avahi, polkit,
  openrc-settingsd) → SDDM. Greeter Breeze fotografado
  (`hidden_files/vm-installer2/sddm2.png`), login do usuário de teste
  abriu a sessão Plasma Wayland (`startplasma-wayland`,
  `kwin_wayland`, `plasmashell` em execução; screenshot do desktop
  preto pelo scanout virtio-gpu sem virgl — prova por processos).
  RAM do guest no desktop: 363 MiB usados de 1.964 MiB.
- Primeiro boot: `asap-firstboot` esperou o DNS por 2 min, tentou
  mesmo assim e falhou no download do instalador do Nix
  (`Could not resolve host: nixos.org`), registrando nova tentativa
  no próximo boot. Causa: o guest QEMU user-net não resolve DNS
  neste ambiente de build (host atrás de proxy); não é defeito
  observado da ISO. **Nix/Flatpak/OpenGL concluídos de verdade
  continuam sem prova** — precisam de rede/DNS funcionais no guest
  ou hardware real.
- Observações do reteste (registradas em `docs/correcoes.md`):
  swapfile existe e foi verificado, mas o `free` mostrou Swap 0 no
  sistema instalado (ativação no boot a conferir); ao trocar para o
  VT2 durante o greeter, o greeter parou e só voltou reiniciando o
  SDDM manualmente.

## Particionamento manual, swap adaptativo e linguagem (22/12/2026)

Pedido de Wilson após instalar com sucesso: opção de a pessoa fazer o
particionamento dela, swap sem requisito alto e interface sem falar em
"módulos" ao usuário. Implementado no ASAP (backend + frontend):

- Tela Disco com modo **Automático** (atual, apaga o disco) ou
  **Manual**: partições reais (tamanho, filesystem, rótulo), uso por
  partição (`/`, `/home`, `/boot/efi`, `swap`, manter), formatar ou
  manter (ex.: `/home` sem formatar), apagar/restaurar, criar partições
  novas no espaço livre, barra de uso e erros de validação em tempo
  real PT/EN. Resumo e confirmação mostram o layout e o destrutivo
  exato (formatar/apagar/manter) antes de instalar.
- Backend valida o layout como função pura e revalida no preflight
  contra dados frescos (disco da mídia nunca é tocado; raiz ext4
  formatada ≥12 GiB; EFI vfat ≥256 MiB em UEFI; `bios_grub` em BIOS;
  alocação first-fit alinhada a 1 MiB). Execução com `sfdisk
  --wipe never` e script GPT explícito preservando partições mantidas
  (início/tamanho/tipo/UUID), formatando só o marcado, montando
  raiz/home/EFI e gerando fstab por UUID.
- **Swap opcional e adaptativo**: sem swap, swap pequeno (2 GiB) ou
  swap para hibernação (dimensionado pela RAM), com padrão conforme
  tamanho do disco/raiz; partição swap manual dispensa o swapfile.
  O swapfile fixo de 12 GiB e a exigência de disco ≥32 GiB deixaram
  de ser requisito para instalar — disco pequeno instala sem swap.
  Hibernação só quando o swap comporta a RAM.
- Interface em linguagem de usuário: o Resumo virou "O que já vem
  pronto neste sistema" (KDE, áudio, Bluetooth, rede, energia,
  fontes, Nix + Home Manager, Flatpak, OpenGL), sem apresentar
  "módulos"; ids internos inalterados.
- Correção junto: botão de reiniciar na tela Pronto não pede mais
  pkexec/Polkit no quiosque (instalador root reinicia direto).

Validação desta rodada: `cargo test` 108/108 (host e chroot
Alpine/musl), clippy/fmt limpos, `node --check` e harness de frontend
51/51, smoke do servidor em modo instalador (status/disks/POST
inválido 400). **Sem prova ainda**: instalação manual real em VM
(dual-boot mantendo home/EFI, BIOS, swap em partição, disco pequeno
sem swap) e leitura de fs/tipo com devfs real — precisa de rebuild
da ISO e teste em VM/hardware.

## Rodada de refinamento do instalador (22/12/2026)

Implementado no ASAP (backend + frontend), ainda **sem prova em VM ou
hardware** nesta rodada — validação foi `cargo test` no chroot Alpine
(127/127), `node --check`, paridade i18n PT/EN das strings
`installer.*` (259/259, sem "módulo/module" nos textos) e navegação do
preview regenerado (`docs/instalador-preview-atual.html`, dados
fictícios) em jsdom (boas-vindas → rede → disco → alongside → manual
pendente/aplicar):

1. Acessibilidade virou botão só ícone (texto grande), com
   `aria-label`/tooltip.
2. **66 idiomas** do sistema instalado (locale do destino); a interface
   do instalador continua PT/EN. Lista idêntica no frontend e na
   allowlist do backend.
3. **113 teclados** xkb (allowlist idêntica nos dois lados) + campo de
   teste de teclado na tela de boas-vindas.
4. Boas-vindas: "Ibex Linux — aqui simplificamos as coisas".
5. Rede compacta: WLAN (Wi-Fi) / eth0 (cabo) / offline.
6. Recarregar discos virou botão só ícone.
7. **Instalar ao lado** (`alongside`): usa o espaço livre ou reduz uma
   partição ext4, preserva as demais partições e a ESP, e exige
   confirmação própria (`confirm_alongside`, sem `confirm_erase`).
8. Manual com **alterações pendentes**: nada vale até "Aplicar
   alterações"; há Desfazer e Reverter tudo.
9. No manual não há orientação/cartões de swap — swap é só a partição,
   se a pessoa criar uma.
10. Senha fraca/curta só com a caixinha explícita (`weak_password`);
    sem ela, mínimo de 8 caracteres também no backend.
11. Hibernação no GRUB fica desabilitada/desmarcada quando o swap não
    comporta a RAM (arquivo dimensionado pela RAM ou partição swap
    ≥ RAM).

Aplicativos padrão da mesma rodada (detalhe em
`docs/limpeza-de-apps.md` e `docs/correcoes.md`): Spectacle →
Flameshot com PrintScreen = `flameshot gui`; Ark e Dolphin por padrão;
Discover só Flatpak via Nix/Home Manager; OBS Studio via Nix já
declarado (baixa no primeiro boot); `kbuildsycoca6` ao concluir o lote
do primeiro boot para os apps Nix aparecerem no menu.

**Sem prova ainda**: instalar ao lado de verdade (espaço livre e
redução de ext4 com sistema vizinho bootando depois), manual
pendente/aplicar numa instalação real, os 66 locales/113 teclados no
sistema instalado, hibernação com swap insuficiente em hardware, e
Flameshot/PrintScreen + OBS no desktop instalado. Tudo isso precisa de
rebuild da ISO e teste em VM/hardware — esta rodada não gerou ISO.


## Filesystem da raiz/home/dados: ext4, XFS, Btrfs e F2FS (23/12/2026)

Pedido do Wilson ("XFS e o máximo de FS possíveis"). O instalador
aceita `ext4` (padrão), `xfs`, `btrfs` e `f2fs` para a raiz
(automático/alongside via `root_fs`; manual pelo `fs` de cada partição
`/` e `/home`, inclusive `/home` existente mantida nesses FS), para
discos adicionais `data`/`home` (`extra_disks[].fs`) e dentro do LUKS
da raiz (qualquer FS no mapper). Pacotes: `xfsprogs`, `btrfs-progs` e
`f2fs-tools` entraram no world do instalador (formatar) e nos `apks`
da ISO (repo offline), espelhados em `packages/installer.txt`,
`profiles/genapkovl-installer.sh` e `profiles/mkimg.installer.sh` —
mesmo caminho do `cryptsetup`. Não entraram em `packages/base.txt`:
o destino só recebe as ferramentas do FS efetivamente usado
(instaladas pelo ASAP do repo local, com erro claro se faltarem).
O initramfs do destino ganha a feature mkinitfs do FS da raiz (e do
`/home`, se diferente); o fstab grava o FS real com
`defaults,noatime` e passno 0 fora do ext4.

Limitações desta rodada (validação/proposta/UI avisam, nada é
silencioso):

- **Swapfile só em ext4 e xfs** (xfs escrevendo zeros, sem extents não
  escritos). Em btrfs/f2fs o padrão adaptativo vira sem swapfile e
  pedido explícito de swapfile é erro orientando partição swap.
- **Hibernação por swapfile (`resume_offset`) só em ext4.** Com raiz
  xfs/btrfs/f2fs, hibernação exige partição swap (`resume=UUID=`),
  que continua permitida em qualquer FS. LUKS + hibernação continua
  recusado.
- **Btrfs em layout plano**, sem subvolumes (o GRUB lê `/boot` direto
  na raiz); snapshots/subvolumes ficam para rodada futura.
- Redução no alongside continua só de partição ext4 existente (a nova
  raiz pode ser qualquer FS suportado).

**Sem prova ainda**: boot/instalação reais em cada FS (UEFI e BIOS),
LUKS sobre xfs/btrfs/f2fs com o GRUB desbloqueando, swapfile xfs
ativando no boot, `/home`/dados em FS diferente da raiz e a matriz de
combinações em QEMU — esta rodada entregou código + testes unitários,
sem ISO nova.
