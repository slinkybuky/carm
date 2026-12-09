# CARM

**ChromeOS Application & Repository Manager**

CARM is a Bash-based application manager for ChromeOS Linux environments. The manager and package recipes live together on the `main` branch.

## Install

Run this command from anywhere:

```bash
curl -fsSL https://raw.githubusercontent.com/slinkybuky/carm/main/carm-installer.sh | sudo bash
```

The installer installs the CARM command, the `carm uninstall` helper, and
shared environment configuration. It does not install applications.

CARM installs its files under:

- `/usr/local/share/carm/repo` contains the `main` branch, including package recipes.

Installed applications, when configured, remain under
`/usr/local/share/carm/apps`.

After installation, run:

```bash
carm doctor
```

## Commands

```bash
carm
carm install <package>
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

`carm uninstall` removes CARM, its managed applications and versions, generated
launchers, and CARM state. It runs each installed package's uninstall commands;
application data outside CARM-managed directories is preserved.

Install and uninstall commands show concise progress by default. Pass `-v`
before the command (for example, `carm -v install osu`) or after the package
name (`carm install osu -v`) to show named steps, detailed output, and progress
indicators for long-running extraction and patch steps.

## Package recipes

Recipes are stored in `packages/<name>/package.sh`.

Package recipes are executable Bash code and must be treated as trusted code. Only install packages from repositories you trust. Checksums are strongly recommended; CARM warns when a package has no SHA-256 value.

AppImage recipes can set `PKG_APPIMAGE_EXTRACT=true` and point
`PKG_EXECUTABLE` at `squashfs-root/AppRun` to extract the app into its managed
version directory instead of unpacking to a temporary directory on each launch.
The osu! recipe retrieves `libstdc++6` and the matching Debian ICU runtime
directly from Debian's package site, checks each package against Debian's
published SHA-256, and bundles their libraries in the app directory. This does
not use APT or install dependencies system-wide.

Shared patch commands can be added to `packages/global-patches.sh` in the
`CARM_GLOBAL_PATCH_COMMANDS` array. CARM runs them for every package before
that package's `PKG_PATCH_COMMANDS`; commands receive `APP_NAME`, `APP_VERSION`,
and `APP_DIR` in their environment.

## Updates

Interactive invocations check GitHub for newer branch revisions at most once
every 15 minutes. If an update is available, CARM asks before downloading and
activating it. Network errors, timeouts, and non-interactive invocations are
silent. Updates are refused if local files in a managed snapshot have changed.

`carm update` updates the CARM and package-recipe snapshot from `main`.
`carm update catalog` and `carm update apps` remain available as compatibility
aliases; they also update the `main` snapshot.

## Important initial limitations

- This is an initial scaffold, not yet a Chromebook-validated release.
- Package upgrades currently install the version declared in the checked-out recipe.
- The first implementation keeps previous version directories, but cleanup policy and full transactional recovery still need additional testing.
- Desktop entry installation currently targets the invoking user's home; system-wide desktop integration and multi-user ownership need to be finalized.
- The bundled CRAS ALSA config is opt-in per package and must be validated on the target Modmium image before being enabled for real applications.
