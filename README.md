# td overlay

[![pkgcheck](https://github.com/techiedesu/td-overlay/actions/workflows/pkgcheck.yml/badge.svg)](https://github.com/techiedesu/td-overlay/actions/workflows/pkgcheck.yml)
[![update ebuilds](https://github.com/techiedesu/td-overlay/actions/workflows/update-ebuilds.yml/badge.svg)](https://github.com/techiedesu/td-overlay/actions/workflows/update-ebuilds.yml)

A personal [Gentoo](https://www.gentoo.org/) overlay, mostly of desktop programs that upstream ships only as binaries.

## Packages

| Package | What it is | Built from |
| --- | --- | --- |
| `app-crypt/keybase-bin` | Keybase client, KBFS and GUI | upstream `.deb` |
| `app-misc/claude-desktop` | Claude desktop application | upstream `.deb` |
| `app-office/obsidian` | Markdown knowledge base | upstream `.deb` |
| `dev-util/act`, `dev-util/act-bin` | Runs GitHub Actions locally | source, upstream binary |
| `media-sound/navibeat` | Client for Navidrome and OpenSubsonic servers; `9999` installs the newest signed build | upstream AppImage or `.deb` |
| `net-im/discord` | Discord, stable channel | upstream launcher |
| `net-im/discord-canary` | Discord, canary channel | upstream launcher |
| `net-im/discord-canary-prerelease-patched-electron-bin` | Discord Canary on a [patched Electron](https://github.com/discord-patched-electron/discord-patched-electron) | upstream launcher |
| `net-print/niimliberator`, `net-print/niimliberator-bin` | Printing to the Niimbot B21 Pro | source, upstream binary |
| `net-vpn/netbird`, `net-vpn/netbird-bin` | Client of the NetBird mesh VPN; `USE=gui` adds the desktop client | source, upstream `.deb` |
| `net-wireless/termtastic`, `net-wireless/termtastic-bin` | Console client for Meshtastic radios | source, upstream binary |

Packages in pairs install the same program; the `-bin` one needs no compiler. Only one of the two can be installed.

The Discord packages install only a launcher. It downloads the client into `~/.config` on first start, and Portage does not manage that copy.

## Installation

```bash
eselect repository add td git https://github.com/techiedesu/td-overlay.git
emaint sync -r td
```

Most packages are keyworded `~amd64`, so allow the ones you want:

```bash
echo 'app-office/obsidian ~amd64' >> /etc/portage/package.accept_keywords/td
emerge --ask app-office/obsidian::td
```

Proprietary packages also need their license in `/etc/portage/package.license`; `emerge` names it when it refuses to install one.

## Maintenance

### Updates

```bash
scripts/update-ebuilds.sh --check                 # what is outdated
scripts/update-ebuilds.sh                         # package, validate and commit everything new
scripts/update-ebuilds.sh net-im/discord-canary   # only this package
scripts/update-in-container.sh                    # the same in a Gentoo container, needs only docker
```

Each new version passes `pkgcheck`, a comparison of its files and libraries with the previous version, and a test installation before it is committed. If the contents have changed, the script shows the difference and leaves the package alone: it may need a new dependency or a change in the ebuild. When it does not, repeat the run with `--accept-changes <package>`.

The `update ebuilds` workflow does this every day and pushes what has passed to `master`. A failed run means that some package needs a look.

### A new package

1. Write the ebuild and `metadata.xml`, then run `pkgdev manifest` in the package directory.
2. Add its upstream to `upstream_release` in `scripts/update-ebuilds.sh`.
3. Run `scripts/test-ebuilds.sh`: script and ebuild syntax, then `pkgcheck` with the policy from `metadata/pkgcheck.conf`. CI runs the same.
4. Run `scripts/lint.sh --fix`: it formats scripts and ebuilds and lints the rest.

Conventions and known traps are in [AGENTS.md](AGENTS.md), which is also what coding agents read.

## Problems

Please open an [issue](https://github.com/techiedesu/td-overlay/issues) here rather than reporting to Gentoo or to the authors of the program.
