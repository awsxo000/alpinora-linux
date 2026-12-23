# Estudo do Agama e plano de reformulação do instalador da Alpinora

Data: 22/12/2026 (noite). Pedido de Wilson: corrigir o rumo — KDE limpo
com temas padrão (sem temas globais Alpinora) e foco no instalador,
estudando a fundo o Agama da openSUSE para deixar o instalador da
Alpinora muito parecido com ele em funcionalidades, aparência e fluxo.
Este documento é estudo + plano; a reformulação ainda não foi
implementada, para Wilson aprovar antes.

## 1. O que o Agama faz

Pesquisa em fontes oficiais (agama-project.github.io,
github.com/agama-project/agama, documentação SUSE/openSUSE), feita em
22/12/2026. Versão mais recente localizada: Agama 26 (17/12/2026);
o Leap 16.1 saiu com o Agama 24, então detalhes visuais variam por
produto. Fontes completas na §6.

### 1.1 Arquitetura: instalador como serviço

O Agama se descreve como "service-based Linux installer": motor de
instalação, API e interfaces clientes separados, para reutilização e
integração. Nasceu na equipe do YaST para superar as limitações do
instalador antigo.

- **Agama server** (Rust): núcleo, API HTTP/WebSocket, serve a web UI.
- **Agama YaST service** (Ruby): partes complexas herdadas do YaST,
  sobretudo armazenamento e software; dependência sendo reduzida a
  cada versão (25 e 26 destacaram isso).
- **D-Bus só internamente**, entre server e serviço YaST; o plano é
  substituí-lo. Cliente↔servidor é HTTP/JSON + WebSocket p/ eventos.
- API descrita em **OpenAPI 3.1**, com schemas separados:
  `config.schema.json` (intenção), `proposal.schema.json` (plano
  calculado), `system.schema.json` (hardware detectado). Essa
  separação config/proposta/sistema é o conceito mais importante.
- **Frontend React + PatternFly**, servido pelo próprio Agama; na ISO
  live abre em navegador quiosque, e o mesmo endereço serve acesso
  remoto HTTPS (`https://<IP>` ou `agama.local` via mDNS, certificado
  autoassinado por padrão). Ou seja: a interface "gráfica" é web.
- Clientes além da web: CLI `agama` (config show/load/validate/edit,
  probe, install, questions, logs, status/monitor, finish),
  autoinstalação (`agama-auto`) e, no Agama 26, servidor MCP opcional
  desligado por padrão.

### 1.2 Fluxo: não é um wizard linear

O ponto central: depois da escolha inicial, o usuário cai numa
**página de visão geral (overview)** que é ao mesmo tempo painel,
resumo, índice de seções editáveis, lugar dos erros/pendências e do
botão final. A documentação diz que as seções podem ser visitadas
"in no particular order".

Ordem real: boot → idioma/teclado do instalador (barra superior) →
produto/modo (+ licença) → **overview** → edição livre das seções →
confirmação → progresso → conclusão/reboot.

- **Sem tela de boas-vindas longa**: a ISO sobe e abre a interface.
  Desde o Agama 25 dá pra sair do instalador antes de começar
  (reiniciar/desligar); depois que aplica alterações, não.
- **Idioma/teclado do instalador ≠ do sistema instalado**: barra
  superior muda só o instalador; idioma/teclado/fuso do sistema são
  seção de localização do overview. Correto, mas pode confundir —
  na Alpinora, escolher pt-BR/ABNT2 no início deve alimentar os dois.
- **Produto/modo**: uma imagem instala vários produtos (Tumbleweed,
  Slowroll, MicroOS, Leap, SLES) e modos (Standard/Immutable). A
  escolha afeta particionamento, padrões e registro. Na Alpinora há
  um produto só: essa tela desaparece.
- **Overview**: resumos de sistema/hostname, registro, idioma/região,
  rede, software, armazenamento e autenticação; cada seção mostra o
  estado, sinaliza erro/pendência e abre edição ao clicar. Botão de
  instalar embaixo; ferramentas (idioma, logs, config JSON, produto)
  no topo. Versões recentes: produto/logo e breadcrumbs em todas as
  páginas, monitor de tarefas sempre visível.
- **Sistema/hostname**: distingue hostname estático (persistente) de
  transitório (DHCP; no instalador pode ser `agama`). Importa no SLES
  por causa do registro. Desktop: só "nome do computador" validado.
- **Rede**: Wi-Fi/cabo, DHCP/manual, IP/DNS, bridges/bonds/VLANs
  evoluindo. Alterações valem **imediatamente** no ambiente live —
  cuidado em instalação remota. Lição: deixar claro o que vale pro
  live, pro sistema instalado ou pros dois.
- **Registro**: SCC/RMT, código + e-mail. Específico SUSE comercial;
  sem equivalente na Alpinora.
- **Idioma e região**: idioma, teclado e fuso num formulário só, com
  campos pesquisáveis que filtram ao digitar. Ótimo p/ listas longas.
- **Software**: seleção deliberadamente simples — poucos **padrões**
  (patterns) curados com busca; pacotes individuais só depois de
  instalar. No Tumbleweed, nem todos os padrões do repo aparecem.
  Adaptação: base KDE curada + módulos ASAP por benefício.
- **Armazenamento — proposta, não particionador**: filosofia oficial
  é não oferecer particionador clássico; o usuário descreve em alto
  nível e o Agama calcula. Começa simples: escolher disco e como
  obter espaço (apagar, encolher, espaço livre, reutilizar). A
  proposta inicial é simplista de propósito (um disco, padrão do
  produto, até 5 tentativas em discos diferentes), ao contrário do
  YaST, que tentava qualquer configuração viável sozinho. Agama 26:
  Tumbleweed/Slowroll tentam redimensionar p/ dual boot; Leap sugere
  disco inteiro.
- **Editor de armazenamento**: configuração e **resultado planejado**
  lado a lado — lista de ações + tabela do estado final — recalculados
  a cada alteração. Suporta vários discos, reutilizar partições/home,
  LVM (calcula partições físicas e overheads), disco sem tabela,
  partições de boot automáticas (EFI/PReP/Zipl), reescanear
  dispositivos. Limites reconhecidos: não substitui o Expert
  Partitioner, a web não expõe tudo que o perfil suporta (ex.: criar
  RAID ainda incompleto na UI), config não gerenciável pede reset.
  O Agama 26 reformulou essa tela porque usuários não achavam ações
  comuns como reutilizar partição.
- **Criptografia/LVM/Btrfs/snapshots**: FDE opcional, snapshots Btrfs
  e opções de boot na tela do SLES; perfil descreve muito mais.
  Modelo declarativo parcial: pedir só `/` + swap e o Agama infere
  fs, tamanhos, boot e snapshots; tudo pode ser sobrescrito e voltar
  ao automático. Conceito transferível ≠ política SUSE (Btrfs +
  Snapper + rollback integrado a boot/kernel/apk).
- **Autenticação**: exige alguma forma antes de instalar — senha de
  root, chave SSH de root, usuário dedicado ou combinação; sem isso
  o botão fica bloqueado. SLES recomenda usuário comum com sudo.
- **Resumo = overview**: não há tela final separada. Cada seção resume
  consequência (ex.: risco de perda de dados), clica, edita, volta e
  vê atualizado. Exige resumos de seção muito bem escritos.
- **Botão que comunica risco**: desabilitado com problema; "Install
  now with potential data loss" quando pode apagar dados; "Install
  now" nos demais casos; ainda pede confirmação ao clicar.
- **Progresso**: monitor de tarefas sempre visível, logs pelo menu;
  CLI tem status/monitor (esperando/bloqueado/executando/concluído).
- **Conclusão**: tela final com reboot e verificação do login.

### 1.3 Modelo conceitual: config, proposta, issues, questions

- **Configuração**: intenção declarativa, pode ser parcial.
  **Proposta**: resultado calculado de config + produto + hardware.
  **Sistema**: fatos detectados. Schemas separados formalizam isso.
  O mesmo algoritmo serve interativo e automatizado: a web UI é só
  uma forma de editar a config que um perfil JSON descreveria.
- **Edição a partir do resumo**: editar seção → recalcula proposta →
  atualiza resumo, erros, impacto nas outras seções e o botão final.
- **Validações/issues com severidade**: erro no overview bloqueia o
  botão; no armazenamento distingue config inválida, corrigível pela
  UI, proposta que falhou ao alocar e config válida não suportada
  pela web. Formalizar p/ Alpinora: erro bloqueante / aviso com
  consequência (confirmação consciente) / informação (decisão
  automática explicada).
- **Questions de runtime**: perguntas que surgem durante a instalação
  (senha de disco criptografado, falha de repositório, erro de
  bootloader com retry/skip, GPG), com respostas pré-definidas no
  perfil automatizado. Validação antes de destruir; pergunta quando o
  mundo real diverge; erro fatal preserva logs e explica o estado
  do disco.

### 1.4 Aparência, acessibilidade, i18n

- Layout: cabeçalho (produto/logo, breadcrumbs, ferramentas), área
  principal com overview/formulário, seções clicáveis, botão final,
  monitor de progresso, ferramentas de logs/config/idioma/aparência/
  terminal web. Não é sidebar permanente (docs antigas do SLES ainda
  mostram menu à esquerda — screenshots antigos não são referência).
- PatternFly: formulários/tabelas/alertas/busca de aplicação web
  administrativa, densidade confortável, sem imitar desktop KDE.
  Copiar a disciplina de componentes, não o visual.
- **Aparência**: Agama 22 trouxe claro/escuro com tokens PatternFly
  6.5 e alto contraste WCAG AAA; cada produto rebrandeia com poucos
  tokens, sem tocar código; alto contraste protegido de customização.
- **Acessibilidade**: componentes PatternFly, refinos contínuos
  (Agama 24: teclado, formulários, leitores de tela) e, no Agama 26,
  Orca + brltty + drivers de som na mídia. A equipe admite que ainda
  está aprendendo e pede feedback — compromisso real, em maturação.
- **i18n**: Weblate do openSUSE, componentes separados (web, Ruby,
  Rust, produtos), idiomas conforme cobertura. Estruturar strings
  p/ tradução desde o início, mesmo começando PT/EN.

### 1.5 Automação: perfis, CLI, API

- Perfis **JSON/Jsonnet** (e AutoYaST parcial) descrevem produto,
  usuário, rede, software, armazenamento, scripts pré/pós. Início via
  `inst.auto=<URL>`, arquivo `autoinst.*` em local predefinido,
  perfil injetado na ISO ou `inst.script=<URL>`; sem perfil, volta
  ao interativo.
- Fluxo útil: configurar na web → `agama config show > profile.json`
  → reutilizar. API HTTP OpenAPI 3.1 pública, com CORS opcional no
  Agama 26. P/ Alpinora: API pública é excesso/risco no início; API
  interna tipada (config/proposta/progresso/questions/logs) é a
  parte que vale copiar.

### 1.6 Maturidade

Não é protótipo: padrão no Leap 16.0/16.1, SLES 16/16.1; Tumbleweed
anunciou a troca do YaST pelo Agama em 09/11/2026, concluindo no fim
de 2026. Agama 26: nova UI de armazenamento, Orca/brltty, MCP
opcional, CORS, escolha de bootloader por config, bonds/bridges,
boot live mais leve, menos YaST. Roadmap mutável (Agama 27: perfis de
segurança, bootloader na UI, senha de GRUB, editar JSON na web;
médio prazo: NVMe-oF, RAID MD na UI, Btrfs avançado, reinstalação).
Mesmo com equipe profissional e YaST herdado, armazenamento e
usabilidade precisaram de muita iteração — escopo inicial estreito,
casos comuns bem resolvidos, impacto cristalino.

## 2. Auditoria do instalador atual do ASAP

Wizard linear de 7 etapas na casca do assistente
(`frontend/assets/app.js`, `INSTALLER_STEPS`): Boas-vindas → Rede →
Disco → Usuário → Resumo → Instalação → Pronto. Backend forte em
validação destrutiva, mas modelo ainda "formulário único enviado no
fim" (`InstallRequest` em `backend/src/installer/validate.rs`), não
"proposta editável" estilo Agama.

Divergências concretas, priorizadas:

1. **Resumo não editável** (`installerSummaryView`): sem links por
   seção; editar = voltar pela sidebar e avançar de novo. No Agama o
   resumo é o hub editável.
2. **Rede falsa** (`installerNetworkView`): etapa inteira declarativa
   (WLAN/eth0/offline, rótulos fixos), sem detectar/conectar/testar.
3. **Tela Disco sobrecarregada e fora de ordem** (`installerDiskView`):
   modo antes da lista de discos; editor/alongside + swap +
   confirmação empilhados.
4. **Decisões espalhadas**: hibernação no Resumo (longe do swap), ack
   destrutivo manual no Resumo e nos outros modos no Disco.
5. **Sem proposta/validação incremental**: erro só no POST final,
   string única pt-BR sem seção/campo; fuso detectado pode nem estar
   na allowlist do backend; listas idioma/teclado duplicadas.
6. **Cancelamento inalcançável**: backend aceita antes do
   particionamento, UI sem botão; falha sem recuperação guiada.
7. **Progresso enganoso**: % por contagem de etapas, checkpoint cru,
   log sempre aberto, sem visão amigável.
8. **Módulos sem escolha**: os 9 vão sempre; Resumo vira vitrine.
9. **Navegação rígida e sem memória**: sem pular p/ seções válidas,
   grupo "Sistema" sem sentido na sidebar, reload perde rascunho.
10. **Duplicação visual**: topbar + eyebrow + H1 + H2 repetem a etapa;
    hero de marketing; "card para tudo" com 3 linguagens de seleção.
11. **Usuário**: sem confirmar/mostrar senha, username não derivado,
    caixinhas perigosas com peso visual comum, hostname escondido.
12. **Acessibilidade incompleta**: texto grande parcial/só-ícone, sem
    radiogroup/checkbox semânticos, H1 sem foco visível.
13. **i18n vazando**: EN com erros/motivos/etapas em pt-BR.
14. **Docs do contrato defasadas** (`docs/API.md` do ASAP).

Preservar: revalidação destrutiva em camadas, texto exato do que
formata/apaga/mantém, editor manual com pendências/desfazer,
alongside com "o que é preservado", senha nunca renderizada/logada,
foco restaurado, tema claro/escuro, log ao vivo com checkpoint, argv
fixo, escuta só em 127.0.0.1.

## 3. O que copiar, adaptar e não copiar

### Copiar (conceitos e comportamentos)

1. **Overview como resumo editável**, com seções clicáveis, resumos de
   consequência, erros visíveis e botão final no mesmo lugar.
2. **Liberdade de ordem** após entrada inicial (idioma/teclado/rede).
3. **Configuração × proposta × sistema** separados e tipados.
4. **Recálculo imediato** de resumo, espaço, ações e erros.
5. **Lista de ações destrutivas** explícita antes de confirmar.
6. **Botão que nomeia o risco** ("Instalar — o disco X será apagado").
7. **Erro bloqueante × aviso × informação**, semântica e visual.
8. **Questions de runtime** separadas de validação.
9. **Campos pesquisáveis** p/ idioma/teclado/fuso num formulário só.
10. **Ferramentas visíveis**: logs, config exportável, info do
    sistema, sair antes de começar.
11. **Acessibilidade desde o desenho**: teclado, foco, alto contraste,
    leitor de tela, claro/escuro tokenizado.
12. **Exportar a configuração** em JSON p/ repetir/depurar/automatizar.

### Adaptar (Alpine/KDE/OpenRC/ASAP)

1. Sem seleção de produto: boas-vindas curta (idioma/teclado/rede).
2. Software = módulos ASAP por benefício, base KDE curada; nada de
   pacotes apk individuais nem patterns zypper.
3. Backend único leve no ASAP/Rust, API interna tipada; sem HTTP
   público, D-Bus ou Ruby/YaST. Rede só com caso real e seguro.
4. Serviços OpenRC reais, verificáveis após reboot; nada de assumir
   systemd/NetworkManager/Cockpit.
5. Armazenamento opinativo desktop: disco inteiro, ao lado/
   redimensionar, reutilizar `/home`, manual simples, LUKS opcional;
   LVM/RAID/Btrfs avançado só com boot/recuperação completos.
6. Autenticação desktop: usuário principal administrativo, root
   bloqueado ou opcional, consequências claras.
7. Identidade KDE/ASAP (Breeze claro/escuro), não PatternFly visual.
8. Rede com estado claro: live × instalado, dependência dos módulos
   online e o que conclui no primeiro boot.
9. Progresso por etapas humanas do ASAP, log acessível sem poluir.

### Não copiar

Registro SCC/RMT e licenças; modo immutable/transacional; Btrfs +
Snapper por imitação; particionador abstrato demais (o próprio Agama
reformulou o storage por confusão); web remota por padrão; navegador
pesado na ISO; pacotes individuais; MCP/IA no instalador;
complexidade empresarial (iSCSI, DASD, multipath, PXE corporativo,
AutoYaST).

## 4. Plano priorizado de reformulação

Sem implementar ainda — Wilson aprova antes. Etapas implementáveis,
cada uma entregável e testável em VM:

**Etapa 0 — Contrato e protótipo (sem backend novo)**
- Desenhar telas novas no protótipo clicável: boas-vindas curta,
  overview/resumo editável, seções (Sistema, Idioma e região, Rede,
  Software/módulos, Armazenamento, Autenticação), progresso, pronto.
- Definir resumos de consequência por seção e textos de risco.
- Wilson aprova visual/fluxo antes de código.

**Etapa 1 — Modelo config/proposta no backend**
- `InstallConfig` parcial e editável + `Proposal` calculada +
  `issues` por seção (erro/aviso/info) com códigos traduzíveis.
- Endpoints internos: ler/atualizar config, validar/propor sem
  instalar, exportar config JSON. `POST install` passa a consumir a
  proposta validada, mantendo revalidação destrutiva atual.
- Listas únicas de idioma/teclado/fuso vindas do backend (fim da
  duplicação front/back e da armadilha do fuso detectado).

**Etapa 2 — Overview e navegação nova (frontend)**
- Overview como tela principal pós-boas-vindas; seções clicáveis com
  resumo/erro/aviso; liberdade de ordem; breadcrumbs; sem sidebar de
  wizard nem hero; botão final nomeando o risco; confirmação final
  enxuta (o overview já é o resumo).
- Rascunho persistido (sem senha) p/ reload não perder tudo.

**Etapa 3 — Seções reorganizadas**
- Idioma/região: formulário único pesquisável (idioma, teclado com
  teste aplicado ao ambiente, fuso completo).
- Rede real: detectar interfaces, estado/IP, Wi-Fi com SSID/senha,
  aplicar no live e copiar p/ instalado, deixar claro o escopo.
- Armazenamento: disco primeiro, depois estratégia (apagar/ao lado/
  manual/reutilizar), resultado planejado ao lado (ações + estado
  final), swap + hibernação juntos, confirmação destrutiva única e
  consistente entre modos.
- Autenticação: nome → username derivado, confirmar/mostrar senha,
  força, root opcional com consequência, hostname em Sistema.
- Software/módulos: escolha dos opcionais por benefício, dependências
  automáticas, resumo em uma linha no overview.

**Etapa 4 — Progresso, questions e recuperação**
- Etapas humanas com pesos reais, log amigável/detalhado alternável,
  copiar/salvar log, botão cancelar (antes do particionamento),
  falha com orientação por tipo e recarregar discos.
- Questions de runtime (ex.: senha LUKS, falha de rede/repo) com
  respostas tratáveis e log preservado.

**Etapa 5 — Acessibilidade, i18n e acabamento**
- Radiogroup/checkbox semânticos, foco visível, texto grande de
  verdade, alto contraste, erros/etapas traduzidos PT/EN, Orca na
  mídia se couber no orçamento de RAM da ISO instaladora.
- Atualizar `docs/API.md`/`ARQUITETURA.md` do ASAP no mesmo passo.

**Etapa 6 — Automação (depois, se Wilson quiser)**
- Perfil JSON de instalação (exportar/importar), CLI de diagnóstico;
  sem API pública nem instalação remota por padrão.

Critério de pronto por etapa: `cargo test`/clippy/fmt, `node --check`,
protótipo/fluxo navegado, instalação completa em VM com disco
descartável e reboot até o desktop, evidência separando o provado do
não provado.

> **Etapa 0 entregue (22/12/2026 à noite, aprovada por Wilson):**
> protótipo clicável em `docs/instalador-prototipo-agama.html`
> (arquivo único, sem CDN/fontes externas, dados fictícios):
> boas-vindas curta → overview com seções editáveis em qualquer
> ordem, issues com severidade e botão que nomeia o risco →
> confirmação enxuta → progresso com log alternável e cancelar
> antes do particionamento → conclusão. Tema claro/escuro e PT/EN.
> Validado com `node --check` e teste de lógica com DOM simulado
> (fluxo, bloqueios e liberação do botão). Aguarda a navegação e a
> aprovação visual/de fluxo de Wilson para seguir à Etapa 1.
>
> **Atualização (23/12/2026):** Wilson rejeitou a **aparência** da
> v1 do protótipo ("muito feio mesmo" — visual genérico estilo
> PatternFly); ícones, cores e organização do instalador/ASAP
> anterior estavam melhores. O fluxo/lógica do Agama não foi o
> problema. Protótipo refeito no mesmo arquivo (**v2**): fluxo
> Agama (overview, issues, botão que nomeia risco) com o visual
> do ASAP anterior — paleta verde-petróleo `#0f7b6c`, sidebar com
> símbolo, topbar com chip de estado, hero, cartões/tiles e
> ícones de traço do frontend real, tema claro/escuro, PT/EN.
> Validado com `node --check` e renderização em DOM simulado.
> Aguarda nova navegação/aprovação de Wilson.

## 5. Temas globais removidos nesta rodada

Decisão de Wilson (22/12/2026 à noite): sem temas globais Alpinora
claro/escuro. KDE limpo, completo, ferramentas fundamentais bem
integradas ao OpenRC (ex.: Flameshot no lugar do Spectacle).
Identidade/temas extras pelo site do projeto.

- `minha-distro-wallpapers` 0.2.0-r2: removidos
  `org.alpinora.desktop`/`org.alpinora.dark.desktop`;
  `/etc/xdg/kdeglobals` → `org.kde.breeze.desktop` /
  `org.kde.breezedark.desktop`.
- Pico Aurora continua padrão sem tema próprio: Breeze pede "Next" e
  o pacote fornece `/usr/share/wallpapers/Next` → `AlpinoraPicoAurora`.
  Fundo do SDDM continua Pico Aurora; 4 wallpapers selecionáveis.
- Verify do instalador não exige mais tema global próprio.
- Prova visual do padrão em VM/hardware ainda pendente.

## 6. Fontes

- https://github.com/agama-project/agama
- https://agama-project.github.io/docs/devel/architecture
- https://agama-project.github.io/docs/overview/webui
- https://agama-project.github.io/docs/user/guides/storage
- https://agama-project.github.io/docs/overview/unattended
- https://agama-project.github.io/docs/user/reference/cli
- https://agama-project.github.io/docs/user/reference/openapi
- https://agama-project.github.io/docs/user/reference/profile/answers
- https://agama-project.github.io/docs/user/profile/working_with_profiles
- https://agama-project.github.io/docs/devel/i18n
- https://agama-project.github.io/about/roadmap
- https://agama-project.github.io/blog/2026/12/17/agama-26
- https://agama-project.github.io/blog/2026/10/21/agama-25
- https://agama-project.github.io/blog/2026/09/11/agama-24
- https://agama-project.github.io/blog/2026/06/16/agama-22
- https://agama-project.github.io/blog/2022/03/31/first-public-release
- https://news.opensuse.org/2026/11/09/agama-is-coming-to-tw/
- http://documentation.suse.com/sles/16.1/html/SLES-ppc-agama-based-installation/
- https://documentation.suse.com/sles/16.1/html/SLES-x86-64-agama-automated-installation/index.html
