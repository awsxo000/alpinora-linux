# Perfil "custom": ISO live/instalável mínima, pensada para servidor e uso geral.
# Este arquivo é copiado para aports/scripts/ durante o build.
profile_custom() {
	profile_standard
	# O profile_base do aports inclui network-extras, que puxa o
	# pacote vlan; o vlan conflita com o ifupdown-ng que o openrc
	# atual exige, e o apk recusa selecionar os dois (erro real no
	# build de 22/12/2026). Não usamos network-extras (rede é
	# NetworkManager/dhcpcd), então ele sai da lista herdada.
	apks=$(for _p in $apks; do
		[ "$_p" = "network-extras" ] || printf '%s ' "$_p"
	done)
	profile_abbrev="custom"
	title="Alpinora (custom)"
	desc="Distribuição baseada em Alpine Linux.
		ISO live com ferramentas essenciais, SSH e rede via DHCP.
		Use setup-alpine para instalar no disco."
	arch="x86_64 aarch64"
	hostname="minha-distro"
	apkovl="genapkovl-custom.sh"

	# Pacotes incluídos na ISO (ficam disponíveis em /apks no boot).
	# Para instalá-los automaticamente no sistema live, liste-os também
	# em /etc/apk/world dentro de genapkovl-custom.sh.
	apks="$apks
		bash bash-completion coreutils util-linux
		curl wget git vim nano htop tmux
		openssh chrony doas
		e2fsprogs dosfstools parted
		ca-certificates tzdata
		"
}
