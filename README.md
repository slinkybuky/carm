# CARM

**ChromeOS Application & Repository Manager**

CARM is a Bash-based application manager for ChromeOS Linux environments. The manager and JSON package catalog live together on the `main` branch.

## Install

Run this command from anywhere:

```bash
curl -fsSL https://raw.githubusercontent.com/slinkybuky/carm/main/carm-installer.sh | sudo bash
```

The installer installs the CARM command, the `carm uninstall` helper, and
shared environment configuration. It does not install applications.

CARM installs its files under:

- `/usr/local/share/carm/repo` contains the `main` branch, including the JSON package catalog.

Installed applications remain under `/usr/local/share/carm/apps`; shared
runtime libraries are stored under `/usr/local/share/carm/lib`.

After installation, run:

```bash
carm doctor
```

CARM requires Bash, `curl`, `tar`, and `sha256sum`. The installer downloads a
pinned jq 1.8.2 binary for the system architecture and verifies its SHA-256;
it is stored in CARM's managed tools directory and removed by the uninstaller.
Debian dependencies are retrieved directly; APT is not used.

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

`carm uninstall` removes CARM, its managed applications and versions, shared
libraries, generated launchers, and CARM state. It runs each installed
package's uninstall commands; application data outside CARM-managed
directories is preserved.

Install and uninstall commands show concise progress by default. Pass `-v`
before the command (for example, `carm -v install osu`) or after the package
name (`carm install osu -v`) to show named steps, detailed output, and progress
indicators for long-running extraction and patch steps.

## Packages

Packages are JSON instruction files named `catalog/<name>.cpkg`. Install from
the catalog by name, or provide a local file or URL:

```bash
carm install osu
carm install ./my-app.cpkg
carm install https://example.com/my-app.cpkg
```

The required fields are `format_version`, `name`, `version`, `download_url`,
`filename`, `type`, and `executable`. Optional fields include `sha256`, `extract_appimage`, `dependencies`, `patch_commands`, and
`uninstall_commands`. For example:

```json
{
  "format_version": 1,
  "name": "example",
  "version": "1.0",
  "download_url": "https://example.com/example.AppImage",
  "filename": "example.AppImage",
  "type": "appimage",
  "executable": "example.AppImage",
  "dependencies": ["libstdc++6"],
  "patch_commands": []
}
```

`dependencies` lists Debian runtime package names (`libicu` resolves to the
current stable ICU runtime package). CARM downloads and verifies these packages
without APT, extracts shared libraries into a content-versioned
store under `/usr/local/share/carm/lib`, and reuses an existing copy when
another app needs the same package version. Each app adds only its declared
dependency directories to `LD_LIBRARY_PATH`. Shared libraries remain until
CARM is fully uninstalled.

Patch and uninstall commands are shell code run with CARM's install privileges.
Only install instruction files you trust. CARM displays and asks before running
shell commands from a directly supplied `.cpkg` file; catalog packages are
treated as trusted repository content. Checksums are strongly recommended;
CARM warns if the downloaded app has no SHA-256.

AppImage `.cpkg` files can set `"extract_appimage": true` and point
`"executable"` at `squashfs-root/AppRun` to extract the app into its managed
version directory instead of unpacking to a temporary directory on each launch.
The osu! `.cpkg` declares `libstdc++6` and Debian's ICU runtime as shared
dependencies, so those libraries are kept in CARM's shared store instead of
being duplicated in osu's app directory.

## Updates

Interactive invocations check GitHub for newer branch revisions at most once
every 15 minutes. If an update is available, CARM asks before downloading and
activating it. Network errors, timeouts, and non-interactive invocations are
silent. Updates are refused if local files in a managed snapshot have changed.

`carm update` updates the CARM and package catalog snapshot from `main`.
`carm update catalog` and `carm update apps` remain available as compatibility
aliases; they also update the `main` snapshot.

## Important initial limitations

- This is an initial scaffold, not yet a Chromebook-validated release.
- Package upgrades currently install the version declared in the checked-out `.cpkg`.
- The first implementation keeps previous version directories, but cleanup policy and full transactional recovery still need additional testing.
- Desktop entry installation currently targets the invoking user's home; system-wide desktop integration and multi-user ownership need to be finalized.
- The bundled CRAS ALSA config is opt-in per package and must be validated on the target Modmium image before being enabled for real applications.
