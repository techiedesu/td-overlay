# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit go-env go-module

DESCRIPTION="Run your GitHub Actions locally"
HOMEPAGE="https://nektosact.com/ https://github.com/nektos/act"
SRC_URI="https://github.com/nektos/act/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"

LICENSE="MIT"
# Statically linked Go modules
LICENSE+=" Apache-2.0 BSD BSD-2 ISC MPL-2.0"
SLOT="0"
KEYWORDS="~amd64"
# Upstream publishes no dependency tarball, so the modules are downloaded in
# src_unpack. Go checks each of them against go.sum from the source tarball.
# The tests need a running Docker daemon.
RESTRICT="network-sandbox test"

RDEPEND="!dev-util/act-bin"
BDEPEND=">=dev-lang/go-1.26.11"

src_unpack() {
	default
	# Instead of go-module_src_unpack, which would unpack ${A} once more.
	go-env_set_compile_environment

	cd "${S}" || die
	ego list -deps . >/dev/null
}

src_compile() {
	# Everything has been downloaded and verified in src_unpack.
	local -x GOPROXY=off
	ego build -ldflags "-X main.version=${PV}" -o act main.go
}

src_install() {
	dobin act
	einstalldocs
}
