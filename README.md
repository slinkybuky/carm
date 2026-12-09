# CARM

**ChromeOS Application & Repository Manager**

CARM is a Bash-based application manager for ChromeOS Linux environments. The manager and CPKG package catalog live together on the `main` branch.

## Install

Run this command from anywhere:

```bash
curl -fsSL https://raw.githubusercontent.com/slinkybuky/carm/main/carm-installer.sh | sudo bash
```

The installer puts the repository files directly in `/usr/local/share/carm`.
`/usr/local/bin/carm` is a symlink to `/usr/local/share/carm/carm`; applications
and generated data live alongside the repository files in `apps/` and `lib/`.
It does not install applications.

You can also clone the repository directly into `/usr/local/share/carm` and
use it without the installer:

```bash
sudo git clone https://github.com/slinkybuky/carm.git /usr/local/share/carm
sudo ln -s /usr/local/share/carm/carm /usr/local/bin/carm
```

The scripts and `catalog/` and `environment/` directories have the same layout
as the Git repository. CPKG files are Bash shell assignments, so no extra
parser or binary is needed.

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
carm -v install <package>    # show named steps and progress
carm uninstall <package>
carm uninstall                 # prompts to remove CARM and its managed apps
carm update
carm upgrade
carm list
carm search [query]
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

Install and uninstall commands show concise progress by default. Pass `-v`
before the command (for example, `carm -v install osu`) or after the package
name (`carm install osu -v`) to show named steps, detailed output, and progress
indicators for long-running extraction and patch steps.

## CPKG packages

Package definitions are simple Bash assignment files named
`catalog/<name>.cpkg`. Install from the catalog by name, or provide a local
file or URL:

```bash
carm install osu
carm install ./my-app.cpkg
carm install https://example.com/my-app.cpkg
```

The required assignments are `CPKG_FORMAT_VERSION`, `CPKG_NAME`,
`CPKG_VERSION`, `CPKG_DOWNLOAD_URL`, `CPKG_FILENAME`, `CPKG_TYPE`, and
`CPKG_EXECUTABLE`. Optional scalar assignments include `CPKG_SHA256`,
`CPKG_EXTRACT_APPIMAGE`, `CPKG_LAUNCHER_NAME`, `CPKG_DESKTOP_NAME`,
`CPKG_TERMINAL`, `CPKG_CATEGORY`, and `CPKG_ICON`. Dependencies, commands,
arguments, and MIME types are Bash arrays:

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
CARM asks before loading a directly supplied `.cpkg`; catalog files are
trusted as part of the repository.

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

## Updates

Interactive invocations check GitHub for newer branch revisions at most once
every 15 minutes. If an update is available, CARM asks before downloading and
activating it. Network errors, timeouts, and non-interactive invocations are
silent. For direct Git checkouts, `carm update` uses `git pull --ff-only`;
archive installations refuse updates if local files have changed.

`carm update` updates the CARM files and package catalog from `main`.
`carm update catalog` and `carm update apps` remain available as compatibility
aliases; they update the same CARM directory.

## Important initial limitations

- This is an initial scaffold, not yet a Chromebook-validated release.
- Package upgrades currently install the version declared in the checked-out `.cpkg`.
- The first implementation keeps previous version directories, but cleanup policy and full transactional recovery still need additional testing.
- Desktop entry installation currently targets the invoking user's home; system-wide desktop integration and multi-user ownership need to be finalized.
- The bundled CRAS ALSA config is opt-in per package and must be validated on the target Modmium image before being enabled for real applications.
