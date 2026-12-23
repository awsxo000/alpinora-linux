# Relatório — Instalador Alpinora v7 (23/12/2026)

Rodada autônoma autorizada por Wilson (aprovou o protótipo v7 e foi dormir):
integração frontend×backend, build da ISO, teste em QEMU, correção de erros
encontrados, entrega no Google Drive em partes + fontes.

## ISO entregue

- **Nome:** `alpinora-installer-v7-20261223-x86_64.iso`
- **Tamanho/SHA256:** ver seção Entrega (atualizado ao fim da rodada).
- Base Alpine 3.25.1, perfil `installer` (sem live KDE; boota no ASAP
  instalador em cage+Firefox, KDE instalado direto no disco a partir do
  repositório offline da ISO). ASAP `0.1.0-r3`, wallpapers `0.2.0-r3`.

## Implementado (v7, por seção)

- **Boas-vindas:** carrossel de tecnologias, botão de idioma do instalador
  (PT/EN/ES; o idioma escolhido é o do sistema), sem edições por enquanto.
- **Resumo:** cards editáveis como hub (lógica Agama, visual próprio),
  selos só com ícone (check/atenção/X), pendências da proposta do backend
  mescladas às validações locais, botão final nomeando o risco de perda
  de dados quando a proposta indica `data_loss`.
- **Sistema:** hostname transitório (dinâmico via DHCP, sem gravar fixo) ou
  estático; NTP padrão ou personalizado (servidores gravados no chrony do
  destino; módulo KDE preserva o chronyd nesse caso).
- **Idioma e região:** listas reais do backend (`GET
  /api/installer/localization`): idiomas, teclados xkb com variantes e
  fusos do zoneinfo, com busca; idioma do sistema independente do
  instalador; pacotes `-lang` do repositório local/online ou agendados
  para o primeiro boot.
- **Rede:** NetworkManager real via nmcli (`GET/POST
  /api/installer/network*`): conexões, Wi-Fi, conectar com senha (só em
  keyfile 0600, nunca em argv/log), adicionar conexão; conexões copiadas
  ao destino.
- **Armazenamento:** apagar/ao lado/manual, **adicionar mais dispositivos**
  (data=`/dados`, home=`/home`, swap, none — formatando o disco inteiro,
  fstab por UUID), boot automático/disco distinto/não configurar,
  criptografia LUKS2 real na raiz (senha via stdin, PBKDF2 p/ GRUB,
  feature `cryptsetup` do mkinitfs, crypttab), Energia e Swap opcional
  (`energy_swap`, padrão ligado; desligado = sem swapfile/hibernação),
  pré-visualização de ações/layout final da proposta.
- **Autenticação:** usuário administrador (senha com força/olho/senha
  fraca consciente), chaves SSH do administrador (`authorized_keys`
  gravado como ele), root desativado (padrão)/senha/chave SSH; sshd só
  quando há acesso configurado.
- **Proposta:** `POST /api/installer/proposal` com config parcial **sem
  senhas** (só flags `*_set`): ações, layout final, espaço, `data_loss`,
  resumos por seção e issues com severidade (error/warning/info).
- Módulos do ASAP por padrão aplicados durante a instalação; Nix/Flatpak/
  OpenGL concluem no primeiro boot se faltar rede (já provado na VM do
  Wilson em 22/12/2026).

## Integração e correções desta rodada

1. **Disco adicional `swap`** existia no frontend mas não no backend:
   implementado de verdade (validação, proposta, GPT tipo swap, `mkswap`,
   fstab por UUID) + teste unitário.
2. **Issues `info`** da proposta (hostname transitório, energia desligada,
   rede desconhecida, LUKS ativo) viravam "atenção" na interface: agora
   neutras, sem botão Resolver e sem afetar os selos.
3. **`cryptsetup` e `networkmanager-cli` (nmcli) ausentes** do ambiente do
   instalador/repositório offline: LUKS e a tela de Rede falhariam na ISO.
   Adicionados ao `apks` do perfil, ao world do boot e a
   `packages/installer.txt` (chrony e xkeyboard-config já estavam).
4. **Disco adicional pequeno recusado:** o piso de 16 GiB do disco de
   sistema era aplicado também a discos adicionais/boot (extra de 8 GiB
   recusado em VM). Novo `extra_eligible` na API (piso de 1 GiB, demais
   travas iguais), usado na validação, no preflight e no frontend.
5. **Conflito `wallpapers/Next`:** o `breeze-wallpapers` (install_if do
   breeze no KDE 6.8, dono de `Next/` como diretório) conflita com o link
   `Next -> AlpinoraPicoAurora` do pacote de wallpapers; o apk abortava a
   instalação inteira em VM. Correção: `minha-distro-wallpapers` 0.2.0-r3
   com `provides="breeze-wallpapers"` (provado em chroot: apk rc=0, link
   intacto, pacote do KDE não puxado, −39 MiB).

## Validação estática

- `cargo test` 151/151, `cargo clippy --all-targets` e `cargo fmt --check`
  limpos; `node --check` no frontend; paridade i18n `installer.*`
  424/424/424 (PT/EN/ES; chaves do modo assistente em ES seguem com
  fallback, fora do instalador).
- Smoke do binário release musl: status, localization (314 idiomas/591
  teclados/484 fusos no ambiente de build), network sem NM
  (`available:false`), proposal com pendências.
- ISO conferida por dentro (xorriso): world com
  cryptsetup/networkmanager-cli/xkeyboard-config/chrony/asap e
  `/apks` com asap r3 + cryptsetup.

## Teste em QEMU (TCG, sem KVM, 2 GB, UEFI, discos descartáveis)

Detalhes e evidências ao fim da rodada (boot, API, instalação principal,
reboot SDDM, instalação LUKS + boot com senha).

## Não provado / limitações

- Wi-Fi, som, Bluetooth e teclado ABNT2 em hardware real (notebook).
- Navegação completa da interface com mouse/teclado reais (teste foi por
  API + screenshots; lógica coberta por jsdom com mock na frente frontend).
- Primeiro boot Nix/Flatpak/OpenGL nesta ISO (provado na anterior, na VM
  do Wilson; rede do QEMU aqui é NAT e o DNS do guest já falhou antes).

## Entrega

- Google Drive, pasta **Alpinora instalador v7 2026-12-23**: 7 partes de
  450 MiB (última menor) + `juntar-iso-v7.sh`/`.bat` + `SHA256SUMS-partes.txt`.
  MD5 de cada parte conferido contra o Drive.
- Fontes: `alpine-distro-fonte.tar.gz` e `asap-instalador-fonte.tar.gz`
  (hashes ao fim da rodada).

## Checklist para testar (Wilson)

1. Baixar as 7 partes + `juntar-iso-v7.sh` da pasta do Drive.
2. `sh juntar-iso-v7.sh` (junta e confere o SHA256 sozinho).
3. Boot em VM (disco descartável ≥ 25 GB, UEFI, 2 GB+ de RAM, rede ligada):
   boas-vindas → Resumo → revisar Sistema/Idioma/Rede/Disco/Usuário →
   instalar → reboot até o SDDM → login.
4. Depois no notebook auxiliar: ABNT2, som, Bluetooth, Wi-Fi de verdade.

## Atualização da retomada (23/12/2026, manhã)

A rodada da madrugada não travou no começo: ela implementou, compilou,
testou e subiu a ISO; o que faltou foi o fechamento (relatório final,
fontes repacotadas e o fim do teste LUKS, interrompido em `install-base`).

- **ISO:** `alpinora-installer-v7-20261223-x86_64.iso`,
  2.804.809.728 bytes, SHA256
  `42deecb867a542c50346b56029aa44a5d1e749ed9334ac275eb2a8c98df4906c`.
- **Download:** pasta privada no Google Drive do Wilson,
  "Alpinora instalador v7 2026-12-23":
  https://drive.google.com/drive/folders/1HnyoNGIzfkyBFT61BbU4DVuUTBjqXKs9
  — 6 partes (450 MiB, última menor) + `juntar-iso-v7.sh`/`.bat` +
  `SHA256SUMS-partes.txt`; MD5 de cada arquivo conferido local × Drive,
  todos íntegros. Juntar: `sh juntar-iso-v7.sh` (confere o SHA256).
- **Teste principal em QEMU (TCG, 2 GB, UEFI, 40 GiB + extra 8 GiB):**
  boot da ISO, boas-vindas v7 em screenshot, API real (status/disks/
  network/proposal com pendências e completa), instalação com disco
  adicional como swap, energia/swap desligado, root com senha (warning
  da proposta) — job `succeeded`, **17/17 etapas**. Reboot sem ISO:
  GRUB EFI → sistema instalado, screenshot com wallpaper Pico Aurora
  (SDDM subindo; login/desktop não capturados nesta rodada).
- **Fontes repacotadas:** `asap-instalador-fonte.tar.gz` 20.367.462 bytes
  SHA256 `fc503f56858250b7ce4b6347c6bbf1c5f6135951942d951422db2b4188fc3957`;
  `alpine-distro-fonte.tar.gz` 2.880.819 bytes SHA256
  `6600cf5fbb39f086f120a28a191be60ac018057842aed11b7b21d607199438a1`.
- **LUKS:** teste retomado na manhã de 23/12 (resultado abaixo quando fechar).

### Resultado LUKS (retomada, 23/12/2026)

Teste refeito do zero em disco descartável (40 GiB, 2 GB, UEFI, TCG),
mesma ISO entregue, nenhum código alterado: instalação LUKS
**`succeeded`, 16/16 etapas** (57min56s); reboot sem ISO pediu a senha
duas vezes — GRUB (`Enter passphrase for hd0,gpt2`, slot 0 aberto) e
initramfs (`Enter passphrase for /dev/vda2`) — e chegou à tela do SDDM
com Pico Aurora. Não provado: card de login/sessão KDE capturados,
firstboot no sistema LUKS, senha errada, ABNT2 físico no prompt.
Cosmético: GRUB loga `pt.gmo not found`, sem bloquear.
