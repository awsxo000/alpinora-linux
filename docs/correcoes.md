# Registro de correções em pacotes

Toda correção nossa sobre um pacote do Alpine entra aqui: pacote, problema,
o que mudamos e quando podemos remover (quando o upstream corrigir).

| Pacote | Problema | Correção | Status |
|---|---|---|---|
| (perfil KDE) | Live quebrava com "No space left on device" ao instalar os pacotes na RAM: a tmpfs do sistema live usa só 50% da RAM por padrão e o KDE instalado passa de 3,6 GiB | `kernel_cmdline="rootflags=size=90%"` no `mkimg.kde.sh` | Corrigido na v0.1 |
| sddm | SDDM falhava ao iniciar: sem `sddm-weston` (greeter Wayland) nem servidor X, o greeter não tinha onde desenhar | Adicionado `sddm-weston` à lista curada | Corrigido na v0.1 |
| sddm-weston / weston | Greeter morria com exit 127: o comando padrão do SDDM é `weston --shell=kiosk`, mas o `sddm-weston` do Alpine não depende de `weston-shell-kiosk` nem de `weston-backend-drm` (falha de empacotamento upstream) | Adicionados `weston-shell-kiosk` e `weston-backend-drm` à lista curada. Candidato a patch no nosso repositório: corrigir o `depends` do `sddm-weston` | Corrigido na v0.1, validar no QEMU |
| (perfil KDE) | Autologin falhava ("user not known"): o usuário `live` era criado pelo serviço `local`, que roda depois do SDDM | Serviço próprio `usuario-live` com `before sddm` no overlay | Corrigido na v0.1 |
| (overlay/apkovl) | Sessão do usuário morria com exit 127 ("Error loading shared library ... Permission denied" em qualquer binário dinâmico de usuário comum): os diretórios do overlay saíam 0750 (umask restritivo do ambiente de build), deixando `/etc` sem travessia para usuários comuns; o ld-musl recebia EACCES ao abrir `/etc/ld-musl-x86_64.path` e abortava o carregamento de bibliotecas | `umask 022` + `chmod 755` em todos os diretórios do overlay nos três genapkovl | Corrigido na v0.1, validar no QEMU |
| openrc-settingsd | Aviso no boot pedindo o serviço: sem ele, hostname/data/hora nas Configurações do Plasma não funcionam | Pacote explícito na lista + `rc_add openrc-settingsd default` | Corrigido na v0.1 |
| mesa / virtio-gpu | No QEMU com virtio-gpu sem virgl (teste headless), o driver `virtio_gpu` da Mesa não cria a tela dri2 (`MESA-EGL: failed to create dri2 screen`) e o KWin fica sem compositing: tela preta com cursor, sessão sobe mas nada desenha. Diagnosticado via console serial em 21/12/2026: com `MESA_LOADER_DRIVER_OVERRIDE=kms_swrast` o KWin inicializa OpenGL (llvmpipe) normalmente | `/etc/profile.d/virtio-gpu-swrast.sh` no overlay: detecta GPU virtio (PCI 1af4:1050) e força `kms_swrast` só nesse hardware; GPUs reais não são afetadas | Corrigido na v0.1, validar no QEMU |
| pipewire | Plasma subia sem servidor de áudio (`kpipewire: Falha ao conectar ao PipeWire` repetido): os pacotes estavam instalados, mas nada iniciava o PipeWire/WirePlumber na sessão (o Alpine traz serviços OpenRC de usuário em `/etc/user/init.d`, que o live não ativa) | Autostart XDG no overlay (`/etc/xdg/autostart/pipewire.desktop`, `pipewire-pulse.desktop`, `wireplumber.desktop`) + `pipewire-pulse` na lista curada | Corrigido na v0.1, validar no QEMU |
| sddm (openrc) | Boot mostrava `ERROR: sddm failed to start` mesmo com o daemon rodando e o autologin funcionando: o `start_post` do serviço espera `/run/user/<uid do sddm>` por só 2s (`ewaitfile`) e marca falha antes de o elogind criar o diretório | Serviço `usuario-live` (roda `before sddm`) cria `/run/user/<uid do sddm>` com dono/permissões corretos | Corrigido na v0.1, validar no QEMU |
| (instalação) | `setup-disk -m sys` falhava com `syslinux (no such package)`: o pacote do bootloader não estava nos apks da ISO, então instalar no disco sem rede era impossível | `syslinux`, `grub-efi` e `efibootmgr` adicionados aos apks do perfil (ficam na ISO para o instalador; não entram no world do live) | Corrigido na v0.1, validar instalação no QEMU |
| (remaster lite) | Na primeira candidata v0.2 lite, a sessão Plasma morria na hora e nem o greeter subia: o apkovl reempacotado com `tar -C apkovl .` incluía a entrada `./` com modo 2770 do diretório de trabalho, aplicada à raiz `/` do live na extração — usuários comuns sem travessia em `/` (`chdir(/home/live) failed` no sddm.log, `su live` com "Permission denied") | Reempacotar o apkovl só com entradas `etc/...` (diretórios 755, arquivos 644, dono root) e regenerar a ISO | Corrigido na candidata lite, validado no QEMU em 21/12/2026 |

## Candidatos a investigar na v0.1

- Traduções pt_BR do Plasma: confirmar se o pacote `lang` traz os
  `-lang` de todos os componentes KDE no live; se faltar algum, adicionar
  explicitamente à lista curada.
- Sessão Wayland do Plasma em máquinas virtuais (virtio-gpu/QXL): validar
  no QEMU; se houver problema, avaliar sessão X11 ou ajuste no KWin.
- Teclado ABNT2 no SDDM (tela de login): confirmar layout antes do login.

## Observações do reteste final do instalador (22/12/2026)

- Job de instalação terminou `succeeded` com `verify` aprovado na
  ISO rebuildada (SHA256
  `eb7ae489054a4e7d8c5702f18fd1418f26a4214d183ac141e420a5a0ac3e23c1`):
  o falso negativo da verificação final não se repetiu.
- `asap-firstboot` esperou o DNS (2 min), tentou e falhou por DNS do
  guest QEMU neste ambiente (`Could not resolve host: nixos.org`),
  reagendando para o próximo boot. Conclusão Nix/Flatpak/OpenGL
  segue sem prova até haver rede/DNS funcionais no guest.
- Swap: swapfile de 12 GiB criado/verificado, mas `free` no sistema
  instalado mostrou Swap 0 — conferir ativação no boot (serviço
  `swap` do OpenRC / entrada no fstab do destino).
- SDDM: trocar para o VT2 com o greeter aberto encerrou o greeter
  (`Greeter stopped`) sem ele voltar sozinho; reiniciar o serviço
  manualmente restaurou a tela de login. Investigar se é
  comportamento do SDDM/elogind ou da sessão do greeter.

## Particionamento manual e swap (22/12/2026)

- Botão "Reiniciar" da tela Pronto falhava no quiosque pedindo
  pkexec/Polkit (visto por Wilson na instalação real): em modo
  instalador rodando como root, o backend agora executa
  `/sbin/reboot` direto; fora do instalador, comportamento mantido.
- Swapfile fixo de 12 GiB + exigência de disco ≥32 GiB impediam
  instalar em pouco armazenamento (apontado por Wilson): swap virou
  escolha opcional/adaptativa (sem swap / pequeno / hibernação por
  RAM / partição manual), sem requisito alto para instalar. A regra
  dos 14 GiB livres generalizou para swap + 2 GiB de folga.

## Usuário, permissões e aplicativos (22/12/2026)

- Caixinha na tela Usuário do instalador: **acesso root sem senha**
  (desmarcada por padrão). Padrão continua usuário comum no grupo
  wheel, administração via doas/Polkit pedindo a senha dele e root
  travado. Marcada, o `/etc/doas.conf` do destino ganha
  `permit nopass <usuário>` (root pleno sem senha, escolha explícita).
- Revisão de permissões do usuário desktop: faltavam os grupos
  **cdrom** (mídia óptica) e **render** (nó de renderização da GPU) —
  adicionados aos existentes wheel/audio/video/input/lp/plugdev/netdev.
- Home criada 755 pelo adduser do BusyBox: instalador agora força
  **750** (privada) na home do usuário criado.
- Polkit sem regra própria pedia a senha do root (travado) para ações
  administrativas no KDE: instalador grava
  `/etc/polkit-1/rules.d/49-alpinora-admin.rules` com o grupo wheel
  como autoridade administrativa (senha do próprio usuário).
- Conferidos e mantidos: doas.conf 0400, root travado (`passwd -l`),
  senha via stdin do chpasswd (nunca argv/log), serviços base
  habilitados (dbus/elogind/polkit/sddm) e lpadmin via módulo KDE.
- Aplicativos (decisão de Wilson): sai plasma-systemmonitor, entra
  btop; terminais Konsole + Kitty. A remoção pós-instalação do
  plasma-systemmonitor que já existia no backend virou redundante
  (ele nem é mais instalado) e foi mantida como rede de segurança.

## Aplicativos padrão e menu Nix (22/12/2026)

- Spectacle → Flameshot em todas as listas consistentes (curada,
  mkimg.kde, world do genapkovl-kde, meta-pacote r1, destino no
  `plan.rs` + `flameshot-lang`); PrintScreen = `flameshot gui` via
  `kglobalshortcutsrc` no skel do live e pelo módulo KDE do ASAP no
  sistema instalado (seção do Spectacle removida dos atalhos).
  Detalhe em `docs/limpeza-de-apps.md`.
- Discover do Alpine fora das listas: não instala mais no destino
  para ser removido depois; a loja é o Discover via Nix/Home
  Manager (backends Flatpak/KNewStuff/fwupd, sem backend de pacotes
  do sistema). A remoção segura do módulo KDE permanece para Alpine
  limpo. Simulação apk da lista KDE completa (Alpine 3.25) resolve
  sem puxar `spectacle` nem `discover` de volta.
- OBS Studio via Nix (`pkgs.obs-studio`) declarado no fragmento do
  Home Manager junto do Discover, com migração do fragmento antigo;
  baixa no primeiro boot.
- Menu do KDE sem os apps Nix após o primeiro boot: o índice era
  anterior à conclusão dos módulos. O helper agora reconstrói o
  índice como o usuário ao fim do lote (o lote do `asap-firstboot`),
  com XDG_DATA_DIRS explícito do perfil Nix/Flatpak, best-effort e
  logado; o módulo Flatpak + Discover também exporta o
  XDG_DATA_DIRS antes do seu `kbuildsycoca6`.

## Refinamento do instalador (22/12/2026, sem prova em VM/hardware)

- Acessibilidade e recarregar discos só ícone; boas-vindas "Alpinora —
  aqui simplificamos as coisas"; rede compacta WLAN/eth0/offline.
- 66 idiomas do sistema instalado (interface PT/EN) e 113 teclados xkb
  com campo de teste; allowlists idênticas no frontend e no backend.
- Novo modo **instalar ao lado**: espaço livre ou redução de ext4, ESP
  e demais partições preservadas, confirmação própria
  (`confirm_alongside`).
- Manual com alterações pendentes/aplicar/desfazer/reverter; sem
  orientação de swap no manual.
- Senha fraca só com caixinha explícita (`weak_password`); hibernação
  no GRUB desabilitada sem swap que comporte a RAM.
- Validação: `cargo test` 127/127 no chroot Alpine, `node --check`,
  paridade i18n `installer.*` 259/259 PT/EN e preview regenerado
  navegado em jsdom. Instalação real (alongside/manual/locales/
  teclados/hibernação) segue sem prova até rebuild da ISO + VM/hardware.

## Teste do Wilson na VM dele (22/12/2026 à noite) e correções

Wilson compilou a ISO instaladora com os fontes pós-wallpapers
(2,6 GB) e instalou em VM (GNOME Boxes/KVM). Três problemas nas
fotos dele, diagnosticados e corrigidos aqui:

- **Pacote noarch no repositório local**: `minha-distro-wallpapers`
  é `noarch`, ficava no índice de `repo/x86_64/` mas o apk procurava
  o arquivo em `repo/noarch/` ("No such file or directory" só nesse
  pacote; o `asap` x86_64 baixava normal). Ele destravou copiando à
  mão; a causa foi corrigida em `scripts/build-local-repo.sh`, que
  agora copia todo pacote noarch para `repo/noarch/` ao publicar.
- **Tema do SDDM não carregava + login em loop**: o tarball de
  wallpapers foi gerado num workspace com diretórios `2770` e
  arquivos `660`, e o `package()` copiava com `cp -a` sem normalizar.
  O apk aplicou esses modos no destino: `/usr/share/sddm/themes/breeze`
  virou `drwxrws--- root:root`, o usuário `sddm` não atravessa e o
  greeter caiu no tema de reserva ("Main.qml: No such file or
  directory"); wallpapers, tema global Alpinora e
  `/etc/xdg/kdeglobals` ficaram igualmente ilegíveis para o usuário
  desktop, e a sessão Plasma voltava ao login. Reproduzido aqui
  instalando `sddm-breeze` + wallpapers num root limpo no chroot
  Alpine. Correção: tarball regerado com modos 755/644 e o
  `package()` do APKBUILD normaliza diretórios/arquivos
  (pkgrel 1). O instalador ASAP ganhou verificação obrigatória de
  legibilidade do tema e da identidade na etapa `verify`.
- **avahi-daemon failed to start**: usuário/grupo de sistema vêm do
  `.pre-install` do pacote, que silencia erros e sai com sucesso —
  se a criação falhar no destino, o daemon nasce sem usuário. O
  módulo KDE do instalador agora garante usuário/grupo `avahi`
  (uid/gid 86) de forma idempotente e ordena o serviço depois do
  NetworkManager via `rc_after` em `/etc/conf.d/avahi-daemon`.
  Causa exata na VM dele não provada (sem log do guest); a correção
  elimina as duas formas conhecidas de falhar nesse desenho.
- Avisos de clock skew no boot: relógio da VM, sem causa nossa
  identificada; só registrado.

## 23/12/2026 — Discover/barra/menu, Flatpak e boot limpo

Diagnóstico e correção no ASAP (ver CHANGELOG dele): ambiente Nix semeado no sistema antes do primeiro login, placeholder do Discover, pin one-time na barra, hostname estático padrão, ESP passno 0, hwclock explícito + systohc na instalação. Clock skew residual = RTC da VM em hora local (configurar RTC em UTC na VM). Aguardando rebuild da ISO e prova na VM do Wilson.

## 23/12/2026 — Sessão Weston no SDDM e greeter em inglês

Foto do Wilson: seletor do login com "Plasma (Wayland)" e "Weston",
greeter em inglês. Causa: o Weston é o compositor do greeter Wayland
do SDDM (`sddm-weston` + `weston-shell-kiosk`, necessários) e o pacote
`weston` instala `/usr/share/wayland-sessions/weston.desktop`, que o
SDDM oferecia como sessão. Correção sem remover o Weston: SDDM lê
sessões de `/usr/share/alpinora/{wayland-,x}sessions` (só o link
`plasma.desktop`; xsessions vazio esconde Xorg futuro) — gravado pelo
instalador, pelo meta-pacote `minha-distro-desktop` pkgrel 3 (chega
via `apk upgrade`) e pelo perfil live. Idioma: o serviço OpenRC do
SDDM não lê `/etc/locale.conf`; instalador grava `/etc/conf.d/sddm`
com `LANG`/`LANGUAGE` do idioma instalado + `plasma-localerc` do
usuário `sddm`. Verify do instalador confere sessões e idioma.
Aguardando prova na VM com ISO nova.

## 24/12/2026 — Apps Nix no primeiro login: módulos de rede na instalação

No notebook real (GNOME pela netiso), o `asap-firstboot` concluiu
(Nix/Flatpak/Mesa, OBS+btop no perfil), mas a sessão aberta antes da
conclusão não mostrava o OBS na grade/busca; após relogin apareceu.
Causa temporal: a sessão nasce antes de os apps existirem e a grade
não percebe a chegada. Wilson aprovou a correção definitiva mesmo
alongando a instalação: na netiso, Nix + Home Manager, Flatpak e
OpenGL concluem durante a instalação (lote do helper no chroot do
destino, progresso no log, `max-jobs = 1` pelo orçamento de RAM),
sistema completo já no primeiro login; `asap-firstboot` só como
fallback de falha no meio (preparado antes de cada tentativa,
marcadores encolhem a lista, sem pendências o serviço nasce
desligado). Env semeado/placeholders/refresh seguem como rede de
segurança. Mesma rodada: logout ausente no menu do GNOME
(usuário/sessão únicos) corrigido com `always-show-log-out=true` no
dconf de sistema; `rc-status --crashed` com `asap-firstboot` após
sucesso corrigido com `zap` no ramo de sucesso. Detalhes e
validação no CHANGELOG do ASAP. Sem ISO nova nesta rodada
(acumulando); prova em VM/hardware na próxima ISO.

## Nix opt-in desligado por padrão (24/12/2026)

Decisão do Wilson: Nix desligado por padrão na Alpinora, ativação
explícita no instalador ou depois (boas-vindas/ASAP). Implementado
nos fontes do ASAP (`docs/NIX-OPT-IN.md` lá): cartão "Ativar o Nix"
desligado, Resumo/estimativa refletindo a escolha, gate no backend;
sem ativação, Flatpak nativo + Flathub, GNOME Software/btop/Mesa
nativos, Discover (KDE) e OBS ausentes sem placeholder; com
ativação, fluxo atual durante a instalação. Propostas aguardando o
sim do Wilson: Discover nativo do Alpine no KDE sem Nix e OBS
nativo/Flatpak sem Nix. Sem ISO nova; prova nos dois caminhos na
próxima ISO.

- Correção de rumo (24/12/2026): lojas sempre nativas — Discover
  do Alpine somente com o backend Flatpak no KDE, GNOME Software
  no GNOME — e ativar o Nix não traz pacotes de aplicativo (sem
  OBS/Discover via Home Manager; `home.packages` vazio). Detalhe
  no ASAP, `docs/NIX-OPT-IN.md`.

## Rodada de melhorias verificadas (fases 1–5) + integração (25/12/2026)

- Teclado de console de verdade nos três perfis gráficos:
  `kbd-bkeymaps` espelhado em world (`genapkovl-*`), `apks`
  (`mkimg.*`) e listas `packages/*.txt` (installer, netiso e KDE);
  `genapkovl-kde.sh` corrigido de `keymap="/etc/keymap/..."` (variável
  minúscula e caminho que ninguém cria) para
  `KEYMAP="/usr/share/bkeymaps/br/br-abnt2.bmap.gz"`, mesmo padrão
  installer/netiso. A troca de teclado na interface aplica na sessão
  e no console na hora (backend do ASAP).
- Microcode no sistema instalado: `intel-ucode` entrou na base
  x86_64 do instalador (e nos `apks` do perfil installer offline);
  o AMD já vinha do `linux-firmware`. O GRUB carrega os dois via
  `GRUB_EARLY_INITRD_LINUX_STOCK` — detalhe e prova pendente em
  `docs/secure-boot-e-microcode.md`.
- Energia real (`/sys/class/power_supply`) alimenta o aviso de
  bateria; job de instalação interrompido por reinício do backend
  volta como `interrupted` com checkpoint/log, sem retomada
  automática. Secure Boot segue sem assinatura (desativar no
  firmware) e o repositório APK próprio segue plano sem URL —
  `docs/secure-boot-e-microcode.md` e `docs/repositorio-apk.md`.
- Sem ISO nova nesta rodada; prova em VM/hardware na próxima
  (teclado do instalador, bateria, `dmesg | grep microcode`).
