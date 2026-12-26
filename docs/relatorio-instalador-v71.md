# Relatório — ISO Alpinora v7.1 (23/12/2026)

Correções: Discover/menu/barra/Flatpak (env Nix/Flatpak semeado antes do
primeiro login, placeholder do Discover, autostart one-time fixando na
barra) e boot limpo (hostname estático `alpinora`, ESP sem fsck a cada
boot, hwclock explícito).

## ISO

- `alpinora-installer-v7.1-20261223-x86_64.iso`, 2.804.809.728 bytes
- SHA256 `d9d0e258860d3f172db1c5b1053659b553b5d469ccef4f1a38c4338f94ddc38a`
- Drive (privado): pasta "Alpinora instalador v7.1 2026-12-23",
  https://drive.google.com/drive/folders/1oIxUUGpV3jMLwvZRLg93f0KzFtcskUxq
  — 6 partes de 450 MiB + `juntar-iso-v71.sh`/`.bat` +
  `SHA256SUMS-partes.txt`; MD5 de cada parte conferido local × Drive.
  Juntar: `sh juntar-iso-v71.sh` (confere o SHA256).
- Fontes: `asap-instalador-fonte.tar.gz` 20.381.070 bytes SHA256
  `37d83ae09e4a22f7f18c2a9d5a561b64986fa84f5a95a4df1d59d002f54105aa`;
  `alpine-distro-fonte.tar.gz` 2.883.878 bytes SHA256
  `711f6cd62bc4fa69a3b600261350740f4aaa40b418edbd9a520283fdb50451f3`.

## Teste QEMU (TCG, 2 GB, UEFI, disco 40 GiB, RTC UTC)

Provado: instalador abre (Boas-vindas), proposta sem issues, instalação
17 etapas com verify ok (~69 min em TCG), reboot sem ISO até SDDM
(Pico Aurora, login aceito, kwin_wayland), hostname `alpinora`, sem
fsck.fat na ESP, serviços [ ok ], sem clock skew, env Nix/Flatpak e
placeholder do Discover presentes, XDG_DATA_DIRS correto.

Não provado: firstboot Nix/Flatpak/OpenGL e Discover/OBS finais — o DNS
do NAT do QEMU neste ambiente não resolveu (rede instalada OK, gateway
responde; host resolve normal), firstboot reagendou para o próximo boot
como desenhado. Painel/menu visual também não provado (sessão preta em
TCG com firstboot competindo). Ressalvas cosméticas: `hwclock` timeout
no boot da VM e `grub locale pt.gmo not found`.

Evidências: `files/alpinora-prototipo-preview/v71-*.png` e
`v71-relatorio.txt`.
