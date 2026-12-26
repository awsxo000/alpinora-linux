# Perfil "netiso": instalador gráfico mínimo que BAIXA o sistema
# durante a instalação (KDE Plasma ou GNOME, à escolha no
# instalador). Desenho e números: docs/netiso.md e
# docs/estudo-formato-iso-ambientes.md.
#
# Diferença essencial para o perfil "installer" (offline): aqui NÃO
# chamamos profile_kde — a lista "apks" NÃO acumula o repositório
# offline do sistema. Só entra na ISO o ambiente de boot do
# instalador (cage + Firefox + ASAP + NetworkManager + firmwares de
# rede + ferramentas de disco/boot), que é também o world do
# genapkovl-netiso.sh. O sistema de destino vem dos repositórios
# oficiais da série estável atual (main+community) na hora da instalação; por isso a
# rede é obrigatória e o instalador bloqueia sem ela.
#
# Pacotes próprios NÃO vão em "apks": o
# meta-pacote ibex-desktop depende do KDE inteiro e o
# mkimage fecharia o grafo, trazendo o sistema todo de volta para a
# ISO. Eles vão num repositório local pequeno embutido no apkovl
# (/usr/share/ibex/netiso-repo, montado por scripts/build-iso.sh
# a partir de repo/), que o backend
# adiciona como repositório ao instalar no disco de destino.
#
# Tamanho estimado (índice da série estável usada na rodada de 24/12/2026): fechamento dos apks
# abaixo ~649 MiB de .apk (274 pacotes, já com kernel e firmwares de
# Wi-Fi); ISO total ~1,0–1,15 GiB com boot/EFI/modloop e o repo
# embutido (~11 MiB) — cabe num arquivo do GitHub Releases (<2 GiB),
# ao contrário da ISO offline (~2,8 GB).
profile_netiso() {
	profile_custom
	profile_abbrev="netiso"
	title="Ibex Linux — Instalador (netiso)"
	desc="Instalador gráfico do Ibex Linux (base Alpine Linux).
		Boota direto no Ibex Installer, sem desktop live, e
		baixa o sistema (KDE Plasma ou GNOME)
		durante a instalação. Exige conexão de rede."
	apkovl="genapkovl-netiso.sh"

	# Mesmo teto de tmpfs do perfil installer (world ~1,1 GiB
	# instalados, dominado por Firefox/Mesa/firmwares).
	kernel_cmdline="rootflags=size=80%"

	# Só o ambiente de boot do instalador + ferramentas. Espelho
	# documentado em packages/netiso.txt; o subconjunto instalado
	# no boot é o world do genapkovl-netiso.sh. "asap" vem do
	# repositório local (make asap-package).
	apks="$apks
		asap
		alpine-base openrc busybox-openrc linux-lts linux-firmware-none
		mkinitfs alpine-keys ca-certificates curl
		grub grub-bios grub-efi efibootmgr syslinux sfdisk
		cage seatd seatd-openrc xkeyboard-config
		sgdisk lsblk findmnt blkid parted
		wpa_supplicant wpa_supplicant-openrc
		networkmanager networkmanager-openrc networkmanager-wifi
		networkmanager-cli
		linux-firmware-intel linux-firmware-brcm
		linux-firmware-ath10k linux-firmware-ath11k
		linux-firmware-ath12k linux-firmware-rtw88
		linux-firmware-rtw89 linux-firmware-mediatek
		linux-firmware-qca linux-firmware-rtlwifi
		linux-firmware-realtek linux-firmware-amdgpu
		linux-firmware-rtl_nic
		eudev eudev-openrc dbus dbus-openrc
		mesa-dri-gallium firefox-esr font-noto
		lang musl-locales tzdata chrony doas
		cryptsetup e2fsprogs e2fsprogs-extra dosfstools
		xfsprogs btrfs-progs f2fs-tools
		util-linux util-linux-misc bash coreutils
		shadow findutils grep sed tar xz
		kbd-bkeymaps
		"
}
