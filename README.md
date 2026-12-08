# CARM

**ChromeOS Application & Repository Manager**

CARM is a Bash-based application manager for Modmium/ChromeOS Linux environments. The manager and package recipes live in one Git repository.

## Install

Run this command from anywhere:

```bash
curl -fsSL https://raw.githubusercontent.com/slinkybuky/carm/main/install.sh | sudo bash
```

The installer automatically:

- Downloads the latest CARM repository from GitHub.
- Downloads the independent `apps` application catalog branch.
- Installs Git if it is missing.
- Installs CARM under `/usr/local/share/carm/repo`.
- Creates the `/usr/local/bin/carm` command.
- Installs the shared environment and ALSA configuration files.
- Preserves existing application data and state when reinstalling.

CARM uses two independent checkouts of this repository:

- `/usr/local/share/carm/repo` tracks the `main` branch.
- `/usr/local/share/carm/app-repo` tracks the `apps` branch.

Installed applications remain under `/usr/local/share/carm/apps`, independent
of both repository checkouts.

After installation, run:

```bash
carm doctor
```

## Commands

```bash
carm
carm install <package>
carm uninstall <package>
carm uninstall                 # prompts to uninstall CARM itself
carm update
carm upgrade
carm list
carm search [query]
carm info <package>
carm run <package> [args...]
carm rollback <package>
carm update apps
carm doctor

<application-command>          # generated launcher, detached
carm <application-command>     # foreground/terminal launch
```

## Package recipes

See `packages/README.md` and `examples/example-package.sh`.

Package recipes are executable Bash code and must be treated as trusted code. Only install packages from repositories you trust. Checksums are strongly recommended; CARM warns when a package has no SHA-256 value.

## Updates

Interactive invocations silently attempt a short `git fetch`. If the configured upstream branch has a fast-forward update, CARM asks whether to update. Network errors, timeouts, non-fast-forward changes, and non-interactive invocations are silent.

`carm update` updates the CARM `main` checkout. `carm update apps` updates the
independent application catalog `apps` checkout.

## Important initial limitations

- This is an initial scaffold, not yet a Chromebook-validated release.
- Package upgrades currently install the version declared in the checked-out recipe.
- The first implementation keeps previous version directories, but cleanup policy and full transactional recovery still need additional testing.
- Desktop entry installation currently targets the invoking user's home; system-wide desktop integration and multi-user ownership need to be finalized.
- The bundled CRAS ALSA config is opt-in per package and must be validated on the target Modmium image before being enabled for real applications.
