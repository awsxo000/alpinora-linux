# Controle de pacotes e correções

Como mantemos a distro sob nosso controle, em vez de aceitar tudo que vem
do upstream. São três níveis, do mais simples ao mais profundo:

## Nível 1 — Lista curada (ativo desde a v0.1)

Cada pacote que entra na ISO está listado explicitamente em
`packages/kde-plasma.txt` e `packages/base.txt`, espelhado no perfil
(`profiles/mkimg.kde.sh`) e no `world` do overlay. Não usamos
meta-pacotes do Alpine (como `plasma-desktop-meta`): quem decide o que
entra — e o que fica de fora, com o motivo registrado no arquivo — somos nós.

Para adicionar/remover um pacote: edite os três lugares e rode o build.
O `apk` resolve as dependências; a lista é o conjunto de pacotes "de topo"
que queremos garantir.

## Nível 2 — Meta-pacote próprio (pronto para ativar)

`packages-src/minha-distro-desktop/APKBUILD` é um pacote nosso, versionado,
que depende da lista curada. Quando ele estiver publicado no nosso
repositório (nível 3), o `world` do sistema passa a conter só
`minha-distro-desktop`, e atualizar a distro vira publicar uma nova versão
desse pacote: `apk upgrade` nos sistemas instalados acompanha.

## Nível 3 — Repositório próprio com correções

Quando um pacote do Alpine tem um problema (bug, padrão ruim, tradução
faltando, patch que precisamos), corrigimos nós mesmos:

1. Copie o `APKBUILD` do pacote de `aports/main/<pkg>` ou
   `aports/community/<pkg>` para `packages-src/<pkg>/`.
2. Aplique a correção: um arquivo `.patch` ao lado do `APKBUILD`, incluído
   em `source=`, ou ajuste de opções de compilação.
3. Suba o `pkgrel` (ex.: `r0` → `r1`). É isso que faz o `apk` preferir a
   nossa versão sobre a do Alpine com a mesma versão upstream.
4. Registre a correção em `docs/correcoes.md` (pacote, problema, patch,
   link do bug upstream se houver).
5. Compile e publique no repositório local:

   ```sh
   sh scripts/build-local-repo.sh
   ```

6. O build da ISO detecta `repo/` e coloca nosso repositório **antes**
   dos oficiais, então a ISO já nasce com a versão corrigida. Sistemas
   instalados recebem a correção com `apk upgrade` depois que o
   repositório estiver publicado por HTTPS e listado em
   `/etc/apk/repositories` (o overlay já pode incluí-lo).

Regras que seguimos:

- Correção mínima e documentada; nada de fork silencioso de pacote.
- Se o upstream corrigir, removemos nosso patch e voltamos ao pacote oficial.
- Nossa chave de assinatura (`abuild-keygen`) assina o repositório; a
  chave pública vai na ISO via `--hostkeys`. Guarde backup da chave privada.
- Versões: seguimos a branch estável do Alpine (hoje 3.25). Não misturamos
  pacotes do `edge` na ISO estável sem registrar o motivo aqui.

## Publicando o repositório

Sirva a pasta `repo/` por HTTPS (qualquer hospedagem estática) mantendo a
estrutura `repo/<arch>/APKINDEX.tar.gz`. Depois adicione a URL em
`/etc/apk/repositories` no overlay (`genapkovl-kde.sh`) e gere uma nova ISO.
