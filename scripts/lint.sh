#!/usr/bin/env bash
# Lint what pkgcheck does not look at: shell scripts, CI workflows, Markdown and
# the formatting of ebuilds. The rest of ebuilds and metadata.xml is covered by
# scripts/test-ebuilds.sh.
#
# Usage:
#   scripts/lint.sh         # report
#   scripts/lint.sh --fix   # reformat scripts and ebuilds first
#
# The linters run from pinned docker images, so a local run and CI agree.
set -euo pipefail

cd -- "$(dirname -- "$(readlink -f -- "$0")")/.."

case ${1-} in
	'') ;;
	--fix) fix=1 ;;
	*)
		printf 'unknown option: %s\n' "$1" >&2
		exit 2
		;;
esac

status=0
lint() {
	local title=$1 image=$2
	shift 2
	printf '== %s\n' "${title}"
	docker run --rm --volume "${PWD}:/repo:ro" --workdir /repo "${image}" "$@" || status=1
}

list() {
	# Without what is deleted but not committed yet, and without symlinks.
	git ls-files --cached --others --exclude-standard "$@" | while IFS= read -r file; do
		[[ ! -f ${file} || -L ${file} ]] || printf '%s\n' "${file}"
	done
}

mapfile -t scripts < <(list 'scripts/*.sh')
mapfile -t ebuilds < <(list '*.ebuild' '*.eclass')

# The style is in .editorconfig.
shfmt=mvdan/shfmt:v3.13.1
if [[ -n ${fix-} ]]; then
	docker run --rm --user "$(id -u):$(id -g)" --volume "${PWD}:/repo" --workdir /repo \
		"${shfmt}" --write "${scripts[@]}" "${ebuilds[@]}"
fi
lint shfmt "${shfmt}" --diff "${scripts[@]}" "${ebuilds[@]}"

lint shellcheck koalaman/shellcheck:v0.12.0 "${scripts[@]}"
lint actionlint rhysd/actionlint:1.7.12 -color
# The files to check and the rules are in .markdownlint-cli2.yaml.
lint markdownlint davidanson/markdownlint-cli2:v0.25.0

exit "${status}"
