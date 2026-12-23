# Cópia do Agama tela por tela — instalador da Alpinora

Decisão de Wilson (23/12/2026): ele abre a ISO do Agama (openSUSE) e
manda prints de todas as telas, uma a uma; cada tela é copiada
exatamente (layout, proporções, fluxo), adaptando só conteúdo, ícones
e detalhes para a Alpinora. Isso substitui o protótipo interpretado.

## Checklist de telas

- [x] **1. Produto** (`tela-01-produto.html`) — feita, aguardando
  conferência do Wilson. Print de referência: "Select a product"
  (MicroOS / Tumbleweed / Slowroll).
- [ ] Demais telas — aguardando prints do Wilson, uma a uma.

## Decisões de adaptação

### Tela 1 — Produto

O Agama oferece 3 produtos openSUSE; a Alpinora passa a oferecer 3
edições (**proposta, Wilson confirma**):

1. **Alpinora** — desktop KDE Plasma completo, todos os módulos do
   ASAP aplicados na instalação (edição recomendada).
2. **Alpinora Essencial** — KDE limpo só com módulos fundamentais
   (OpenRC, áudio, Bluetooth, rede, energia, fontes), sem Nix/Flatpak.
3. **Alpinora Mínima** — base Alpine enxuta sem desktop
   pré-configurado, para montar do seu jeito com o ASAP.

Adaptado do print, mantendo o layout fiel:

- Título "Selecione um produto"; topo direito com logs, "Português",
  teclado "br", brilho (tema claro/escuro) e chevron.
- Intro, divisor, "Escolha entre 3 produtos disponíveis", lista com
  radio + ícone + nome semibold, descrição cinza truncada com
  "Mostrar mais/menos" expandindo de verdade.
- Ícones: símbolo do ASAP na Alpinora; variantes SVG de traço em
  cores distintas para Essencial (pico) e Mínima (círculo+).
- Botão "Selecionar" cinza desabilitado até escolher; ao selecionar,
  verde-petróleo `#0f7b6c` (acento nosso).
- Prévia PNG 1440×900 em
  `files/alpinora-prototipo-preview/agama-tela-01-produto.png`
  (renderizada via WeasyPrint, sem navegador: ícones de traço podem
  sair preenchidos e o botão pode ficar abaixo da dobra em 900px de
  altura — no HTML ele existe no fim da lista, como no Agama).

## Virada de direção (23/12/2026)

Wilson esclareceu: as cópias tela a tela desta pasta são **referência de
lógica/fluxo**, não o visual final. A aparência deve ser própria e
melhorada — sem ficar "na cara" que é cópia do Agama — com os ícones da
primeira versão do instalador/ASAP e **cards** nas opções do início.

Resultado: `docs/instalador-prototipo-v3.html` — protótipo navegável
completo com a lógica do Agama (produto → overview com issues e botão
que nomeia o risco → seções editáveis → confirmação → progresso →
conclusão) e visual próprio ASAP/Alpinora (verde-petróleo, símbolo,
ícones de traço da primeira versão, cards de edição e de seção, tema
claro/escuro). Prévias em `files/alpinora-prototipo-preview/v3-*.png`.
