#!/usr/bin/env bash
# Run scripts/update-ebuilds.sh in a throwaway Gentoo container, for machines
# without Gentoo (the scheduled CI job) or without root. Needs only docker; the
# arguments are passed on and the commits end up in this checkout.
#
# net-print/niimliberator needs the .NET SDK, which is not installed here: a new
# release of it is only reported.
set -euo pipefail

repo=$(readlink -f -- "$(dirname -- "$(readlink -f -- "$0")")/..")
if ! name=$(git -C "${repo}" config user.name) || ! email=$(git -C "${repo}" config user.email); then
	printf 'set user.name and user.email in git first\n' >&2
	exit 2
fi

docker run --rm --interactive --pull always \
	--volume "${repo}:/repo" --workdir /repo \
	--env GIT_AUTHOR_NAME="${name}" --env GIT_AUTHOR_EMAIL="${email}" \
	--env GIT_COMMITTER_NAME="${name}" --env GIT_COMMITTER_EMAIL="${email}" \
	gentoo/stage3:latest bash -s -- "$@" <<'EOF'
set -euo pipefail

# Everything written to the bind mount has to belong to its owner again.
trap 'chown -R "$(stat -c %u:%g /repo/profiles/repo_name)" /repo' EXIT

# An unprivileged container may not create the namespaces of these sandboxes.
cat >>/etc/portage/make.conf <<'CONF'
FEATURES="-ipc-sandbox -mount-sandbox -network-sandbox -pid-sandbox"
ACCEPT_LICENSE="*"
CONF

emerge-webrsync --quiet
getuto
emerge --quiet --getbinpkg --noreplace \
	app-misc/jq app-misc/pax-utils app-portage/pycargoebuild dev-db/sqlite dev-lang/go \
	dev-lang/rust-bin dev-util/patchelf dev-util/pkgcheck dev-util/pkgdev dev-vcs/git sys-apps/dbus \
	</dev/null

git config --global --add safe.directory /repo
scripts/update-ebuilds.sh "$@" </dev/null
EOF
