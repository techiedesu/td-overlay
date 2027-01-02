# Packages built from source: Go, Rust, Node

Read this before writing or changing an ebuild that compiles something. The worked examples are in
this repo: `net-vpn/netbird` (Go, optionally with a pnpm frontend), `dev-util/act` (plain Go),
`net-wireless/termtastic` (Rust), `net-print/niimliberator` (.NET).

## Where the dependencies come from

Portage cuts off the network in every phase of a release ebuild. A live ebuild (`PROPERTIES=live`,
set by `git-r3.eclass`) may use it, but only in `src_unpack`.

|Language|Release|`9999`|
|---|---|---|
|Rust|`CRATES`, `GIT_CRATES` and the licenses from `pycargoebuild`; the crates are in the Manifest|`cargo_live_src_unpack`|
|Go|dependency tarball, or `RESTRICT="network-sandbox"`, see below|`go-module_live_vendor`, or the same as the release|
|pnpm, npm|no eclass; the same two ways|install from the lock file in `src_unpack`|

The way `::gentoo` prefers for Go is a dependency tarball that the maintainer builds and hosts
([guide](https://wiki.gentoo.org/wiki/Writing_go_Ebuilds)). `EGO_SUM` is deprecated. This overlay
has nowhere to host them, and the daily update could not publish them, so it downloads instead:

- `RESTRICT="network-sandbox"` in the release branch only. A live ebuild does not need it.
- Download everything in `src_unpack`, and only what a lock file with hashes pins: `go.sum`,
  `pnpm-lock.yaml` with `--frozen-lockfile`. The Manifest covers the lock file as part of the sources.
- The restriction opens the network for the whole build, so forbid downloads in `src_compile`:
  `local -x GOPROXY=off`.
- The token is Portage's own. `restrict-allowed` in `metadata/layout.conf` permits it here.

What is lost: a build needs the network, and breaks if a module disappears from the proxy.

## One file for the release and 9999

The newest release is the real file, `<pn>-9999.ebuild` a symlink to it, and `[[ ${PV} == 9999 ]]`
selects the source, `KEYWORDS` and the version string. Then the live ebuild cannot fall behind.
Look up what upstream calls a development build: NetBird treats `dev-<commit>` as one and offers no
update to it.

## Go

- `ego list -deps <package> >/dev/null` downloads only what the package needs; `ego mod download`
  takes the modules of the whole repository, servers and tests included. Give it the build tags of
  the real build.
- Do not call `go-module_src_unpack` after an own unpack: it unpacks `${A}` again, into the current
  directory. Call `go-env_set_compile_environment` (and inherit `go-env`).
- A package with `//go:embed` does not load until the embedded directory exists, `go list` included.
- A tool out of a dependency (`wails3`) is built in that module's own directory, from
  `go list -m -f '{{.Dir}}'`. There its own `go.sum` applies, and a `replace` is respected.
- Use upstream's `CGO_ENABLED`, tags and `-X` from `.goreleaser.yaml`. The linker strips nothing
  else: leave `-s -w` out, Portage does it.
- `LICENSE` lists every linked module, not the project alone. They are in the binary:
  `go version -m <binary>`, the texts in `${WORKDIR}/go-mod`.

## Node

- pnpm is not in `::gentoo`. It is one JavaScript file, so take the version of `packageManager`
  from the npm registry in `SRC_URI` and start it with `node`. Without
  `pnpm_config_pm_on_fail=ignore` it replaces itself with the version the project asks for.
- `--ignore-scripts`: nobody reviewed the install scripts of a few hundred packages.
- `HOME="${T}"`, otherwise the sandbox stops it.
- Bundled fonts and libraries belong to `LICENSE`, under the USE flag that builds the frontend.

## Before committing

- Build every state of each USE flag and the live ebuild; `pkgcheck` does not build.
- Read the build log for `QA Notice` and `warning:`. Fix what comes from the packaging. Deprecation
  warnings from upstream's code are upstream's: do not hide them with flags.
- Run the program as an ordinary user. A daemon and its client have to agree on the socket: the
  NetBird of `gentoo-zh` started, and no client could reach it.
- Test files written by `ebuild` belong to root, and a Manifest that is not world-readable breaks
  the `portage` user: new files have to be 0644.
