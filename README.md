# CARM

**ChromeOS Application & Repository Manager**

CARM is a Bash-based application manager for ChromeOS Linux environments.
Official package definitions are fetched from the CPKG catalog on GitHub when
needed; they are not installed with CARM.

## Install

Run this command from anywhere:

```bash
curl -fsSL https://raw.githubusercontent.com/slinkybuky/carm/main/carm-installer.sh | sudo bash
```

The installer puts the CARM manager files directly in `/usr/local/share/carm`,
excluding the package catalog.
`/usr/local/bin/carm` is a symlink to `/usr/local/share/carm/carm`; applications
and generated data live alongside the repository files in `apps/` and `lib/`.
It does not install applications.

For development, you can also clone the repository directly into
`/usr/local/share/carm` and use it without the installer:

```bash
sudo git clone https://github.com/slinkybuky/carm.git /usr/local/share/carm
sudo ln -s /usr/local/share/carm/carm /usr/local/bin/carm
```

The installed manager and `environment/` directory mirror the repository
layout. The repository's `catalog/` is only used as the remote source of
official packages; an installed manager fetches its package index and CPKG
files from GitHub, pinned to the same commit revision. CPKG files are Bash
shell assignments, so no extra parser or binary is needed. This uses GitHub
over HTTPS and does not provide independent cryptographic signatures for CPKG
files.

After installation, run:

```bash
carm doctor
```

CARM requires Bash, `curl`, `tar`, and `sha256sum`. Debian dependencies are
retrieved directly; APT is not used.

## Commands

```bash
carm
carm install <name|file.cpkg|url>
carm -v <command>            # verbose output for any command
carm -v install <package>    # show named steps and progress
carm uninstall <package>
carm uninstall                 # prompts to remove CARM and its managed apps
carm update
carm upgrade
carm list
carm search [query]
carm repo list
carm repo add /path/to/cpkg-folder
carm repo remove /path/to/cpkg-folder
carm info <package>
carm run <package> [args...]
carm rollback <package>
carm update catalog
carm doctor

<application-command>          # generated launcher, detached
carm <application-command>     # foreground/terminal launch
```

`carm uninstall` removes CARM-managed applications and versions, shared
libraries, generated launchers, and state. For a regular installation it also
removes the CARM files; when run from a Git checkout it leaves the checkout in
place. It runs each installed package's uninstall commands.

Pass `-v` immediately after `carm` to enable verbose output for any command,
for example, `carm -v info osu`, `carm -v doctor`, or `carm -v install osu`.
Install and uninstall commands show concise progress by default; verbose mode
adds details and progress indicators for long-running extraction and patch
steps. Verbose launch mode reports the executable, runtime environment, and
application exit status.

## CPKG packages

Official package files are stored in the repository's `catalog/<name>.cpkg`.
CARM discovers package names from the catalog filenames on GitHub and fetches
official package definitions directly when searching for, inspecting, or
installing a package.
You can also install from an added local repository, or provide a local file or
URL:

```bash
carm install osu
carm install ./my-app.cpkg
carm install https://example.com/my-app.cpkg
carm repo add ~/my-cpkg-packages
carm install my-local-app
```

The official GitHub repository always takes priority when the same package
name exists in both sources. Local repository folders are searched in the
order they were added. Adding a local repository requires an interactive
confirmation because CPKG files are shell code and install/uninstall hooks can
run with root privileges. Manage configured folders with `carm repo list`,
`carm repo add <folder>`, and `carm repo remove <folder>`.

CPKG definitions are simple Bash assignment files. The required assignments
are `CPKG_FORMAT_VERSION`, `CPKG_NAME`, `CPKG_VERSION`, `CPKG_DOWNLOAD_URL`,
`CPKG_FILENAME`, `CPKG_TYPE`, and
`CPKG_EXECUTABLE`. Optional scalar assignments include `CPKG_SHA256`,
`CPKG_EXTRACT_APPIMAGE`, `CPKG_LAUNCHER_NAME`, `CPKG_DESKTOP_NAME`,
`CPKG_TERMINAL`, `CPKG_CATEGORY`, `CPKG_ICON`, and `CPKG_COMPOSE_FILE`.
Dependencies, commands, arguments, and MIME types are Bash arrays:

```bash
CPKG_FORMAT_VERSION=1
CPKG_NAME="example"
CPKG_VERSION="1.0"
CPKG_DOWNLOAD_URL="https://example.com/example.AppImage"
CPKG_FILENAME="example.AppImage"
CPKG_TYPE="appimage"
CPKG_EXECUTABLE="example.AppImage"
CPKG_DEPENDENCIES=("libstdc++6")
CPKG_PATCH_COMMANDS=()
```

Use `CPKG_INSTALL_COMMANDS`, `CPKG_PATCH_COMMANDS`, and
`CPKG_UNINSTALL_COMMANDS` for shell commands. Each array item is one command;
multiline commands can be single-quoted array elements. `.cpkg` files are
shell code: only use files you trust. Install and patch commands run with
CARM's install privileges; uninstall commands run with the same privileges.
CARM asks before loading a directly supplied `.cpkg`; the official GitHub
repository and configured local repositories are treated as trusted sources.

`CPKG_DEPENDENCIES` lists Debian runtime package names (`libicu` resolves to the
current stable ICU runtime package). CARM downloads and verifies these packages
without APT, extracts shared libraries into a content-versioned
store under `/usr/local/share/carm/lib`, and reuses an existing copy when
another app needs the same package version. Each app adds only its declared
dependency directories to `LD_LIBRARY_PATH`. Shared libraries remain until
CARM is fully uninstalled.

Checksums are strongly recommended; CARM warns if the downloaded app has no
SHA-256.

AppImage `.cpkg` files can set `CPKG_EXTRACT_APPIMAGE=true` and point
`CPKG_EXECUTABLE` at `squashfs-root/AppRun` to extract the app into its managed
version directory instead of unpacking to a temporary directory on each launch.
The osu! `.cpkg` declares `libstdc++6` and Debian's ICU runtime as shared
dependencies, so those libraries are kept in CARM's shared store instead of
being duplicated in osu's app directory.

The osu! CPKG also removes the unsupported `dead_hamza` mappings from a
per-version copy of the system Compose file when present. Its launcher sets
`XCOMPOSEFILE` to that copy, avoiding xkbcommon warnings without modifying
system files. Updating `libxkbcommon` or the system X11 Compose data is the
system-wide fix; these warnings alone do not mean osu! failed to launch.

## Updates

Interactive invocations check GitHub for newer branch revisions at most once
every 15 minutes. If an update is available, CARM asks before downloading and
activating it. Network errors, timeouts, and non-interactive invocations are
silent. For direct Git checkouts, `carm update` uses `git pull --ff-only`;
archive installations refuse updates if local files have changed.

`carm update` updates the installed CARM manager files from `main`; package
definitions are fetched separately from GitHub when needed.
`carm update catalog` and `carm update apps` remain available as compatibility
aliases for updating the manager.

## Important initial limitations

- This is an initial scaffold, not yet a Chromebook-validated release.
- Package upgrades install the version declared by the selected repository.
- The first implementation keeps previous version directories, but cleanup policy and full transactional recovery still need additional testing.
- Desktop entry installation currently targets the invoking user's home; system-wide desktop integration and multi-user ownership need to be finalized.
- The bundled CRAS ALSA config is opt-in per package and must be validated on the target Modmium image before being enabled for real applications.
