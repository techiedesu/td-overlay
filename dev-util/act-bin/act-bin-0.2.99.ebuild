# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

MY_URI="https://github.com/nektos/act/releases/download/v${PV}"

DESCRIPTION="Run your GitHub Actions locally (upstream binary)"
HOMEPAGE="https://nektosact.com/ https://github.com/nektos/act"
SRC_URI="
	amd64? ( ${MY_URI}/act_Linux_x86_64.tar.gz -> ${P}-amd64.tar.gz )
	arm64? ( ${MY_URI}/act_Linux_arm64.tar.gz -> ${P}-arm64.tar.gz )
"
S="${WORKDIR}"

LICENSE="MIT"
# Statically linked Go modules
LICENSE+=" Apache-2.0 BSD BSD-2 ISC MPL-2.0"
SLOT="0"
KEYWORDS="-* ~amd64 ~arm64"
RESTRICT="strip test"

RDEPEND="!dev-util/act"

QA_PREBUILT="usr/bin/act"

src_install() {
	dobin act
	einstalldocs
}
