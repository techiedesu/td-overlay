# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop linux-info systemd unpacker xdg

MY_URI="https://github.com/netbirdio/netbird/releases/download/v${PV}"

DESCRIPTION="Client of NetBird, a WireGuard-based mesh VPN (upstream binaries)"
HOMEPAGE="https://netbird.io/ https://github.com/netbirdio/netbird"
SRC_URI="
	amd64? (
		${MY_URI}/netbird_${PV}_linux_amd64.deb
		gui? ( ${MY_URI}/netbird-ui_${PV}_linux_amd64.deb )
	)
	arm64? (
		${MY_URI}/netbird_${PV}_linux_arm64.deb
		gui? ( ${MY_URI}/netbird-ui_${PV}_linux_arm64.deb )
	)
"
S="${WORKDIR}"

# The same code as in net-vpn/netbird.
LICENSE="BSD"
LICENSE+=" Apache-2.0 BSD BSD-2 CC0-1.0 ISC MIT MPL-2.0 ZLIB"
LICENSE+=" gui? ( 0BSD BSD ISC MIT OFL-1.1 )"
SLOT="0"
KEYWORDS="-* ~amd64 ~arm64"
IUSE="gui"
RESTRICT="strip test"

RDEPEND="
	!net-vpn/netbird
	gui? (
		dev-libs/glib:2
		gui-libs/gtk:4[X]
		net-libs/libsoup:3.0
		net-libs/webkit-gtk:6
		sys-auth/polkit
		x11-libs/cairo
		x11-libs/libX11
		x11-misc/xdg-utils
	)
"

QA_PREBUILT="usr/bin/*"

# WireGuard falls back to userspace, which needs TUN.
CONFIG_CHECK="~TUN ~WIREGUARD"

src_install() {
	dobin usr/bin/netbird
	# The .deb lets "netbird service install" write the unit. This one is
	# upstream's template, with the socket where the clients look for it.
	systemd_dounit "${FILESDIR}/netbird.service"

	if use gui; then
		dobin usr/bin/netbird-ui
		domenu usr/share/applications/org.wails.netbird.desktop
		doicon usr/share/pixmaps/netbird.png
		insinto /usr/share/polkit-1/actions
		doins usr/share/polkit-1/actions/io.netbird.settings.policy
	fi
}

pkg_postinst() {
	xdg_pkg_postinst

	elog "Start the daemon, then connect:"
	elog "  systemctl enable --now netbird.service"
	elog "  netbird up"

	if [[ -e ${EROOT}/etc/systemd/system/netbird.service ]]; then
		ewarn "/etc/systemd/system/netbird.service, left by 'netbird service install'"
		ewarn "or by the install script, overrides the unit of this package."
	fi
}
