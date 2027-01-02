---
name: update-ebuilds
description: Bump packages of this Gentoo overlay to new upstream versions — check what is outdated, run scripts/update-ebuilds.sh, judge a changed payload, decide between a symlink and a new ebuild, fix a red "update ebuilds" workflow, and register a new package for automatic updates. Use for "update the overlay", "bump <package>", a version check, or a failed update run.
---

# Updating ebuilds

`scripts/update-ebuilds.sh` does the routine part; this is about what it leaves to you. For writing
ebuilds see `skill://gentoo-ebuild`.

```sh
scripts/update-ebuilds.sh --check      # versions only, changes nothing
scripts/update-ebuilds.sh [<package>]  # package, validate, one commit per package; never pushes
scripts/update-in-container.sh         # the same without Gentoo or root, and what CI runs
```

The package has to be free of uncommitted changes. The install test uses `sudo`; where that is
impossible, use the container.

## When a package "needs attention"

| Message | Meaning | What to do |
| --- | --- | --- |
| `the payload has changed` | Files or linked libraries differ from the previous version | Judge the diff, see below |
| `ebuild install failed` | The recipe does not fit the new archive | New ebuild |
| `cannot find out the upstream version` | The version URL is gone or the network is down | Repeat; then fix `upstream_release` |
| `unexpected upstream version` | The naming scheme has changed | Fix `parse_release` |
| `no update source` | A package was added without one | Add it to `upstream_release` |
| `uncommitted changes, skipped` | Somebody is working on it | Commit or ask, do not discard |

A failed package is restored to its committed state, so start from a clean tree.

## Judging a changed payload

A build that succeeds proves little for a prebuilt package. Two real cases, both of which built
without an error and did not start:

- `discord-canary` 1.0.2600 added `launcher.conf`, which the ebuild did not install.
- `claude-desktop` 20.x links against `libpipewire-0.3.so.0`, which was not in `RDEPEND`.

So for every line of the diff:

- `> library X`: find the package that owns it (`equery belongs`) and add it to `RDEPEND`, unless the
  current list already has it.
- `< library X`: drop the dependency if nothing else uses it, `dlopen` included (`strings`).
- `> file X`: is it installed? Trees that are moved whole take it along, `doexe`/`doins` lists do not.
- `< file X`: does `src_prepare` or `src_install` mention it?

If nothing has to change: `scripts/update-ebuilds.sh --accept-changes <package>`.

Otherwise copy the newest real ebuild to the new version and edit the copy. Later versions become
symlinks to it. Never change an ebuild that older versions are symlinked to in a way that breaks
them. Then run `pkgdev manifest`, `scripts/test-ebuilds.sh <package>` and a test installation, start the
program if the user agrees, and commit as `Add <P>.ebuild`.

## Registering a package

1. `upstream_release`: print the newest upstream version. Prefer what the vendor's own updater reads
   (apt `Packages`, `latest.json`); `github_latest` for GitHub releases.
2. `parse_release`: only if the tag is more than `v` and the version, or if the ebuild repeats a build
   stamp (`MY_BUILD` of `keybase-bin`).
3. Built from source: add it to the `case` in `update` that skips the payload comparison.
4. If its `BDEPEND` has tools outside `@system`, add them to `scripts/update-in-container.sh`.

`scripts/update-ebuilds.sh --check <package>` has to report it as up to date.

## Things to know

- `net-print/niimliberator` goes through `scripts/create-niimliberator-new-release.sh`, which collects the
  NuGet list and needs the .NET SDK. The container has none, so CI only reports a new release.
- `net-vpn/netbird` is built there without `USE=gui`, which would need WebKitGTK. After a new release build
  it once with the flag; if `packageManager` in `client/ui/frontend/package.json` changed, set `PNPM_PV`.
- Updating the repo does not update the system: see "Deploy to the installed clone" in
  `skill://gentoo-ebuild`.
