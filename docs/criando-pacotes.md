# Criando seu primeiro pacote .apk

É assim que a distro deixa de ser só uma ISO remixada: você empacota seu
software, assina com sua chave e publica num repositório seu.

## 1. Chave de assinatura (uma vez)

```sh
abuild-keygen -a          # gera ~/.abuild/<você>.rsa e .rsa.pub
cp ~/.abuild/*.rsa.pub /etc/apk/keys/
```

A chave pública vai dentro da ISO (via `--hostkeys` no build), para o
sistema confiar nos seus pacotes.

## 2. APKBUILD mínimo

Exemplo para um script seu chamado `ola-mundo`:

```sh
# APKBUILD
pkgname=ola-mundo
pkgver=0.1.0
pkgrel=0
pkgdesc="Script de exemplo da Minha Distro"
url="https://exemplo.com/ola-mundo"
arch="noarch"
license="MIT"
source="ola-mundo"
options="!check"

package() {
	install -Dm755 "$srcdir/ola-mundo" "$pkgdir/usr/bin/ola-mundo"
}
```

## 3. Compilar e indexar

```sh
abuild checksum   # gera os hashes das fontes
abuild -r         # compila e gera o .apk em ~/packages/
```

O `abuild -r` já cria/atualiza o índice `APKINDEX.tar.gz` assinado do seu
repositório local em `~/packages/<arch>/`.

## 4. Usar no build da ISO

Adicione seu repositório ao `scripts/build-iso.sh`:

```sh
--repository /home/build/packages
```

e inclua `ola-mundo` no `apks` do perfil e no `world` do apkovl.

## 5. Publicar para atualizações

Sirva a pasta do repositório por HTTPS (qualquer servidor web estático) e
adicione a URL em `/etc/apk/repositories` no apkovl. A partir daí,
`apk upgrade` nos sistemas instalados recebe suas atualizações — você vira,
de fato, o mantenedor de uma distribuição.
