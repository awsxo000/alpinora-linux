# Relatório — Alpinora netiso (24/12/2026)

> **Nota (24/12/2026):** documento histórico. O Cinnamon foi abandonado por decisão do Wilson (fora do estável do Alpine, só edge/testing; login em loop em hardware real não resolvido nem com `dbus-x11`). Ambientes atuais: KDE Plasma (padrão) e GNOME.

Decisão do Wilson: netiso com seleção de ambiente no instalador —
KDE Plasma (padrão), GNOME e Cinnamon — baixando o sistema durante
a instalação.

## ISO final

- `alpinora-netiso-20261224-x86_64.iso`
- 1.126.367.232 bytes (~1,05 GiB; cabe num arquivo do GitHub Releases)
- SHA256 `9bc3d497cf80bd00fee9b2352a84a3e80eb34c482d49fa65c5c0c11e9a23d1fa`
- Drive (privado): pasta "Alpinora netiso 2026-12-24",
  https://drive.google.com/drive/folders/1W3I4rqkp09JippvCV4VoqrOSY1zSE_bH
  — 3 partes de 450 MiB + `juntar-iso-netiso.sh` +
  `SHA256SUMS-partes.txt`; MD5 de cada parte conferido local × Drive.
  Juntar: `sh juntar-iso-netiso.sh`.
- A pasta da v7.1 foi para a lixeira do Drive (restaurável).
- Apkovl conferido por dentro: API do instalador só em 127.0.0.1,
  sem proxy de teste; repo local embutido com `asap-0.1.0-r9.apk`
  (correção GNOME), wallpapers, meta desktop e os 8 pacotes do
  Cinnamon vendorizados do edge/testing.

## O que foi implementado

- Seleção de ambiente em cards (PT/EN/ES), Resumo mostrando a
  escolha e estimativa de download (KDE ~1,83 GiB, GNOME ~1,54 GiB,
  Cinnamon ~1,42 GiB).
- Netiso: ISO só com instalador + firmwares de rede; sistema
  baixado dos repositórios oficiais Alpine v3.25 main+community.
  Pré-checagem antes de apagar o disco (rede + simulação do
  fechamento de pacotes); sem rede, pendência bloqueante e disco
  intacto. Download com cache/resume e novas tentativas.
- Display manager por ambiente: SDDM (KDE), GDM (GNOME),
  LightDM (Cinnamon); só a sessão do ambiente escolhido.
- Módulos KDE-específicos só no KDE; equivalentes GNOME/Cinnamon;
  rede/áudio/Bluetooth/fontes/energia/Nix/Flatpak/OpenGL para todos.
- Correções incluídas: filesystems ext4/XFS/Btrfs/F2FS, menu de
  idioma do rodapé, sessões SDDM só Plasma (sem Weston), SDDM no
  idioma do sistema, i18n do backend PT/EN/ES.
- Bug achado e corrigido na prova: `gnome-themes-extra` não existe
  no Alpine 3.25 e quebrava a instalação GNOME no preflight
  (disco intacto); removido das listas, com teste anti-regressão.
- Validação de código: `cargo test` 179/179, clippy/fmt limpos,
  `node --check`, i18n PT/EN/ES 460/460/460.

## Provado em QEMU (TCG, rede via proxy local de teste)

| Cenário | Prova | Resultado |
|---|---|---|
| KDE netiso | Instalação completa + reboot | ✅ succeeded 17/17 em ~114 min; reboot até SDDM (log do greeter; screenshot visual do greeter não capturado em TCG) |
| GNOME netiso | Instalação completa + reboot | ✅ succeeded 17/17 em ~97 min (RAM 3072); reboot com GDM visual em pt-BR, usuário criado |
| Sem rede | Proposta + install | ✅ recusado no preflight, disco intacto |
| Propostas KDE/GNOME/Cinnamon | API em guest | ✅ as três sem issues |

## Não provado ainda

- Cinnamon: só proposta validada; instalação completa + LightDM
  ainda não executada.
- Login/sessão KDE visual nesta ISO (só log do SDDM) e conclusão
  do firstboot Nix/Flatpak/OpenGL nesta ISO.
- Wi-Fi, som, Bluetooth e ABNT2 em hardware real (notebook auxiliar).
- Boot com raiz Btrfs e F2FS/BIOS (pendência da matriz FS).
- A ISO final difere das ISOs de teste só pela remoção do proxy/API
  de teste e pelo pacote asap r9; ela mesma não foi bootada após o
  rebuild final — o primeiro boot dela é o teste do Wilson.

## Como testar

Baixar as 3 partes + script da pasta do Drive, `sh
juntar-iso-netiso.sh`, bootar VM UEFI com 2 GB+ de RAM e rede
ligada, escolher o ambiente e instalar. Sem rede a netiso não
instala — é a troca pelo tamanho pequeno.
