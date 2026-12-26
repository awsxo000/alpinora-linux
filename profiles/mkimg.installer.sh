# Perfil "installer": ISO instaladora direta, SEM live KDE.
# Decisão e contexto: docs/instalador-direto.md (22/12/2026).
#
# Como funciona:
# - profile_installer chama profile_kde (que chama profile_custom):
#   a lista "apks" ACUMULA, então todos os pacotes do KDE e da base
#   continuam na ISO como repositório offline (/apks), para serem
#   instalados direto no disco de destino, sem passar pela RAM.
#   Não duplicamos a lista do KDE aqui: a fonte é mkimg.kde.sh +
#   packages/kde-plasma.txt; ao mudar lá, este perfil herda.
# - O que boota é só o ambiente do instalador: quem decide isso é o
#   /etc/apk/world do genapkovl-installer.sh (cage + firefox-esr +
#   asap + NetworkManager), NÃO a lista apks. Plasma/SDDM/Dolphin
#   estão na ISO, mas fora do world: não são instalados no boot.
# - Acrescentamos em apks apenas: (a) o ambiente do instalador,
#   (b) os extras que os módulos do ASAP instalam no sistema de
#   destino (conferidos nos manifestos modules/*.toml do ASAP em
#   22/12/2026 — se um módulo ganhar pacote novo, adicione aqui e
#   em packages/installer.txt), e (c) o pacote "asap", que vem do
#   repositório local (make asap-package), não dos repos oficiais.
#   O mesmo vale para ibex-wallpapers (wallpapers/identidade
#   do Ibex Linux, herdado da lista do KDE): make wallpapers-package.
#
# RAM: o world do instalador soma ~970 MiB instalados (medido pelo
# índice APKINDEX da série estável atual do Alpine: firefox-esr ~266 MiB, llvm/mesa
# ~225 MiB, firmwares Wi-Fi ~240 MiB, resto ~240 MiB), contra
# ~2,9 GiB do live KDE. Com kernel/initramfs e o Firefox rodando,
# o alvo realista é 2 GB de RAM; 1 GB não fecha com Firefox+Mesa+
# firmware (ver README). rootflags=size=80% só eleva o TETO da
# tmpfs (padrão 50% = 1 GiB em máquina de 2 GB, pouco para os
# ~970 MiB do world + cache do apk); o uso real é o que for
# instalado, não os 80%.
profile_installer() {
	profile_kde
	profile_abbrev="installer"
	title="Ibex Linux — Instalador"
	desc="Instalador gráfico do Ibex Linux (base Alpine Linux).
		Boota direto no Ibex Installer em modo instalador, sem
		desktop live. O KDE Plasma é instalado no disco a partir
		dos pacotes incluídos nesta ISO."
	apkovl="genapkovl-installer.sh"

	# Substitui o rootflags=size=90% do perfil kde (ver nota de RAM
	# acima). Sem outros parâmetros: console e módulos são os do
	# profile_standard.
	kernel_cmdline="rootflags=size=80%"

	apks="$apks
		asap
		alpine-base openrc busybox-openrc linux-lts linux-firmware mkinitfs
		grub grub-bios sfdisk
		cage seatd seatd-openrc xkeyboard-config
		sgdisk lsblk findmnt blkid
		wpa_supplicant wpa_supplicant-openrc
		linux-firmware-intel linux-firmware-brcm
		linux-firmware-ath10k linux-firmware-ath11k
		linux-firmware-ath12k linux-firmware-rtw88
		linux-firmware-rtw89 linux-firmware-mediatek
		linux-firmware-qca linux-firmware-rtlwifi
		linux-firmware-realtek linux-firmware-amdgpu
		linux-firmware-rtl_nic
		polkit-common polkit-openrc
		pipewire-openrc wireplumber-openrc pipewire-pulse-openrc
		pipewire-alsa pipewire-jack pavucontrol-qt
		util-linux-misc kmod elogind-openrc e2fsprogs-extra
		flatpak flatpak-kcm flatpak-polkit
		fontconfig font-liberation font-noto-cjk font-noto-extra
		font-inter font-jetbrains-mono
		plasma-activities ksystemstats aha pciutils vulkan-tools
		wayland-utils xdpyinfo lscpu usbutils mesa-utils opencl
		lm-sensors fwupd fwupd-openrc plasma-firewall ufw ufw-openrc
		cups cups-client cups-filters cups-openrc
		avahi avahi-openrc
		orca speech-dispatcher espeak-ng at-spi2-core
		py3-speech-dispatcher
		signond signon-plugin-oauth2 signon-ui
		kaccounts-integration kaccounts-providers
		busybox-openrc udev-init-scripts-openrc
		networkmanager-cli cryptsetup
		xfsprogs btrfs-progs f2fs-tools
		shadow findutils grep sed tar xz
		kbd-bkeymaps intel-ucode
		"
}
