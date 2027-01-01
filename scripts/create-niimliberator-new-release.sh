#!/usr/bin/env bash
# Prepare net-print/niimliberator for a release of NiimLiberator.
#
# Usage:
#   scripts/create-niimliberator-new-release.sh          # the latest tag on GitHub
#   scripts/create-niimliberator-new-release.sh 0.2.0    # the tag v0.2.0
#   scripts/create-niimliberator-new-release.sh 9999     # only refresh the live ebuild from master
#
# The live ebuild is the template: NUGETS and DOTNET_PKG_COMPAT are taken from the sources and written
# to it, and the ebuild of the version is its copy. Then come Manifest and pkgcheck. Nothing is committed.
set -euo pipefail

repo_url="https://github.com/techiedesu/NiimLiberator"
project="src/NiimLiberator.Tray"

die() {
	printf 'error: %s\n' "$*" >&2
	exit 1
}

for tool in awk curl dotnet git jq pkgcheck pkgdev tar; do
	command -v "${tool}" >/dev/null 2>&1 || die "${tool} is not installed"
done

# Plain "dotnet" is the SDK that eselect points to, and an older one cannot
# restore a project for a newer .NET. The newest SDK can do both.
dotnet=$(compgen -G '/opt/dotnet-sdk*/dotnet' | sort -V | tail -n 1) || dotnet=dotnet

script_dir=$(CDPATH='' cd -- "$(dirname -- "$0")" && pwd)
package_dir="$(dirname -- "${script_dir}")/net-print/niimliberator"
live="${package_dir}/niimliberator-9999.ebuild"
[[ -f ${live} ]] || die "${live} is missing"

version=${1-}
if [[ -z ${version} ]]; then
	version=$(git ls-remote --tags --refs --sort=-version:refname "${repo_url}" 'v*' |
		awk 'NR == 1 { sub(/.*\/v/, ""); print }')
	[[ -n ${version} ]] || die "no release tags in ${repo_url}"
fi

case ${version} in
	9999) ref=refs/heads/master ;;
	[0-9]*.[0-9]*.[0-9]*) ref=refs/tags/v${version} ;;
	*) die "'${version}' is not a version such as 0.2.0" ;;
esac

work=$(mktemp -d)
trap 'rm -rf -- "${work}"' EXIT

printf '== sources: %s\n' "${ref}"
curl -fsSL "${repo_url}/archive/${ref}.tar.gz" -o "${work}/source.tar.gz" ||
	die "cannot download ${ref}; is it pushed to GitHub?"
tar -xzf "${work}/source.tar.gz" -C "${work}" --strip-components=1
# The eclass removes it as well: any SDK of the same major version will do.
rm -f "${work}/global.json"

printf '\n== nugets\n'
"${dotnet}" restore "${work}/${project}" --verbosity quiet

jq -r '.libraries | to_entries[] | select(.value.type == "package") | .key | ascii_downcase | sub("/"; "@")' \
	"${work}/${project}/obj/project.assets.json" | LC_ALL=C sort >"${work}/nugets"
[[ -s ${work}/nugets ]] || die "the restore has found no packages"

framework=$(jq -r '.project.frameworks | keys[0] | ltrimstr("net")' "${work}/${project}/obj/project.assets.json")
printf '%d packages, .NET %s\n' "$(wc -l <"${work}/nugets")" "${framework}"

awk -v list="${work}/nugets" -v framework="${framework}" '
	/^DOTNET_PKG_COMPAT=/ { print "DOTNET_PKG_COMPAT=\"" framework "\""; next }
	/^NUGETS="$/ { print; while ((getline line < list) > 0) print line; skipping = 1; next }
	skipping && /^"$/ { skipping = 0 }
	!skipping
' "${live}" >"${work}/ebuild"
bash -n "${work}/ebuild"

cat "${work}/ebuild" >"${live}"
if [[ ${version} != 9999 ]]; then
	cat "${work}/ebuild" >"${package_dir}/niimliberator-${version}.ebuild"
fi

printf '\n== Manifest\n'
cd -- "${package_dir}"
pkgdev manifest

printf '\n== pkgcheck\n'
pkgcheck scan --exit error .

printf '\nReady. Look at the changes and commit them:\n'
printf '  git add net-print/niimliberator && git commit -m "Add niimliberator-%s.ebuild"\n' "${version}"
