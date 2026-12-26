# Perfil "desktop": Xfce sobre o perfil custom, com LightDM e login
# automático do usuário live. É o perfil principal da distro.
profile_desktop() {
	profile_custom
	profile_abbrev="desktop"
	title="Ibex Linux Desktop (Xfce)"
	desc="Distribuição desktop baseada em Alpine Linux.
		Ambiente Xfce, LightDM, Firefox e NetworkManager.
		Use setup-alpine para instalar no disco."
	apkovl="genapkovl-desktop.sh"

	# Pacotes incluídos na ISO. Para instalá-los no boot do live,
	# liste-os também em /etc/apk/world no genapkovl-desktop.sh.
	# Os *-openrc são os scripts de serviço do OpenRC de cada pacote.
	apks="$apks
		xorg-server xf86-input-libinput xf86-video-vesa
		mesa-dri-gallium mesa-va-gallium
		eudev eudev-openrc
		dbus dbus-openrc elogind polkit
		xfce4 xfce4-terminal xfce4-whiskermenu-plugin
		lightdm lightdm-openrc lightdm-gtk-greeter
		firefox-esr
		font-dejavu font-noto
		alsa-utils pipewire wireplumber
		networkmanager networkmanager-openrc networkmanager-wifi
		gvfs xdg-user-dirs mousepad
		"
}
