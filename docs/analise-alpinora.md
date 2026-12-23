# Análise da Alpinora — 22/12/2026

Pedido de Wilson: o que a Alpinora faz hoje, o que faz bem, o que precisa
melhorar — aplicando só melhorias seguras, sem nada drástico e sem quebrar
muitos pacotes. Base: código do instalador/ASAP, listas curadas, docs e
testes existentes (cargo 112/112 após esta rodada).

## O que ela faz hoje

ISO instaladora direta (sem live KDE) que boota em ~2 GB de RAM num quiosque
Wayland mínimo (cage/seatd/Firefox) com o instalador baseado no ASAP
(Rust + interface web local, PT/EN, tema claro/escuro). Instala Alpine
3.25.1 + KDE Plasma 6.8 curado pacote a pacote, com particionamento
automático ou manual, swap adaptativo (sem swap / pequeno / hibernação),
usuário com opção de acesso root, e os 9 módulos do ASAP aplicados na
instalação — Nix, Flatpak e OpenGL concluem automaticamente no primeiro
boot (`asap-firstboot`). Temas padrão do KDE, ABNT2, pt_BR,
America/Sao_Paulo, NetworkManager, PipeWire, Bluetooth, fontes completas,
btop e Kitty.

## (a) Pontos fortes — preservar

- **Instalador seguro por desenho**: operações fixas e validadas no backend,
  sem shell livre da tela; disco da mídia nunca é tocado; resumo destrutivo
  exato antes de confirmar; senha via stdin, nunca em argv/log.
- **Leveza real**: instalador em 2 GB de RAM contra 6–8 GB do live KDE;
  sistema instalado enxuto (musl/OpenRC) com desktop completo.
- **Controle de pacotes**: lista curada sem meta-pacote pronto, meta-pacote
  próprio e repositório local assinado com prioridade — correções nossas
  entram sem esperar o upstream (ex.: `sddm-weston`).
- **Sistema nasce pronto**: áudio, rede, Bluetooth, energia, fontes e
  integração KDE/OpenRC aplicados na instalação; o que depende de rede
  conclui sozinho no primeiro boot, com log e nova tentativa a cada boot.
- **Permissões revisadas**: root travado, doas/Polkit pelo grupo wheel,
  home 750, grupos de desktop completos (wheel/audio/video/render/input/
  lp/plugdev/netdev/cdrom).
- **Testes**: 112 testes no backend cobrindo validação de layout, swap,
  permissões e identidade; frontend com paridade PT/EN.

## (b) Melhorias seguras aplicadas nesta rodada

1. **Identidade Alpinora**: o sistema instalado agora grava
   `/etc/os-release` como Alpinora (`ID=alpinora`, `ID_LIKE=alpine`), e os
   títulos/motd dos perfis e o `config.env` deixaram o placeholder
   "Minha Distro". IDs de pacote/artefato preservados para não quebrar o
   que já foi validado.
2. **Foco de teclado visível** no instalador/assistente: `:focus-visible`
   ganhou contorno sólido além do anel — limitação de acessibilidade
   observada no teste em VM.
3. **Primeiro boot mais resiliente**: `asap-firstboot` tenta de novo no
   mesmo boot após 120 s (rede/DNS que estabiliza depois do login) e o log
   tem teto de ~5 MiB para tentativas repetidas sem rede não encherem o
   disco.

Nenhum pacote foi adicionado ou removido nesta rodada.

## (c) Para decisão de Wilson — não aplicado

| Item | Prós | Contras / risco | Recomendação |
|---|---|---|---|
| ~~Remover wallpapers do Plasma (294 MiB) por pacote próprio~~ | ISO ~300 MiB menor | — | **Feito em 22/12/2026**: Wilson aprovou os wallpapers próprios da Alpinora; `minha-distro-wallpapers` 0.2.0 (~1,7 MB) substituiu o pacote do Plasma em todas as listas, com Pico Aurora como padrão via link wallpapers/Next e temas padrão Breeze (temas globais próprios removidos na r2 por decisão de Wilson, 22/12/2026 à noite) |
| Limpeza de apps (plasma-welcome, ocean-sound-theme, kdeplasma-addons, kinfocenter, plasma-browser-integration, plasma-disks, kmenuedit, kwalletmanager) | ISO menor, menos ruído | Cada remoção é decisão de produto; soma ~17 MiB sem wallpapers | Aprovar item a item em `limpeza-de-apps.md` |
| `linux-firmware` completo no destino vs. firmwares seletivos | Seletivo economiza centenas de MiB | Risco de hardware sem firmware (GPU/rede) não bootar | Manter completo por ora; seletivo só com lista testada em hardware real |
| Reempacotar traduções `-lang` só pt_BR+en | Economia grande de espaço | Manutenção contínua a cada atualização do KDE | Avaliar depois do repositório público |
| Repositório público HTTPS + CI de releases | Atualizações das nossas correções via `apk upgrade` | Infraestrutura e custo de manutenção | Próximo passo estrutural, com direção de Wilson |
| Tela de Rede com Wi-Fi de verdade no instalador | Instalar já conectado | API nova de Wi-Fi no quiosque; hoje é declarativa | Vale fazer; escopo médio, testar em hardware |
| zram além do swapfile | Responsividade em pouca RAM | Interage com hibernação/energia; precisa validar | Estudar com calma, não misturar com swap atual |
| Renomear meta-pacote/IDs `minha-distro` para `alpinora` | Identidade consistente | Quebra nomes de artefatos/repo já validados | Fazer numa virada de versão, de uma vez |

## Sem prova ainda

- Conclusão de Nix/Flatpak/OpenGL no primeiro boot em rede real (aguardando
  o log do teste de Wilson).
- Instalação real das mudanças recentes (particionamento manual, caixinha
  de root, btop/Kitty, identidade/foco/firstboot desta rodada) em VM ou
  hardware — Wilson compila e testa no Alpine dele.
- Wi-Fi, Bluetooth, áudio e hibernação em hardware real variado.
