# Idiomas e teclados: como o Agama resolve e o que a Alpinora pode oferecer

Pesquisa de 23/12/2026, a pedido de Wilson: ter a mesma quantidade de
idiomas do sistema instalado e de layouts de teclado que o Agama.

## Como o Agama faz (fontes oficiais + código)

O Agama **não mantém listas próprias**. Ele lê os dados do sistema onde
roda (código em `rust/agama-l10n/src/model/` e
`rust/agama-locale-data/src/lib.rs` do repositório oficial):

- **Idiomas/locales do sistema**: lista vem de `localectl list-locales`
  (systemd-localed), ou de um arquivo `/etc/agama.d/locales` se o
  produto quiser restringir. Os nomes traduzidos de idioma e território
  vêm dos dados do **langtable** (`/usr/share/langtable/data/languages.xml.gz`
  e `territories.xml.gz`). Ou seja: a quantidade oferecida é a
  quantidade de locales que o produto (openSUSE/SLES, glibc) gera —
  centenas de locales `ll_CC.UTF-8`. A documentação oficial confirma:
  o campo `language` "corresponde ao locale do sistema" e a lista se
  obtém com `localectl list-locales`
  (https://agama-project.github.io/docs/user/reference/profile/localization).
- **Teclados**: ids vêm de `localectl list-keymaps`; as descrições vêm
  do **X Keyboard Configuration Database**
  (`/usr/share/X11/xkb/rules/base.xml`, pacote xkeyboard-config),
  incluindo variantes no formato `layout(variante)`. Só entram os
  keymaps que o localectl conhece **e** que têm descrição no xkb.
- **Idioma do instalador × idioma do sistema**: são configurações
  separadas no Agama. O idioma/teclado da interface fica na barra
  superior e afeta só o instalador; idioma, teclado e fuso do produto
  ficam na seção de localização e podem ser diferentes. A documentação
  da SUSE diz o mesmo para Language/Keyboard/Time Zone
  (https://documentation.suse.com/sles/16.0/html/SLES-x86-64-agama-based-installation/index.html).
  Na Alpinora decidimos o atalho: escolher o idioma nas boas-vindas já
  define o idioma do sistema, e a seção Idioma e região permite trocar
  depois — mais simples para o nosso público, mesma lógica por baixo.
- **Sugestões idioma → teclado/fuso**: o langtable existe justamente
  para "adivinhar padrões razoáveis de locale, layout de teclado,
  território e idioma" a partir de parte da informação; cada idioma
  carrega territórios, locales e fontes de console ranqueados. O Agama
  usa esses dados para nomes e padrões; o fuso padrão vem da rede
  (geolocalização), segundo a documentação da SUSE.
- A interface usa **campos pesquisáveis** com filtro que ignora acentos
  (release do Agama 24), porque são dezenas/centenas de valores.

### Números de referência (medidos nas fontes de dados)

- Locales glibc (`/usr/share/i18n/locales`, mesma base que alimenta o
  `localectl list-locales` num sistema SUSE com glibc-locale):
  **347 locales** `ll_CC` (com variantes `@...`).
- xkeyboard-config (`base.xml`): **99 layouts + 491 variantes = 590
  opções** de teclado. O Agama oferece a interseção disso com os
  keymaps do localectl, então o número exato na ISO dele é um pouco
  menor que 590, mas da mesma ordem de grandeza.

## O equivalente no Alpine (honesto sobre limites)

- **Teclado: paridade total é fácil.** O `xkeyboard-config` já está na
  nossa ISO instaladora (`packages/installer.txt`,
  `profiles/mkimg.installer.sh`) e o `kbd-bkeymaps` cobre o console.
  Os mesmos 590 layouts/variantes do xkb estão disponíveis para
  KDE/Wayland sem custo novo relevante (o `base.xml` tem ~248 KiB).
  Na implementação, a lista deve ser **lida do `base.xml` instalado**,
  como o Agama faz, não embutida à mão.
- **Idioma do sistema: paridade de lista, não de profundidade.** O
  Alpine usa **musl**, que "não implementa a maioria dos recursos de
  locale que a glibc implementa" (wiki do Alpine:
  https://wiki.alpinelinux.org/wiki/Locale). O pacote `musl-locales`
  (já nas nossas listas) traz um **conjunto limitado** de locales —
  cerca de 15–20 (pt_BR, pt_PT, en_US, en_GB, es_ES, fr_FR, de_DE,
  de_CH, it_IT, nl_NL, ru_RU, sv_SE, nb_NO, fi_FI, cs_CZ, sr_RS...) —
  com traduções de mensagens da libc em graus variados de completude.
  Não existe `locale-gen` para gerar os 347.
- O que salva a experiência: **as traduções dos aplicativos** (KDE,
  Qt, GTK) vêm dos pacotes `-lang` de cada programa, puxados pelo
  metapacote `lang` do Alpine, e cobrem muito mais idiomas que o
  musl-locales. Na prática, escolher `fr_FR` na Alpinora deixa o KDE
  e os apps em francês mesmo sem locale glibc; o que fica limitado é
  formato de data/número/moeda de programas que dependem da libc e
  mensagens de console. Fontes para escritas não-latinas já vêm do
  módulo de Fontes (Noto CJK/Emoji/Extra).
- Custo de tamanho: oferecer a lista completa custa quase nada (texto);
  o custo real é tradução de pacotes. Instalar **todos** os `-lang` de
  todos os pacotes inflaria a ISO; o caminho certo é instalar os
  `-lang` do idioma escolhido durante a instalação (com rede, ou no
  primeiro boot, como já fazemos com Nix/Flatpak), mantendo pt/en/es
  sempre presentes.

## Recomendação prática para a Alpinora

1. **Protótipo (feito)**: listas com a cobertura do Agama — 347
   idiomas/locales e 590 layouts/variantes de teclado, com busca nos
   seletores e no menu de teclado do rodapé.
2. **Implementação**: backend lê as listas dos dados instalados
   (xkeyboard-config para teclados; lista de locales gerada a partir
   dos dados do langtable/glibc como referência de nomes, sem depender
   de systemd/localectl, que não existe no Alpine/OpenRC).
3. Ao instalar, aplicar: `LANG`/locale do idioma escolhido,
   `musl-locales` quando houver, pacotes `-lang` do idioma (online ou
   primeiro boot), layout xkb no KDE/SDDM e keymap de console
   correspondente via `kbd-bkeymaps`.
4. Comunicar com honestidade na interface/documentação: todos os
   idiomas da lista são selecionáveis e o desktop/apps traduzem; em
   idiomas fora do conjunto do musl-locales, formatos regionais de
   programas de console podem ficar no padrão.

## Fontes

- Agama, referência de perfil/localização:
  https://agama-project.github.io/docs/user/reference/profile/localization
- Agama, processo de instalação interativa:
  https://agama-project.github.io/docs/overview/webui
- Agama 24 (campos pesquisáveis de localização):
  https://agama-project.github.io/blog/2026/09/11/agama-24
- Código do Agama (`agama-l10n`, `agama-locale-data`): repositório
  oficial agama-project/agama no GitHub, lido em 23/12/2026.
- SUSE, instalação manual com Agama (idioma/teclado/fuso do produto ×
  instalador): https://documentation.suse.com/sles/16.0/html/SLES-x86-64-agama-based-installation/index.html
- Alpine, Locale (musl e musl-locales):
  https://wiki.alpinelinux.org/wiki/Locale
- langtable (dados de idiomas/teclados/territórios):
  https://packages.fedoraproject.org/pkgs/langtable/python3-langtable/fedora-rawhide.html
