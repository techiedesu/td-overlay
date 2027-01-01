# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

inherit desktop pax-utils unpacker xdg

DESCRIPTION="Desktop and terminal music client for Navidrome and OpenSubsonic servers"
HOMEPAGE="https://navibeat.app/linux https://github.com/nenadjokic/navibeat-linux"

# Closed source: there is nothing to build, 9999 included. Both variants carry
# the same tree and differ only in where it comes from:
# - releases use the AppImage, because upstream's apt pool keeps only the last
#   few versions while the AppImages stay at a permanent URL;
# - 9999 takes the newest .deb, because only the apt repository is signed and a
#   live ebuild has no Manifest to check the download against.
if [[ ${PV} == 9999 ]]; then
	PROPERTIES="live"
	LIVE_BDEPEND="
		app-crypt/gnupg
		net-misc/curl
	"
else
	SRC_URI="
		amd64? (
			https://dl.navibeat.app/linux/${PV}/NaviBeat-linux-x86_64.AppImage
				-> ${P}-amd64.AppImage
		)
		arm64? (
			https://dl.navibeat.app/linux/${PV}/NaviBeat-linux-aarch64.AppImage
				-> ${P}-arm64.AppImage
		)
	"
	KEYWORDS="-* ~amd64 ~arm64"
fi
S="${WORKDIR}"

LICENSE="NaviBeat-EULA"
SLOT="0"
IUSE="systemd"
RESTRICT="bindist mirror strip test"

# NEEDED entries that the bundled Java, VLC and Chromium (JCEF) leave to the
# system. The bundled libpulse links against libsystemd; without it VLC is left
# with its ALSA output.
RDEPEND="
	>=app-accessibility/at-spi2-core-2.46.0:2
	dev-libs/expat
	dev-libs/glib:2
	dev-libs/libffi:0/8
	dev-libs/nspr
	dev-libs/nss
	dev-libs/openssl:0/3
	media-libs/alsa-lib
	media-libs/fontconfig
	media-libs/libglvnd
	media-libs/mesa[gbm(+)]
	net-print/cups
	sys-apps/dbus
	virtual/libudev
	virtual/zlib:0/1
	x11-libs/cairo
	x11-libs/libX11
	x11-libs/libXcomposite
	x11-libs/libXdamage
	x11-libs/libXext
	x11-libs/libXfixes
	x11-libs/libXi
	x11-libs/libXrandr
	x11-libs/libXtst
	x11-libs/libxcb
	x11-libs/libxkbcommon
	x11-libs/pango
	systemd? ( sys-apps/systemd )
"
BDEPEND="
	dev-util/patchelf
	${LIVE_BDEPEND}
"

DESTDIR="/opt/${PN}"

QA_PREBUILT="opt/${PN}/*"

# Download the newest .deb through the signed apt metadata:
# InRelease (OpenPGP) -> Packages (SHA256) -> .deb (SHA256).
navibeat_fetch_live() {
	local repo="https://dl.navibeat.app/deb"
	local index="main/binary-${ARCH}/Packages"
	local curl=( curl --fail --silent --show-error --location --retry 3 )
	local sum version file

	cd "${T}" || die
	"${curl[@]}" -o InRelease "${repo}/dists/stable/InRelease" || die
	"${curl[@]}" -o Packages "${repo}/dists/stable/${index}" || die

	gpg --homedir "${T}" --batch --dearmor -o repo.gpg \
		< "${FILESDIR}/navibeat-repo.asc" || die
	# gpgv insists on a good signature, which gpg --decrypt alone does not;
	# --decrypt then keeps only the signed text, so nothing around it is trusted.
	gpgv --homedir "${T}" --keyring "${T}/repo.gpg" InRelease \
		|| die "InRelease signature check failed"
	gpg --homedir "${T}" --batch --no-default-keyring --trust-model always \
		--keyring "${T}/repo.gpg" --output Release --decrypt InRelease || die

	sum=$(awk -v f="${index}" '
		/^[^ ]/ { s = ($1 == "SHA256:") }
		s && $3 == f { print $1 }' Release)
	[[ -n ${sum} ]] || die "no SHA256 for ${index}"
	echo "${sum}  Packages" | sha256sum --check --strict || die

	read -r version file sum < <(awk '
		/^Version:/ { v = $2 }
		/^Filename:/ { f = $2 }
		/^SHA256:/ { s = $2 }
		/^$/ { if (v) print v, f, s; v = "" }
		END { if (v) print v, f, s }' Packages | sort -V | tail -n 1)
	[[ -n ${sum} ]] || die "no package listed in ${index}"

	einfo "Newest upstream version: ${version}"
	"${curl[@]}" -o navibeat.deb "${repo}/${file}" || die
	echo "${sum}  navibeat.deb" | sha256sum --check --strict || die
}

src_unpack() {
	if [[ ${PV} == 9999 ]]; then
		navibeat_fetch_live
		cd "${WORKDIR}" || die
		unpack_deb "${T}/navibeat.deb"
		rm "${T}/navibeat.deb" || die
	else
		cp "${DISTDIR}/${A}" "${T}/navibeat.AppImage" || die
		chmod +x "${T}/navibeat.AppImage" || die
		"${T}/navibeat.AppImage" --appimage-extract >/dev/null || die
		rm "${T}/navibeat.AppImage" || die
	fi
}

src_install() {
	dodir /opt

	if [[ ${PV} == 9999 ]]; then
		mv opt/${PN} "${ED}${DESTDIR}" || die
		dobin usr/bin/${PN}
		domenu usr/share/applications/${PN}.desktop
		doicon -s 256 usr/share/icons/hicolor/256x256/apps/${PN}.png
		insinto /usr/share/metainfo
		doins usr/share/metainfo/app.navibeat.NaviBeat.metainfo.xml
	else
		sed -e "s/^Exec=.*/Exec=${PN}/" -e "s/^Icon=.*/Icon=${PN}/" \
			squashfs-root/NaviBeat.desktop > "${T}/${PN}.desktop" || die
		domenu "${T}/${PN}.desktop"
		newicon -s 256 squashfs-root/NaviBeat.png ${PN}.png

		dodir "${DESTDIR}"
		mv squashfs-root/{AppRun,usr,vlc} "${ED}${DESTDIR}" || die
		# AppRun finds its tree through readlink -f.
		dosym -r "${DESTDIR}/AppRun" /usr/bin/${PN}
	fi

	# The bundled glib comes from Debian 12 and shadows the system one, which
	# the system's newer atk and at-spi2 need. libcef then fails to load and the
	# launcher silently drops it, taking the visualizer along. Use the system
	# glib, and so the system copies of the libraries below it.
	rm "${ED}${DESTDIR}"/vlc/lib{glib,gobject,gio,gmodule}-2.0.so.0 \
		"${ED}${DESTDIR}"/vlc/lib{blkid,mount,selinux}.so.1 \
		"${ED}${DESTDIR}"/vlc/lib{ffi.so.8,pcre2-8.so.0} || die

	# Shipped as ".:$ORIGIN", which loads libraries from the current directory.
	patchelf --force-rpath --set-rpath '$ORIGIN' \
		"${ED}${DESTDIR}"/usr/lib/jcef/{libjcef.so,jcef_helper} || die

	# Some bundled files are readable by their owner only.
	chmod -R a+rX "${ED}${DESTDIR}" || die

	# The JVM and V8 execute pages they have written.
	pax-mark m "${ED}${DESTDIR}"/usr/bin/NaviBeat \
		"${ED}${DESTDIR}"/usr/lib/jcef/jcef_helper
}

pkg_postinst() {
	xdg_pkg_postinst

	elog "Run '${PN}' for the window or '${PN} --tui' for the terminal client."
	elog "Settings, pairing and downloads stay in the home directory and are"
	elog "shared with any AppImage copy of NaviBeat."

	if [[ ${PV} == 9999 ]]; then
		elog ""
		elog "To move to a newer upstream build: emerge @live-rebuild"
	fi
}
