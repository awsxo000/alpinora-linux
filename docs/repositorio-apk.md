# Repositório APK próprio (HTTPS) — plano e ponto de configuração

Estado em 25/12/2026: **não existe** infraestrutura nem URL pública
para o repositório próprio. Nada aqui inventa domínio: as variáveis
abaixo nascem vazias em `config.env` e, vazias, o comportamento é
exatamente o de hoje (sistema instalado só com os repositórios
oficiais da série estável atual do Alpine; pacotes próprios chegam pela netiso).

## O que vai no repositório

Os três pacotes nossos, hoje só no `repo/` local de build e no
repo embutido da netiso:

- `asap` (instalador/assistente)
- `ibex-wallpapers`
- `ibex-desktop` (meta-pacote KDE — publicar versão nova dele é o
  canal de atualização do conjunto de pacotes via `apk upgrade`)

Layout publicado (o que o `apk` espera):

```
<IBEX_REPO_URL>/x86_64/APKINDEX.tar.gz   (assinado)
<IBEX_REPO_URL>/x86_64/*.apk
<IBEX_REPO_URL>/noarch/*.apk             (ibex-wallpapers, ibex-desktop)
<IBEX_REPO_URL>/<chave>.rsa.pub          (conferência manual)
```

## Configuração (quando o Wilson escolher host/URL)

Em `config.env` (ou no ambiente do build):

```sh
IBEX_REPO_URL="https://<host>/ibex/<serie-estavel>"          # sem barra final
IBEX_REPO_KEY_FILE="/caminho/chave-publica.rsa.pub"
IBEX_REPO_PUBLISH_TARGET="usuario@host:/srv/www/ibex/<serie-estavel>"
```

Efeitos, só quando `IBEX_REPO_URL` **e** `IBEX_REPO_KEY_FILE`
estão definidos:

1. `make desktop-package` embute no `ibex-desktop`:
   `/usr/share/ibex/repo.env` (a URL) e a chave pública em
   `/usr/share/ibex/keys/`. URL não-HTTPS ou chave ausente =
   erro de build, não pacote silenciosamente errado.
2. O `ibex-desktop.post-install` (roda na instalação e a cada
   upgrade do meta-pacote, idempotente) copia a chave para
   `/etc/apk/keys/` e adiciona a URL em `/etc/apk/repositories`
   do sistema instalado, uma única vez.
3. `sh scripts/publish-repo.sh` publica `repo/` via rsync
   (dry-run por padrão; `IBEX_REPO_PUBLISH_CONFIRM=1` publica,
   `IBEX_REPO_PUBLISH_DELETE=1` também apaga órfãos no destino).

Limite conhecido: o mecanismo acima cobre o KDE (via
`ibex-desktop`). No GNOME não há meta-pacote equivalente; para o
repositório valer nos dois ambientes, o instalador (backend)
precisa aplicar a mesma regra ao escrever o
`/etc/apk/repositories` do sistema instalado quando a URL estiver
configurada — item para a frente do backend, registrado aqui para
não se perder.

## Chaves e assinatura

- O índice e os `.apk` já saem assinados pelo fluxo atual
  (`abuild`/`abuild-sign`, chave do `PACKAGER` em `config.env`).
- Para publicação de verdade, gerar uma chave **dedicada do
  projeto** (não a de um build avulso), guardar a privada fora do
  repositório e da máquina de publicação, e tratar a pública como
  parte da identidade da distro: trocar a chave depois exige
  redistribuir a nova pública para todos os sistemas instalados
  (via pacote assinado com a antiga, enquanto ela valer).
- A chave privada nunca vai para o host web; o host só serve
  arquivos estáticos por HTTPS.

## Decisões pendentes do Wilson

1. Host/URL (domínio próprio? subdomínio do site? GitHub Pages/
   Releases como quebra-galho? — Releases serve arquivo, não
   árvore de diretório com índice, então não serve direto).
2. Identidade/chave de assinatura do projeto.
3. Se o GNOME ganha meta-pacote próprio ou se o backend aplica a
   regra do repositório na instalação (recomendado: backend,
   vale para os dois ambientes e para a primeira instalação).
