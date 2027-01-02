#!/usr/bin/env bash
# Package new upstream releases, validate them and commit each one separately.
#
# Usage:
#   scripts/update-ebuilds.sh                      # every package in the repo
#   scripts/update-ebuilds.sh net-im/discord ...   # only these
#   scripts/update-ebuilds.sh --check              # report versions, change nothing
#   scripts/update-ebuilds.sh --accept-changes <package>
#                                                  # the payload diff was reviewed
#
# A new version is a symlink to the newest real ebuild (a copy, where upstream
# puts a build stamp into the file name or the ebuild lists the crates). It is committed only after:
#   1. pkgdev manifest and an error-free pkgcheck scan;
#   2. a comparison of the unpacked files and the libraries they link against
#      with the previous version: a new one usually means a new dependency or
#      something src_install does not know about, and neither fails the build;
#   3. ebuild clean install, which needs root and goes through sudo.
# If any of these fails, the package is restored to its committed state and the
# script goes on with the next one. Nothing is pushed.
#
# Exit status: 0 - everything is up to date, 1 - some package needs attention.
set -euo pipefail

usage() {
	sed -n '2,/^set /{/^set /d;s/^# \{0,1\}//;p}' "$0"
}

check_only=0
accept_changes=0
packages=()
for arg; do
	case ${arg} in
		--check) check_only=1 ;;
		--accept-changes) accept_changes=1 ;;
		-h | --help)
			usage
			exit 0
			;;
		-*)
			printf 'unknown option: %s\n' "${arg}" >&2
			exit 2
			;;
		*) packages+=("${arg%/}") ;;
	esac
done

cd -- "$(dirname -- "$(readlink -f -- "$0")")/.."

tools=(curl git jq)
[[ ${check_only} -eq 1 ]] || tools+=(ebuild pkgcheck pkgdev scanelf)
for tool in "${tools[@]}"; do
	command -v "${tool}" >/dev/null || {
		printf '%s is not installed\n' "${tool}" >&2
		exit 2
	}
done

if [[ ${#packages[@]} -eq 0 ]]; then
	mapfile -t packages < <(git ls-files '*.ebuild' | cut -d/ -f1,2 | sort -u)
fi
if [[ ${accept_changes} -eq 1 && ${#packages[@]} -ne 1 ]]; then
	printf -- '--accept-changes takes exactly one package\n' >&2
	exit 2
fi

as_root=()
[[ ${EUID} -eq 0 ]] || as_root=(sudo)

scratch=
pending=

restore() {
	# Only ever called for a package that had no uncommitted changes.
	git restore --source=HEAD --staged --worktree -- "$1"
	git clean -fdq -- "$1"
}

# The install test leaves files of root behind, everything else is ours.
remove() {
	rm -rf -- "$1" 2>/dev/null || "${as_root[@]}" rm -rf -- "$1"
}

cleanup() {
	[[ -z ${pending} ]] || restore "${pending}"
	[[ -z ${scratch} ]] || remove "${scratch}"
}
trap cleanup EXIT
trap 'exit 130' INT TERM

fetch() {
	curl --fail --silent --show-error --location --retry 3 --max-time 60 "$@"
}

apt_latest() {
	fetch "$1" | awk '/^Version:/ { print $2 }' | sort -V | tail -n 1
}

# The redirect of releases/latest skips prereleases and, unlike the API, has no
# rate limit worth mentioning.
github_latest() {
	local url
	url=$(curl --fail --silent --show-error --retry 3 --max-time 60 \
		--output /dev/null --write-out '%{redirect_url}' \
		"https://github.com/$1/releases/latest") || return 1
	[[ ${url} == */tag/* ]] && printf '%s\n' "${url##*/tag/}"
}

# What upstream calls its newest release.
upstream_release() {
	case $1 in
		app-crypt/keybase-bin)
			apt_latest https://s3.amazonaws.com/prerelease.keybase.io/deb/dists/stable/main/binary-amd64/Packages
			;;
		app-misc/claude-desktop)
			apt_latest https://downloads.claude.ai/claude-desktop/apt/stable/dists/stable/main/binary-amd64/Packages
			;;
		app-office/obsidian)
			github_latest obsidianmd/obsidian-releases
			;;
		dev-util/act | dev-util/act-bin)
			github_latest nektos/act
			;;
		media-sound/navibeat)
			fetch https://dl.navibeat.app/linux/latest.json | jq -er .version
			;;
		net-im/discord)
			fetch 'https://discord.com/api/updates/stable?platform=linux' | jq -er .name
			;;
		net-im/discord-canary)
			fetch 'https://discord.com/api/updates/canary?platform=linux' | jq -er .name
			;;
		net-im/discord-canary-prerelease-patched-electron-bin)
			github_latest discord-patched-electron/discord-patched-electron
			;;
		net-vpn/netbird | net-vpn/netbird-bin)
			github_latest netbirdio/netbird
			;;
		net-wireless/termtastic | net-wireless/termtastic-bin)
			github_latest acelot/termtastic
			;;
		net-print/niimliberator | net-print/niimliberator-bin)
			git ls-remote --tags --refs --sort=-version:refname \
				https://github.com/techiedesu/NiimLiberator 'v*' |
				awk 'NR == 1 { sub(/.*\//, ""); print }'
			;;
		*)
			printf 'no update source: add one to upstream_release in %s\n' "$0" >&2
			return 1
			;;
	esac
}

# Sets version from release, and stamp (a sed script) for the ebuilds that have
# to repeat a part of the upstream name which is not in the version.
parse_release() {
	local package=$1 release=$2
	stamp=
	case ${package} in
		app-crypt/keybase-bin)
			# 6.6.3-20260603142455.f60f2ff97e
			version=${release%%-*}
			stamp="s/^MY_BUILD=.*/MY_BUILD=\"${release#*-}\"/"
			;;
		net-im/discord-canary-prerelease-patched-electron-bin)
			# v20261205002303.0.0-canary.c5d83849b2f14363
			[[ ${release} =~ ^v([0-9]{8})([0-9]{6})(\.0\.0-canary\.[0-9a-f]+)$ ]] || return 1
			version=${BASH_REMATCH[1]}.${BASH_REMATCH[2]}
			# shellcheck disable=SC2016 # ${PV} belongs to the ebuild
			stamp='s/^MY_TAG=.*/MY_TAG="v${PV\/.\/}'${BASH_REMATCH[3]}'"/'
			;;
		*)
			version=${release#v}
			;;
	esac
	[[ ${version} =~ ^[0-9]+(\.[0-9]+)+$ && ${release} =~ ^[A-Za-z0-9._-]+$ ]]
}

# Ebuild file names of a package without the live one, oldest first.
releases() {
	find "$1" -maxdepth 1 -name '*.ebuild' ! -name '*-9999.ebuild' "${@:2}" -printf '%f\n' | sort -V
}

version_in() {
	local file=${2%.ebuild}
	file=${file#"${1##*/}-"}
	printf '%s\n' "${file%-r[0-9]*}"
}

run_ebuild() {
	local log=$1 tmpdir=$2
	shift 2
	mkdir -p "${tmpdir}"
	if ! "${@:3}" env PORTAGE_TMPDIR="${tmpdir}" ebuild "$1" clean "$2" >"${log}" 2>&1; then
		printf '   ebuild %s failed:\n' "$2"
		tail -n 30 "${log}" | sed 's/^/   | /'
		return 1
	fi
}

# What a version consists of: its files and the libraries it takes from the
# system. Application data (resources, locales) changes with every release and
# says nothing about packaging, so only its libraries are looked at.
payload() {
	local package=$1 ebuild=$2 version work
	version=$(version_in "${package}" "${ebuild}")
	work=${scratch}/payload/portage/${package%/*}/${ebuild%.ebuild}/work
	run_ebuild "${scratch}/payload.log" "${scratch}/payload" "${package}/${ebuild}" unpack >&2 || return 1
	(
		cd -- "${work}"
		find . -type f | grep -vE '/(resources|locales)/' | sed "s/${version//./\\.}/VERSION/g; s/^/file /"
		comm -23 \
			<(scanelf -yqRBF '%n#F' . | tr ',' '\n' | sed '/^$/d' | sort -u) \
			<(find . -name '*.so*' -printf '%f\n' | sort -u) | sed 's/^/library /'
	) | sort
	remove "${scratch}/payload"
}

same_payload() {
	local package=$1 previous=$2 ebuild=$3
	payload "${package}" "${previous}" >"${scratch}/previous" || return 1
	payload "${package}" "${ebuild}" >"${scratch}/current" || return 1
	# An empty list would compare equal to another one.
	[[ -s ${scratch}/previous && -s ${scratch}/current ]] || {
		printf '   empty payload\n'
		return 1
	}
	cmp -s "${scratch}/previous" "${scratch}/current" && return 0

	printf '   the payload has changed since %s:\n' "${previous%.ebuild}"
	diff "${scratch}/previous" "${scratch}/current" | grep '^[<>]' | head -n 40 | sed 's/^/   /'
	[[ ${accept_changes} -eq 0 ]] || {
		printf '   accepted\n'
		return 0
	}
	printf '   write a new ebuild if it matters, or run: %s --accept-changes %s\n' "$0" "${package}"
	return 1
}

create() {
	local package=$1 ebuild=$2 template
	if [[ ${package} == net-print/niimliberator ]]; then
		# Its list of NuGet packages comes from the sources; this also takes care
		# of the Manifest and the scan.
		command -v dotnet >/dev/null || {
			printf '   dotnet is not installed\n'
			return 1
		}
		scripts/create-niimliberator-new-release.sh "${version}"
		return
	fi

	template=$(releases "${package}" -type f | tail -n 1)
	if [[ ${package} == net-wireless/termtastic ]]; then
		# Every release has its own list of crates.
		command -v pycargoebuild >/dev/null || {
			printf '   pycargoebuild is not installed\n'
			return 1
		}
		mkdir -p "${scratch}/crates" || return 1
		fetch "https://github.com/acelot/termtastic/archive/refs/tags/${release}.tar.gz" |
			tar -xz -C "${scratch}/crates" --strip-components=1 || return 1
		cp "${package}/${template}" "${package}/${ebuild}" || return 1
		pycargoebuild --no-manifest --inplace "${package}/${ebuild}" "${scratch}/crates" || return 1
		ln -sfn "${ebuild}" "${package}/${package##*/}-9999.ebuild" || return 1
	elif [[ -n ${stamp} ]]; then
		sed "${stamp}" "${package}/${template}" >"${package}/${ebuild}" || return 1
	else
		ln -s "${template}" "${package}/${ebuild}" || return 1
	fi
	(cd -- "${package}" && pkgdev manifest) && pkgcheck scan --exit error "${package}"
}

update() {
	local package=$1 name=${1##*/} release version stamp previous current ebuild
	release=$(upstream_release "${package}") && [[ -n ${release} ]] || {
		printf '%s: cannot find out the upstream version\n' "${package}"
		return 1
	}
	parse_release "${package}" "${release}" || {
		printf '%s: unexpected upstream version: %s\n' "${package}" "${release}"
		return 1
	}

	previous=$(releases "${package}" | tail -n 1)
	current=$(version_in "${package}" "${previous}")
	if [[ ${current} == "${version}" ]]; then
		printf '%s: %s is up to date\n' "${package}" "${current}"
		return 0
	fi
	if [[ $(printf '%s\n' "${current}" "${version}" | sort -V | tail -n 1) == "${current}" ]]; then
		printf '%s: %s is newer than upstream (%s)\n' "${package}" "${current}" "${version}"
		return 0
	fi
	printf '%s: %s -> %s\n' "${package}" "${current}" "${version}"
	[[ ${check_only} -eq 0 ]] || return 0

	if [[ -n $(git status --porcelain -- "${package}") ]]; then
		printf '   uncommitted changes, skipped\n'
		return 1
	fi

	ebuild=${name}-${version}.ebuild
	pending=${package}
	printf '   Manifest and pkgcheck\n'
	if ! create "${package}" "${ebuild}" >"${scratch}/create.log" 2>&1; then
		tail -n 30 "${scratch}/create.log" | sed 's/^/   | /'
		return 1
	fi
	case ${package} in
		# Built from source: a changed tree is normal, and the build is the test.
		dev-util/act | net-print/niimliberator | net-vpn/netbird | net-wireless/termtastic) ;;
		*)
			printf '   comparing the payload\n'
			same_payload "${package}" "${previous}" "${ebuild}" || return 1
			;;
	esac
	printf '   test installation\n'
	run_ebuild "${scratch}/install.log" "${scratch}/install" \
		"${package}/${ebuild}" install "${as_root[@]}" || return 1
	remove "${scratch}/install"

	# Naming the path leaves anything else that is staged out of the commit.
	git add -- "${package}"
	git commit --quiet -m "Add ${ebuild}" -- "${package}" || return 1
	pending=
	printf '   committed: Add %s\n' "${ebuild}"
}

if [[ ${check_only} -eq 0 ]]; then
	# Not under $HOME: the portage user has to get in.
	scratch=$(mktemp -d /var/tmp/update-ebuilds.XXXXXX)
	chmod 755 "${scratch}"
fi

failed=()
for package in "${packages[@]}"; do
	if [[ ! -d ${package} ]]; then
		printf '%s: no such package\n' "${package}"
		failed+=("${package}")
	elif [[ -z $(releases "${package}") ]]; then
		printf '%s: live ebuild only\n' "${package}"
	elif ! update "${package}"; then
		failed+=("${package}")
		if [[ -n ${pending} ]]; then
			restore "${pending}"
			pending=
		fi
	fi
done

if [[ ${#failed[@]} -gt 0 ]]; then
	printf '\nneeds attention: %s\n' "${failed[*]}"
	exit 1
fi
