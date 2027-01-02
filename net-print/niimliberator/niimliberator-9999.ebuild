# Copyright 1999-2027 Gentoo Authors
# Distributed under the terms of the GNU General Public License v2

EAPI=8

DOTNET_PKG_COMPAT="11.0"
# The packages of src/NiimLiberator.Tray/obj/project.assets.json after "dotnet restore".
NUGETS="
avalonia.angle.windows.natives@2.1.27548.20260419
avalonia.buildservices@11.3.2
avalonia.desktop@12.1.6
avalonia.freedesktop.atspi@12.1.6
avalonia.freedesktop@12.1.6
avalonia.funcui.elmish@2.0.0
avalonia.funcui@2.0.0
avalonia.harfbuzz@12.1.6
avalonia.native@12.1.6
avalonia.remote.protocol@12.1.6
avalonia.skia@12.1.6
avalonia.themes.fluent@12.1.6
avalonia.win32@12.1.6
avalonia.x11@12.1.6
avalonia@12.1.6
elmish@5.0.2
fsharp.core@11.0.102
harfbuzzsharp.nativeassets.linux@8.3.1.3
harfbuzzsharp.nativeassets.macos@8.3.1.3
harfbuzzsharp.nativeassets.webassembly@8.3.1.3
harfbuzzsharp.nativeassets.win32@8.3.1.3
harfbuzzsharp@8.3.1.3
microcom.runtime@0.11.6
microsoft.extensions.dependencyinjection@11.0.0
microsoft.extensions.logging@11.0.0
runtime.android-arm.runtime.native.system.io.ports@11.0.1
runtime.android-arm64.runtime.native.system.io.ports@11.0.1
runtime.android-x64.runtime.native.system.io.ports@11.0.1
runtime.android-x86.runtime.native.system.io.ports@11.0.1
runtime.linux-arm.runtime.native.system.io.ports@11.0.1
runtime.linux-arm64.runtime.native.system.io.ports@11.0.1
runtime.linux-bionic-arm64.runtime.native.system.io.ports@11.0.1
runtime.linux-bionic-x64.runtime.native.system.io.ports@11.0.1
runtime.linux-musl-arm.runtime.native.system.io.ports@11.0.1
runtime.linux-musl-arm64.runtime.native.system.io.ports@11.0.1
runtime.linux-musl-x64.runtime.native.system.io.ports@11.0.1
runtime.linux-x64.runtime.native.system.io.ports@11.0.1
runtime.maccatalyst-arm64.runtime.native.system.io.ports@11.0.1
runtime.maccatalyst-x64.runtime.native.system.io.ports@11.0.1
runtime.native.system.io.ports@11.0.1
runtime.osx-arm64.runtime.native.system.io.ports@11.0.1
runtime.osx-x64.runtime.native.system.io.ports@11.0.1
serilog.extensions.logging@11.0.1
serilog.sinks.file@8.0.0
serilog@4.4.2
skiasharp.nativeassets.linux@3.119.4
skiasharp.nativeassets.macos@3.119.4
skiasharp.nativeassets.webassembly@3.119.4
skiasharp.nativeassets.win32@3.119.4
skiasharp@3.119.4
system.io.ports@11.0.1
tdesu.fsharp@3.1.0
tmds.dbus.protocol@0.94.1
"

inherit dotnet-pkg desktop udev xdg

# Avalonia reports every build to its authors otherwise.
export AVALONIA_TELEMETRY_OPTOUT=1

DESCRIPTION="Print to the Niimbot B21 Pro label printer from any program"
HOMEPAGE="https://github.com/techiedesu/NiimLiberator/"

if [[ "${PV}" == *9999* ]]; then
	inherit git-r3
	EGIT_REPO_URI="https://github.com/techiedesu/NiimLiberator.git"
else
	SRC_URI="https://github.com/techiedesu/NiimLiberator/archive/refs/tags/v${PV}.tar.gz
		-> ${P}.gh.tar.gz"
	S="${WORKDIR}/NiimLiberator-${PV}"
	KEYWORDS="~amd64"
fi

SRC_URI+=" ${NUGET_URIS} "

# NiimLiberator itself is MIT, the rest is for the bundled nugets.
LICENSE="MIT Apache-2.0 BSD Unlicense"
SLOT="0"
# The tests need two dozen more nugets.
RESTRICT="test"

# Avalonia opens the X11 libraries and OpenGL with dlopen, SkiaSharp links to fontconfig.
# lpadmin adds the printer and pkexec asks for the password. cups-filters turns
# documents into the PWG raster that the printer takes.
RDEPEND="
	!net-print/niimliberator-bin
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

DOTNET_PKG_PROJECTS=(src/NiimLiberator.Tray/NiimLiberator.Tray.fsproj)

DOCS=(CHANGELOG.md README.md)

src_unpack() {
	dotnet-pkg_src_unpack

	if [[ -n "${EGIT_REPO_URI}" ]]; then
		git-r3_src_unpack
	fi
}

src_install() {
	dotnet-pkg-base_install

	# "Start when I sign in" writes this path. The program alone does not find .NET,
	# and its directory changes with every version.
	dotnet-pkg-base_append-launchervar "NIIMLIBERATOR_LAUNCHER=${EPREFIX}/usr/bin/${PN}"
	dotnet-pkg-base_dolauncher "/usr/share/${P}/NiimLiberator.Tray" "${PN}"

	sed -i -e "s|@PROGRAM@|${PN}|" installer/linux/${PN}.desktop || die
	domenu installer/linux/${PN}.desktop
	newicon -s scalable docs/images/logo.svg ${PN}.svg
	udev_dorules installer/linux/70-${PN}.rules

	einstalldocs
}

pkg_postinst() {
	xdg_pkg_postinst
	udev_reload

	if [[ -z "${REPLACING_VERSIONS}" ]]; then
		elog "Start NiimLiberator and press \"Add the printer\". CUPS must be running."
		elog "Plug the printer in again if it was connected during the installation."
	fi
}

pkg_postrm() {
	xdg_pkg_postrm
	udev_reload

	if [[ -z "${REPLACED_BY_VERSION}" ]]; then
		elog "The printer stays in CUPS. To remove it: lpadmin -x Niimbot_B21_Pro"
	fi
}
