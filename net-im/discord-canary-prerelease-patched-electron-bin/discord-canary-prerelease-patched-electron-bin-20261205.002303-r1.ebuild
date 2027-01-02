# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

PYTHON_COMPAT=(python3_{11..15})
inherit desktop linux-info optfeature python-single-r1 xdg

# The release bundles only a signed bootstrap. Discord and the patched
# Electron runtime are verified and downloaded into the user's profile on launch.
MY_TAG="v${PV/./}.0.0-canary.c5d83849b2f14363"

DESCRIPTION="Discord Canary with patched Electron and improved Linux media support"
HOMEPAGE="https://github.com/discord-patched-electron/discord-patched-electron"
SRC_URI="https://github.com/discord-patched-electron/discord-patched-electron/releases/download/${MY_TAG}/${PN}-linux-x86_64.tar.gz -> ${P}.tar.gz"
S="${WORKDIR}/${PN}"

LICENSE="MIT"
SLOT="0"
KEYWORDS="-* ~amd64"
IUSE="appindicator"
REQUIRED_USE="${PYTHON_REQUIRED_USE}"
RESTRICT="bindist mirror test"

# The archive is a Python bootstrap; the Electron/Discord ELF payload is fetched
# at runtime. These cover its bootstrap, desktop, audio and Chromium libraries.
RDEPEND="
	${PYTHON_DEPS}
	>=app-accessibility/at-spi2-core-2.46.0:2
	app-arch/brotli
	app-crypt/gnupg
	app-crypt/libsecret
	app-misc/ca-certificates
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	dev-libs/nss
	dev-libs/wayland
	media-libs/alsa-lib
	media-libs/fontconfig
	media-libs/libglvnd
	media-libs/libpulse
	media-libs/mesa[gbm(+)]
	media-video/pipewire
	net-print/cups
	sys-apps/dbus
	sys-apps/xdg-desktop-portal
	virtual/libudev
	x11-libs/cairo
	x11-libs/gdk-pixbuf:2
	x11-libs/gtk+:3
	x11-libs/libX11
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXrandr
	x11-libs/libxcb
	x11-libs/libxkbcommon
	x11-libs/pango
	appindicator? ( dev-libs/libdbusmenu )
"

DESTDIR="/opt/${PN}"

CONFIG_CHECK="~USER_NS"

pkg_setup() {
	python-single-r1_pkg_setup
	linux-info_pkg_setup
}

src_install() {
	# Keep the upstream bootstrap and its checksums unchanged. A distinct menu
	# entry and icon let this package coexist with stock Canary, but the two
	# clients must never use their shared profile at the same time.
	sed -e 's/^Name=Discord Canary$/Name=Discord Canary (Patched Electron)/' \
		-e "s/^Icon=discord-canary$/Icon=${PN}/" \
		"${S}/discord-canary.desktop" >"${T}/${PN}.desktop" || die
	domenu "${T}/${PN}.desktop"
	newicon -s 256 "${S}/discord.png" "${PN}.png"

	dodir /opt
	mv "${S}" "${ED}${DESTDIR}" || die
	dosym -r "${DESTDIR}/launch.sh" "/usr/bin/${PN}"
}

pkg_postinst() {
	xdg_pkg_postinst

	elog "First launch downloads verified Discord and Electron builds into the"
	elog "user profile. This package does not install the full application."
	elog "Stock Canary shares ~/.config/discordcanary with this client: close it"
	elog "before launching the patched client. Neither profile is removed on unmerge."
	elog "The downloaded runtime requires x86-64-v3 (AVX2) and glibc >= 2.38."

	optfeature "progress dialog during the download" gnome-extra/zenity
	optfeature "Wayland screen sharing" kde-plasma/xdg-desktop-portal-kde
	optfeature "a PipeWire session manager" media-video/wireplumber
	optfeature "secure credential storage" virtual/secret-service
}
