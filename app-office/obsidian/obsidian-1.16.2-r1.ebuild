# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

CHROMIUM_LANGS="
	af am ar bg bn ca cs da de el en-GB en-US es es-419 et fa fi fil fr gu he hi
	hr hu id it ja kn ko lt lv ml mr ms nb nl pl pt-BR pt-PT ro ru sk sl sr sv
	sw ta te th tr uk ur vi zh-CN zh-TW
"
inherit chromium-2 desktop linux-info optfeature pax-utils unpacker xdg

DESCRIPTION="Knowledge base on top of a local folder of plain text Markdown files"
HOMEPAGE="https://obsidian.md/"
# The .deb carries the same tree as the tarball plus the icons, the .desktop
# file and the MIME types. Upstream builds it for amd64 only; the arm64 tarball
# is no substitute, because its btime and get-fonts modules are x86-64 binaries.
SRC_URI="https://github.com/obsidianmd/obsidian-releases/releases/download/v${PV}/${PN}_${PV}_amd64.deb"
S="${WORKDIR}"

LICENSE="Obsidian-EULA"
SLOT="0"
KEYWORDS="-* ~amd64"
IUSE="appindicator +pulseaudio"
RESTRICT="bindist mirror strip test"

# NEEDED entries of the shipped ELFs and the libraries Electron dlopens.
RDEPEND="
	>=app-accessibility/at-spi2-core-2.46.0:2
	app-crypt/libsecret[crypt]
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/nspr
	dev-libs/nss
	media-libs/alsa-lib
	media-libs/fontconfig
	media-libs/libglvnd
	media-libs/mesa[gbm(+)]
	net-print/cups
	sys-apps/dbus
	virtual/libudev
	x11-libs/cairo
	x11-libs/gdk-pixbuf:2
	x11-libs/gtk+:3
	x11-libs/libX11
	x11-libs/libXcomposite
	x11-libs/libXcursor
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXrandr
	x11-libs/libnotify
	x11-libs/libxcb
	x11-libs/libxkbcommon
	x11-libs/pango
	x11-misc/xdg-utils
	appindicator? ( dev-libs/libdbusmenu )
	pulseaudio? ( media-libs/libpulse )
"

# Upstream's own prefix, which the .desktop file refers to.
DESTDIR="/opt/Obsidian"

QA_PREBUILT="opt/Obsidian/*"

CONFIG_CHECK="~USER_NS"

src_prepare() {
	default

	pushd "opt/Obsidian/locales" >/dev/null || die
	chromium_remove_language_paks
	popd >/dev/null || die
}

src_configure() {
	default
	chromium_suid_sandbox_check_kernel_config
}

src_install() {
	dodir /opt
	mv opt/Obsidian "${ED}/opt/" || die

	# The Chromium sandbox helper only works setuid, see
	# https://github.com/electron/electron/issues/17972
	fowners root:root "${DESTDIR}/chrome-sandbox"
	fperms 4755 "${DESTDIR}/chrome-sandbox"

	# V8 writes and then executes its own JIT pages.
	pax-mark m "${ED}${DESTDIR}/obsidian"

	dosym -r "${DESTDIR}/obsidian" /usr/bin/obsidian
	dosym -r "${DESTDIR}/obsidian-cli" /usr/bin/obsidian-cli

	domenu usr/share/applications/md.obsidian.Obsidian.desktop
	insinto /usr/share/icons
	doins -r usr/share/icons/hicolor
	insinto /usr/share/mime/packages
	doins usr/share/mime/packages/obsidian.xml
}

pkg_postinst() {
	xdg_pkg_postinst

	optfeature "storing credentials in a keyring" virtual/secret-service
}
