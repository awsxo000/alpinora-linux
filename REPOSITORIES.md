# Organização dos repositórios

A organização oficial do projeto é:

- `awsxo000/ibex-linux`: distribuição Ibex — perfis Alpine, pacotes, scripts de build da ISO e documentação da distro.
- `awsxo000/ibex-installer`: instalador Ibex — frontend, backend, módulos, testes e documentação do instalador.
- `awsxo000/ibex-site`: site público — HTML, CSS, JavaScript e assets do site.

O instalador é consumido pela distro no build, mas possui ciclo de desenvolvimento próprio. Artefatos gerados, ISOs, caches, binários e repositórios locais não devem ser versionados.
