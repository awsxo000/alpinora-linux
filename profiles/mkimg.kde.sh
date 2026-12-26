# Perfil "kde": KDE Plasma 6.8 sobre o perfil custom.
# Lista de pacotes curada por nós (packages/kde-plasma.txt) — sem usar o
# meta-pacote plasma-desktop-meta, para controlarmos cada componente.
profile_kde() {
	profile_custom
	profile_abbrev="kde"
	title="Ibex Linux Desktop (KDE Plasma)"
	desc="Distribuição desktop baseada em Alpine Linux com KDE Plasma.
		SDDM, Dolphin, Konsole, Firefox e NetworkManager.
		Use setup-alpine para instalar no disco."
	apkovl="genapkovl-kde.sh"

	# O live instala os pacotes numa tmpfs que, por padrão, usa só 50%
	# da RAM — pouco para o KDE (~3,6 GiB instalados): a instalação
	# quebrava com "No space left on device" em máquinas de 5 GB.
	# rootflags=size=90% libera a tmpfs até 90% da RAM.
	kernel_cmdline="rootflags=size=90%"

	# Pacotes incluídos na ISO. Para instalá-los no boot do live,
	# liste-os também em /etc/apk/world no genapkovl-kde.sh.
	apks="$apks
		plasma-desktop plasma-workspace kwin kscreen powerdevil
		systemsettings kinfocenter kmenuedit
		sddm sddm-openrc sddm-weston weston-shell-kiosk
		weston-backend-drm sddm-breeze sddm-kcm
		breeze breeze-icons breeze-gtk kde-gtk-config
		kdeplasma-addons ibex-wallpapers
		ocean-sound-theme plasma-welcome
		plasma-nm plasma-pa plasma-disks
		plasma-browser-integration
		networkmanager networkmanager-openrc networkmanager-wifi
		bluez bluez-openrc bluedevil upower udisks2
		polkit polkit-elogind polkit-kde-agent-1
		kwallet kwallet-pam kwalletmanager ksshaskpass pinentry-qt
		xdg-desktop-portal-kde
		xwayland mesa-dri-gallium mesa-va-gallium
		eudev eudev-openrc dbus dbus-openrc elogind
		openrc-settingsd openrc-settingsd-openrc
		pipewire pipewire-pulse wireplumber alsa-utils
		dolphin konsole kitty btop kate ark flameshot gwenview okular kcalc
		kde-cli-tools kio-extras kio-fuse
		firefox-esr
		font-noto font-dejavu font-noto-emoji
		lang musl-locales xdg-user-dirs kbd-bkeymaps
		syslinux grub-efi efibootmgr
		"
}
