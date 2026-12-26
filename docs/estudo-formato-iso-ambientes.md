# Estudo — formato da ISO com KDE/GNOME/Cinnamon (23/12/2026)

> **Nota (24/12/2026):** documento histórico. O Cinnamon foi abandonado por decisão do Wilson (fora do estável do Alpine, só edge/testing; login em loop em hardware real não resolvido nem com `dbus-x11`). Ambientes atuais: KDE Plasma (padrão) e GNOME.

Estudo para debate (pedido de Wilson, pausa antes de implementar seleção
de ambiente). Nenhum código de DE nem ISO nova nesta rodada.

## Método e margem

- Índices `APKINDEX` oficiais baixados em 23/12/2026: Alpine **v3.25**
  main+community e **edge/testing** (x86_64). Fechamento de dependências
  resolvido sobre o índice (`S` = tamanho do `.apk`/download, `I` =
  instalado), descontando o que a ISO atual já carrega (listas
  `packages/*.txt` + `profiles/mkimg.installer.sh` + alvo do instalador).
- Calibração: o fechamento das listas atuais soma 2,04 GiB de `.apk`;
  a ISO v7.1 real tem 2.804.809.728 bytes (2,61 GiB), com 2.305 MiB em
  `/apks` (1.375 arquivos) e ~365 MiB de boot/EFI/apkovl (medido com
  xorriso). A diferença (~216 MiB em `/apks`) é o perfil `standard`
  herdado e pacotes `-lang`. **Incrementos** de DE entram na ISO quase
  1:1 (`.apk` guardado como está), então o erro do incremento é pequeno
  (±10%); tamanhos absolutos de ISO nova levam margem de ±0,15 GiB.
- Conferência cruzada com `apk add --simulate` em root vazio (chroot
  Alpine 3.25): GNOME meta = 653 pacotes/1.074 MiB instalados com base;
  Cinnamon (edge/testing sobre repos 3.25) = 320 pacotes/607 MiB com
  base+Xorg. Bate com o modelo do índice.

## Achado que muda o debate: Cinnamon não existe no Alpine 3.25

- Nos repos estáveis 3.25 (main+community) **não há** `cinnamon`,
  `muffin`, `cjs`, `cinnamon-session` etc. — só `cinnamon-desktop`
  (biblioteca) e `nemo`. O Cinnamon completo vive só no
  **edge/testing** (cinnamon 6.8.4, muffin 6.8.6, cjs 140.3…).
- Boa notícia medida: são só **8 pacotes** do testing; o resto resolve
  nos repos 3.25 e o `apk --simulate` com
  `v3.25/main+community+edge/testing` fecha sem conflito hoje.
- Risco: testing é ramo móvel — uma atualização futura pode passar a
  exigir biblioteca mais nova que a do 3.25 e quebrar a resolução.
  Mitigação: **vendorizar** esses 8 `.apk` no repositório local da ISO
  (como já fazemos com `asap`/wallpapers), congelando as versões
  testadas. O sistema instalado não precisa apontar para edge/testing;
  só receberia atualizações do Cinnamon quando nós republicarmos.
  Alternativa é empacotar o Cinnamon nós mesmos (8+ receitas, musl) —
  trabalho de manutenção permanente, desproporcional agora.
- GNOME, ao contrário, é cidadão de primeira classe no 3.25:
  `gnome` 51.2 + `gdm` 48.0 nos repos estáveis.

## Quanto custa cada ambiente (incremento sobre a ISO atual)

A base já carrega o peso pesado (firmwares ~700 MiB somados,
`linux-lts` 135 MiB, Firefox 99 MiB, Mesa/LLVM, fontes, Qt). Por isso
adicionar DE é barato:

| Ambiente | Pacotes novos | +ISO (download) | +instalado no disco |
|---|---|---|---|
| GNOME curado¹ | +189 | **+170 MiB** | +392 MiB |
| GNOME meta (`gnome`+`gdm`) | +190 | +187 MiB | +444 MiB |
| Cinnamon² (LightDM+Nemo+Xorg) | +104 | **+62 MiB** | +173 MiB |
| **GNOME curado + Cinnamon juntos** | +226 | **+185 MiB** | +436 MiB |

¹ shell/session/GDM/Nautilus/control-center/console/text-editor/Loupe/
file-roller/system-monitor/portal/keyring/bluetooth/settings-daemon/
mutter/temas/gvfs — sem `gnome-user-docs` (21 MiB) nem o meta inteiro.
Maiores itens novos: webkit2gtk-6.0 52 MiB, gnome-backgrounds 39 MiB
(cortável p/ wallpapers próprios), mozjs 16 MiB, gtk4 10 MiB.
² 8 pacotes do edge/testing vendorizados + resto do 3.25.

Download do sistema completo numa netiso (base comum + DE, sem contar
módulos Nix/Flatpak que já baixam no primeiro boot): KDE 1,83 GiB,
GNOME 1,54 GiB, Cinnamon 1,42 GiB. A 50/100/300 Mbps efetivos, o KDE
leva ~5/~2,5/~1 min só de download (fora descompactar/instalar);
GNOME/Cinnamon, proporcionalmente menos. Banda típica residencial BR
(100–500 Mbps anunciados) torna o download o menor dos problemas —
o problema da netiso é **ter** rede funcionando no instalador.

## As cinco opções

### (a) ISO atual offline só KDE — 2,80 GB (2,61 GiB)
- Rede: não exige. Sem rede: experiência completa (é o desenho atual).
- Manutenção/teste: 1 ISO, matriz conhecida. Hospedagem: >2 GiB, não
  cabe num arquivo do GitHub Releases; SourceForge ou partes (Drive).
- Contra: não atende o pedido de escolha de ambiente.

### (b) ISO única offline KDE+GNOME+Cinnamon — ~3,0 GB (2,79 GiB)
- Rede: não exige para nenhum dos três. Sem rede: completa.
- Custo: +185 MiB (+7%) sobre a atual. Um build, um upload, uma matriz
  de teste (3 instalações QEMU + propostas). Usuário baixa 185 MiB
  "a mais" mesmo escolhendo só KDE — troco pequeno pela simplicidade.
- Hospedagem: continua >2 GiB (SourceForge/partes), igual a hoje.
- Riscos: Cinnamon vendorizado do testing (congelado, sem updates até
  republicarmos); instalador precisa esconder sessões/DM dos outros
  DEs (só o escolhido aparece no login — mesmo cuidado já feito com
  Weston/SDDM); módulos KDE-específicos desligados nos outros DEs.

### (c) Netiso pura — instalador mínimo, baixa tudo
- Tamanho: o world de boot atual fecha em 1,21 GiB de `.apk`
  (Firefox+firmwares Wi-Fi+Mesa dominam); ISO estimada **~1,5–1,7 GB**
  como está, ou **~0,7–1,0 GB** enxugando (sem Firefox no instalador
  — exige trocar a UI cage+Firefox por algo menor — e firmwares só
  Wi-Fi/GPU comuns). Referência oficial: Alpine standard 3.25.1 =
  378 MiB, extended = 1,47 GiB, virt = 68 MiB (sem instalador gráfico
  nem firmwares de desktop).
- Rede: **obrigatória** (Ethernet ou Wi-Fi no instalador). Sem rede:
  não instala nada — regressão frente a hoje. Wi-Fi no instalador já
  existe via NetworkManager, mas firmware/driver de cada placa vira
  ponto único de falha; espelho lento/fora do ar = instalação parada
  no meio; reprodutibilidade menor (pacotes do dia, não os testados).
- A favor: cabe no GitHub Releases (<2 GiB) num arquivo só, download
  inicial rápido, sempre pacotes atuais, um build só.
- Tempo: +1,4–1,8 GiB de download durante a instalação (minutos em
  banda boa, dezenas de minutos em banda fraca/rural).

### (d) Híbrida — KDE offline, GNOME/Cinnamon baixados
- ISO ~2,80 GB (igual à atual). KDE sem rede; GNOME exige baixar
  ~170 MiB e Cinnamon ~62 MiB na instalação ou no primeiro boot.
- Economia frente a (b): só os mesmos 185 MiB — **não muda a
  hospedagem** (segue >2 GiB) nem o download de forma relevante, mas
  adiciona todo o caminho de rede/firstboot, estados de falha
  (escolheu GNOME, rede caiu, sistema nasce sem desktop?) e teste
  desse caminho. Complexidade máxima por ganho mínimo: dominada por (b).

### (e) ISOs separadas por ambiente
- Estimadas: KDE 2,80 GB, GNOME ~2,5 GB, Cinnamon ~2,4 GB — **todas**
  >2 GiB, nenhuma cabe no GitHub num arquivo só.
- Usuário baixa só o seu DE (~300–400 MB a menos que a única), mas são
  3 builds, 3 uploads, 3 matrizes de teste, 3 links para manter e o
  usuário precisa decidir o DE **antes** de baixar, sem poder trocar
  de ideia no instalador. Pior manutenção das opções offline.

## Recomendação

**(b) ISO única offline com os três ambientes** (~3,0 GB): o
incremento medido é pequeno (+185 MiB) porque firmware/kernel/
Firefox/Mesa já estão pagos na base; mantém a experiência offline
atual para os três DEs, um artefato só para build/teste/upload e a
escolha acontece no instalador, onde o Wilson pediu. Cinnamon entra
vendorizado do edge/testing (8 pacotes congelados no repo local),
declarado como tal nas notas.

Netiso (c) vale como **segundo artefato futuro**, não substituto: é a
única que resolve hospedagem no GitHub e download rápido, mas troca
robustez offline por dependência de rede no pior momento (instalando).
Híbrida (d) e separadas (e) não se pagam com esses números.

## Perguntas de decisão para o Wilson

1. Cinnamon vendorizado do edge/testing (congelado, atualiza quando
   republicarmos a ISO) é aceitável, ou prefere esperar o Cinnamon
   entrar num Alpine estável / empacotarmos nós mesmos?
2. GNOME curado enxuto (sem docs/backgrounds do meta, wallpapers
   Alpinora) ou meta `gnome` completo do Alpine (+17 MiB)?
3. ISO única ~3,0 GB hospedada onde: SourceForge (link público único)
   ou continuar em partes no Drive por enquanto?
4. Netiso como segundo download no futuro (GitHub, ~1,5 GB) interessa,
   ou foco total na offline?
5. Display managers: SDDM (KDE), GDM (GNOME), LightDM (Cinnamon) —
   ok cada DE com o seu, ou prefere SDDM para todos por consistência?
