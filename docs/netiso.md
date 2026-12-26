# Netiso — instalador que baixa o sistema

Segundo artefato ao lado da ISO offline (`installer`): uma ISO
mínima que boota só o instalador (cage + Firefox + ASAP +
NetworkManager) e **baixa o sistema durante a instalação**, com
escolha de ambiente no instalador: **KDE Plasma** (padrão) ou
**GNOME**. (O Cinnamon foi abandonado em 24/12/2026: fora do
repositório estável do Alpine, só edge/testing, e login em loop no
notebook real não resolvido nem com `dbus-x11`.) Contexto e
números da decisão:
`docs/estudo-formato-iso-ambientes.md` (opção c).

## O que a ISO embute × o que baixa

Embute (perfil `netiso`, `profiles/mkimg.netiso.sh` +
`profiles/genapkovl-netiso.sh`, lista em `packages/netiso.txt`):

- ambiente de boot do instalador: kernel `linux-lts`, cage,
  Firefox ESR, ASAP, NetworkManager + wpa_supplicant, firmwares de
  Wi-Fi essenciais (intel/brcm/ath10k/11k/12k/rtw88/rtw89/mediatek/
  qca/rtlwifi/realtek), Mesa, ferramentas de disco/boot
  (parted/sgdisk/cryptsetup/fsprogs/grub/efibootmgr) e
  `alpine-keys`/`ca-certificates` para verificar o download;
- repositório local pequeno no apkovl
  (`/usr/share/ibex/netiso-repo`, ~11 MiB): pacotes próprios
  `asap`, `ibex-wallpapers` e o meta
  `ibex-desktop`;
- chaves públicas em `/etc/apk/keys` (builder) e o marcador `/etc/ibex-netiso`
  (`netiso=1`, `local_repo=...`); o serviço do ASAP sobe com
  `ASAP_NETISO=1`.

Baixa na instalação, dos repositórios oficiais da **série estável atual
main+community**: todo o sistema de destino do ambiente escolhido
(base + KDE/GNOME + módulos do ASAP). Estimativas do estudo:
KDE ~1,83 GiB, GNOME ~1,54 GiB de download de pacotes apk. Desde
24/12/2026 (decisão do Wilson após o OBS faltar na grade do
primeiro login no notebook real), Nix + Home Manager, Flatpak e
OpenGL também baixam e concluem **durante a instalação** — a
netiso já exige rede antes de apagar o disco — para o sistema
nascer completo no primeiro login; o `asap-firstboot` ficou só
como fallback se um módulo falhar no meio. A instalação demora
mais (o download que era escondido no primeiro boot passa para a
tela de instalação, com progresso no log). O sistema instalado
aponta só para os repositórios estáveis da série atual.

## Rede é obrigatória

Sem rede a netiso não instala nada — é a troca dela pela ISO
offline. O instalador deixa isso claro antes de qualquer
apagamento: aviso nas Boas-vindas e na seção Ambiente, pendência
bloqueante no Resumo sem conexão (o botão de instalar não libera),
orientação para conectar na seção Rede e tentar de novo sem
perder a configuração, e o aviso de novo na confirmação final.

## Tamanho estimado

Medido sobre os índices oficiais da série usada na medição (24/12/2026): o fechamento
dos `apks` do perfil soma **~649 MiB de `.apk`** (274 pacotes, já
com kernel e firmwares); o apkovl com o repo embutido mediu
**12 MB** gerado de verdade. Com boot/EFI/modloop, a ISO deve
ficar em **~1,0–1,15 GiB** — cabe num arquivo só do GitHub
Releases (<2 GiB), ao contrário da offline (~2,8 GB). Maior item
individual: `linux-firmware-intel` (132 MiB); enxugar firmwares é
otimização futura possível, mantida a paridade com o instalador
offline por ora.

## Como buildar

Pré-requisitos: os mesmos da ISO offline (ambiente Alpine com
`abuild` configurado, ASAP compilado ao lado).

```sh
make -C ../ibex-installer build
make asap-package          # asap no repo local
make wallpapers-package    # wallpapers no repo local
make desktop-package       # meta desktop no repo local
make netiso-iso            # PROFILE=netiso sh scripts/build-iso.sh
```

O `scripts/build-iso.sh` confere os três pacotes próprios antes
de começar, monta o repo embutido em
`aports/scripts/netiso-repo/` (índice assinado com a chave do
builder) e o `genapkovl-netiso.sh` o copia para o overlay —
falhando alto se ele não existir. O perfil `installer` offline
não muda em nada.

## Como testar

1. `make test` (QEMU) ou boote a ISO num disco descartável
   (≥25 GB, 2 GB+ de RAM) **com rede** (virtio-net/user no QEMU).
2. Nas Boas-vindas/Ambiente deve aparecer o aviso de download;
   escolha cada ambiente (KDE/GNOME) numa instalação e
   confira o Resumo e a confirmação.
3. Sem rede (desligue a rede da VM): o Resumo deve mostrar a
   pendência bloqueante, o botão de instalar não libera, e
   conectar na seção Rede + tentar de novo libera sem perder o
   resto da configuração.
4. Ao fim: login no ambiente escolhido (SDDM/GDM), rede,
   som e os módulos do ASAP como na ISO offline.
