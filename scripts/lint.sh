#!/usr/bin/env bash
# Lint what pkgcheck does not look at: shell scripts, CI workflows and Markdown.
# Ebuilds and metadata.xml are covered by scripts/test-ebuilds.sh.
#
# The linters run from pinned docker images, so a local run and CI agree.
set -euo pipefail

cd -- "$(dirname -- "$(readlink -f -- "$0")")/.."

status=0
lint() {
	local title=$1 image=$2
	shift 2
	printf '== %s\n' "${title}"
	docker run --rm --volume "${PWD}:/repo:ro" --workdir /repo "${image}" "$@" || status=1
}

mapfile -t scripts < <(git ls-files --cached --others --exclude-standard 'scripts/*.sh')

lint shellcheck koalaman/shellcheck:v0.12.0 "${scripts[@]}"
lint actionlint rhysd/actionlint:1.7.12 -color
# The files to check and the rules are in .markdownlint-cli2.yaml.
lint markdownlint davidanson/markdownlint-cli2:v0.25.0

exit "${status}"
