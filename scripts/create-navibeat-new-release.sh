#!/usr/bin/env bash

# Adds the current NaviBeat release as a symlink to the newest real ebuild,
# updates the Manifest and commits both.

set -euo pipefail

OVERLAY_ROOT=$(dirname "$(dirname "$(readlink -f "$0")")")
PACKAGE=media-sound/navibeat

for cmd in curl git jq pkgdev; do
    command -v "$cmd" >/dev/null || { echo "$cmd is not installed"; exit 1; }
done

cd "$OVERLAY_ROOT/$PACKAGE"

VERSION=$(curl -fsSL https://dl.navibeat.app/linux/latest.json | jq -er .version)
if [[ ! $VERSION =~ ^[0-9]+(\.[0-9]+)+$ ]]; then
    echo "Unexpected upstream version: '$VERSION'"
    exit 1
fi

EBUILD="navibeat-$VERSION.ebuild"
if [[ -e $EBUILD ]]; then
    echo "NaviBeat $VERSION is already packaged."
    exit 0
fi

TEMPLATE=$(find . -maxdepth 1 -type f -name '*.ebuild' -printf '%f\n' | sort -V | tail -n1)
ln -s "$TEMPLATE" "$EBUILD"
if ! pkgdev manifest; then
    rm "$EBUILD"
    exit 1
fi

# Naming the paths leaves anything else that is staged out of the commit.
git add -- "$EBUILD" Manifest
git commit -m "Add $EBUILD" -- "$EBUILD" Manifest
