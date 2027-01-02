# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit optfeature

MY_PN="${PN%-bin}"
MY_URI="https://github.com/acelot/termtastic/releases/download/v${PV}"

DESCRIPTION="Feature-rich console client for Meshtastic mesh radios (upstream binary)"
HOMEPAGE="https://github.com/acelot/termtastic"
SRC_URI="
	amd64? ( ${MY_URI}/${MY_PN}-x86_64-unknown-linux-gnu.tar.gz -> ${P}-amd64.tar.gz )
	arm64? ( ${MY_URI}/${MY_PN}-aarch64-unknown-linux-gnu.tar.gz -> ${P}-arm64.tar.gz )
"
S="${WORKDIR}"

LICENSE="GPL-3"
# The crates of net-wireless/termtastic, and the bundled libdbus
LICENSE+="
	|| ( AFL-2.1 GPL-2+ )
	Apache-2.0 Apache-2.0-with-LLVM-exceptions BSD-2 BSD Boost-1.0
	CDLA-Permissive-2.0 GPL-3 ISC MIT MPL-2.0 UoI-NCSA Unicode-3.0
	Unicode-DFS-2016 WTFPL-2 ZLIB
"
SLOT="0"
KEYWORDS="-* ~amd64 ~arm64"
RESTRICT="strip test"

RDEPEND="!net-wireless/termtastic"

QA_PREBUILT="usr/bin/${MY_PN}"

src_install() {
	dobin "${MY_PN}"
}

pkg_postinst() {
	optfeature "connecting to radios over Bluetooth" net-wireless/bluez

	elog "To connect to a radio over USB, add yourself to the dialout group."
}
