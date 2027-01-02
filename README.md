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

Of a package and its `-bin` variant only one can be installed; `-bin` needs no compiler. The Discord packages install a launcher that downloads the client into `~/.config`.

## Installation

```bash
eselect repository add td git https://github.com/techiedesu/td-overlay.git
emaint sync -r td
```

Packages are keyworded `~amd64`, so allow the ones you want:

```bash
echo 'app-office/obsidian ~amd64' >> /etc/portage/package.accept_keywords/td
emerge --ask app-office/obsidian::td
```

Proprietary ones also need their license in `/etc/portage/package.license`.

## Development

```bash
scripts/update-ebuilds.sh --check   # what is outdated
scripts/update-ebuilds.sh           # package, test and commit new versions
scripts/test-ebuilds.sh             # syntax and pkgcheck
scripts/lint.sh --fix               # format and lint
```

CI looks for new versions every day and pushes those that pass the tests. Conventions are in [AGENTS.md](AGENTS.md).

Found a problem? Open an [issue](https://github.com/techiedesu/td-overlay/issues) here, not with Gentoo or the authors of the program.
