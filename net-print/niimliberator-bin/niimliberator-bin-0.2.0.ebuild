# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop udev xdg

MY_PN="${PN%-bin}"

DESCRIPTION="Print to the Niimbot B21 Pro label printer from any program (upstream binary)"
HOMEPAGE="https://github.com/techiedesu/NiimLiberator/"
SRC_URI="https://github.com/techiedesu/NiimLiberator/releases/download/v${PV}/NiimLiberator-Linux-x64-${PV}.tar.gz"
S="${WORKDIR}/NiimLiberator-${PV}"

# NiimLiberator itself is MIT, the rest is for the bundled nugets and .NET.
LICENSE="MIT Apache-2.0 BSD Unlicense"
SLOT="0"
KEYWORDS="-* ~amd64"
# A single-file .NET program keeps its assemblies after the end of the ELF
# image, and strip would cut them off.
RESTRICT="strip test"

# The same as for net-print/niimliberator, which explains them.
RDEPEND="
	!net-print/niimliberator
	media-libs/fontconfig
	media-libs/libglvnd[X]
	net-print/cups
	net-print/cups-filters
	sys-auth/polkit
	x11-libs/libICE
	x11-libs/libSM
	x11-libs/libX11
	x11-libs/libXcursor
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXi
	x11-libs/libXrandr
	x11-misc/xdg-utils
"

QA_PREBUILT="opt/${MY_PN}/*"

src_install() {
	exeinto "/opt/${MY_PN}"
	doexe NiimLiberator.Tray
	dosym -r "/opt/${MY_PN}/NiimLiberator.Tray" "/usr/bin/${MY_PN}"

	sed -i -e "s|@PROGRAM@|${MY_PN}|" ${MY_PN}.desktop || die
	domenu ${MY_PN}.desktop
	newicon -s scalable logo.svg ${MY_PN}.svg
	udev_dorules 70-${MY_PN}.rules
}

pkg_postinst() {
	xdg_pkg_postinst
	udev_reload

	if [[ -z ${REPLACING_VERSIONS} ]]; then
		elog "Start NiimLiberator and press \"Add the printer\". CUPS must be running."
		elog "Plug the printer in again if it was connected during the installation."
	fi
}

pkg_postrm() {
	xdg_pkg_postrm
	udev_reload

	if [[ -z ${REPLACED_BY_VERSION} ]]; then
		elog "The printer stays in CUPS. To remove it: lpadmin -x Niimbot_B21_Pro"
	fi
}
