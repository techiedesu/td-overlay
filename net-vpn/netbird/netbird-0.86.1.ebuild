# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

# "packageManager" in client/ui/frontend/package.json
PNPM_PV="11.4.0"

inherit desktop go-env go-module linux-info systemd xdg

DESCRIPTION="Client of NetBird, a WireGuard-based mesh VPN"
HOMEPAGE="https://netbird.io/ https://github.com/netbirdio/netbird"

GO_MIN_VER="1.26.10"
if [[ ${PV} == 9999 ]]; then
	inherit git-r3
	GO_MIN_VER="1.27.0"
	EGIT_REPO_URI="https://github.com/netbirdio/netbird.git"
else
	SRC_URI="https://github.com/netbirdio/netbird/archive/refs/tags/v${PV}.tar.gz -> ${P}.tar.gz"
	KEYWORDS="~amd64"
	# Upstream publishes no dependency tarballs, so src_unpack downloads the
	# dependencies, which only a live ebuild may do by default. Go checks them
	# against go.sum and pnpm against pnpm-lock.yaml, both part of the sources.
	RESTRICT="network-sandbox"
fi
SRC_URI+=" gui? ( https://registry.npmjs.org/pnpm/-/pnpm-${PNPM_PV}.tgz )"

LICENSE="BSD"
# Statically linked Go modules
LICENSE+=" Apache-2.0 BSD BSD-2 CC0-1.0 ISC MIT MPL-2.0 ZLIB"
# Bundled frontend and its fonts
LICENSE+=" gui? ( 0BSD BSD ISC MIT OFL-1.1 )"
SLOT="0"
IUSE="gui pkcs11"
# The tests need root and a network.
RESTRICT+=" test"

DEPEND="
	gui? (
		dev-libs/glib:2
		gui-libs/gtk:4[X]
		net-libs/libsoup:3.0
		net-libs/webkit-gtk:6
		x11-libs/cairo
		x11-libs/libX11
	)
"
RDEPEND="
	${DEPEND}
	!net-vpn/netbird-bin
	gui? (
		sys-auth/polkit
		x11-misc/xdg-utils
	)
"
BDEPEND="
	>=dev-lang/go-${GO_MIN_VER}
	gui? (
		>=net-libs/nodejs-22.13
		virtual/pkgconfig
	)
"

# WireGuard falls back to userspace, which needs TUN.
CONFIG_CHECK="~TUN ~WIREGUARD"

pnpm() {
	# The pnpm above, whatever version package.json asks for by now.
	local -x HOME="${T}" CI=true pnpm_config_pm_on_fail=ignore
	node "${WORKDIR}/package/bin/pnpm.mjs" --dir "${S}/client/ui/frontend" "$@" ||
		die "pnpm $* failed"
}

wails_dir() {
	# The fork that go.mod puts in place of the original.
	go list -m -f '{{.Dir}}' github.com/wailsapp/wails/v3 || die
}

src_unpack() {
	[[ ${PV} == 9999 ]] && git-r3_src_unpack
	default

	# Instead of go-module_src_unpack, which expects the modules to be there.
	go-env_set_compile_environment

	cd "${S}" || die
	ego list -deps -tags "$(usev pkcs11)" ./client >/dev/null
	if use gui; then
		# main.go embeds this directory, and without it the package does not load.
		mkdir client/ui/frontend/dist || die
		touch client/ui/frontend/dist/index.html || die
		ego list -deps -tags production ./client/ui >/dev/null

		pnpm install --frozen-lockfile --ignore-scripts --store-dir "${T}/pnpm-store"

		cd "$(wails_dir)" || die
		ego list -deps ./cmd/wails3 >/dev/null
	fi
}

src_compile() {
	# Everything has been downloaded and verified in src_unpack.
	local -x GOPROXY=off

	local version=${PV}
	# Development builds are recognized by this prefix.
	[[ ${PV} == 9999 ]] && version="dev-${EGIT_VERSION::12}"
	local ldflags="-X github.com/netbirdio/netbird/version.version=${version}"

	CGO_ENABLED=0 ego build -tags "$(usev pkcs11)" -ldflags "${ldflags}" -o netbird ./client

	if use gui; then
		pushd "$(wails_dir)" >/dev/null || die
		ego build -o "${T}/wails3" ./cmd/wails3
		popd >/dev/null || die

		pushd client/ui >/dev/null || die
		HOME="${T}" "${T}/wails3" generate bindings -clean=true -ts || die
		pnpm run build
		ego build -tags production -ldflags "${ldflags}" -o ../../netbird-ui .
		popd >/dev/null || die
	fi
}

src_install() {
	dobin netbird

	# Upstream's template unit names its socket after the instance, where neither
	# the command line client nor the UI looks for it.
	sed -e 's/ (%i)//' \
		-e 's:client-%i\.log:client.log:' \
		-e 's:/var/run/netbird/%i\.sock:/var/run/netbird.sock:' \
		release_files/systemd/netbird@.service >"${T}/netbird.service" || die
	! grep -q '%i' "${T}/netbird.service" || die "the unit still has an instance"
	systemd_dounit "${T}/netbird.service"

	if use gui; then
		dobin netbird-ui
		newmenu client/ui/build/linux/netbird.desktop org.wails.netbird.desktop
		newicon client/ui/build/appicon.png netbird.png
		insinto /usr/share/polkit-1/actions
		doins client/ui/build/linux/polkit/io.netbird.settings.policy
	fi

	einstalldocs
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
