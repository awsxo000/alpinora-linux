# Secure Boot e microcode — estado e plano

## Secure Boot: hoje, desativar

A ISO do Ibex Linux **não é assinada para Secure Boot**: o
`grub-efi` do Alpine e o kernel `linux-lts` não vêm assinados com
chave reconhecida pelo firmware. Em máquina com Secure Boot
ligado, a mídia pode nem bootar. **Instrução atual ao usuário:
desativar o Secure Boot no firmware para instalar** (o README diz
isso). Não prometer o contrário até o plano abaixo estar provado
em hardware.

### Plano técnico (quando for prioridade)

Conferido no aports 3.25-stable local (25/12/2026): existem
`sbsigntool` e `mokutil` (community); **não há pacote `shim`** no
Alpine. Caminhos, em ordem de esforço:

1. **Chave própria + MOK (sem shim):** assinar GRUB (e kernel, se
   for boot direto) com chave do projeto via `sbsigntool`
   (`sbsign --key ... --cert ...`), publicar o certificado e
   instruir o usuário a matriculá-lo com `mokutil --import`
   (exige senha de MOK e confirmação no firmware no reboot).
   Sem shim, o MOK não tem quem o verifique no boot — na prática
   isto só funciona combinado com o item 2 ou matriculando a
   chave direto no `db` do firmware (setup mode), o que é
   avançado demais para o usuário comum.
2. **Shim próprio:** compilar/empacotar o shim (projeto
   rhboot/shim) com o certificado do Ibex embutido e assinar o
   GRUB com a chave correspondente; o shim em si precisaria ser
   assinado pela Microsoft (processo de submissão/review do
   shim) para bootar sem matrícula manual — processo externo,
   demorado, fora do nosso controle de prazo.
3. **Assinatura via distro parceira:** reusar shim+GRUB assinados
   de outra distro não é aceitável como identidade nem
   necessariamente permitido pelas políticas de assinatura.

Recomendação registrada: manter "desativar o Secure Boot" como
instrução oficial na alfa; revisitar com o item 1+2 quando houver
chave de assinatura do projeto (a mesma decisão do repositório
APK, `docs/repositorio-apk.md`) e hardware para provar.

## Microcode (intel-ucode / amd-ucode)

Conferido no aports/índice local v3.25 (25/12/2026):

- `amd-ucode` é subpacote do `linux-firmware` (247 KB de .apk) e
  instala `/boot/amd-ucode.img`. Como o backend já instala o
  meta-pacote `linux-firmware` completo no sistema instalado, o
  arquivo **já está no disco** — mas ninguém o carrega: o GRUB
  gerado pelo instalador não tem linha de microcode.
- `intel-ucode` é pacote separado do main (16.580.203 B de .apk,
  16.775.069 B instalados) e **não** está em lista nenhuma hoje.
- O `mkinitfs` do Alpine não embute microcode no initramfs; o
  caminho no Alpine é o bootloader carregar a imagem de
  microcode como primeiro initrd:
  `initrd /boot/intel-ucode.img /boot/initramfs-lts`
  (idem `amd-ucode.img`; só um dos dois por máquina, ou os dois —
  o kernel ignora o que não casa com a CPU).

**Implementado no fechamento de integração (25/12/2026):**

- `intel-ucode` entrou na base do sistema instalado
  (`common_packages` do backend, só x86_64 — o pacote não existe
  para aarch64) e nos `apks` do perfil installer offline. Na
  netiso ele baixa na instalação (~16 MB), não vai na ISO nem no
  world do boot. O `amd-ucode` continua vindo do `linux-firmware`.
- O `grub.cfg` é gerado pelo `grub-mkconfig` (e regenerado depois:
  hibernação, trigger do pacote grub em `/boot`), então editar o
  `grub.cfg` na mão não sobreviveria. O instalador grava
  `GRUB_EARLY_INITRD_LINUX_STOCK="intel-ucode.img amd-ucode.img"`
  no `/etc/default/grub`: o `10_linux` do GRUB só inclui na linha
  `initrd` os arquivos que existirem em `/boot`, antes do
  initramfs — arquivo ausente não quebra o boot e o kernel ignora
  o microcode que não casa com a CPU. Após o `grub-mkconfig`, o
  instalador confere e registra no log quais imagens entraram
  (aviso, nunca falha, se alguma ficar fora).
- Pendente: validar com `dmesg | grep microcode` em hardware
  Intel e AMD na próxima ISO (sem ISO nesta rodada).
