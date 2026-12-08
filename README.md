# CARM

**ChromeOS Application & Repository Manager**

CARM is a Bash-based application manager for Modmium/ChromeOS Linux environments.
The manager and package recipes live in one Git repository.

## Install

```bash
git clone https://github.com/slinkybuky/carm.git
cd carm
./install.sh
```

The installer places the managed repository in `/usr/local/share/carm/repo`
and creates `/usr/local/bin/carm`.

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
carm doctor

<application-command>          # generated launcher, detached
carm <application-command>     # foreground/terminal launch
```

## Package recipes

See `packages/README.md` and `examples/example-package.sh`.

Package recipes are executable Bash code and must be treated as trusted code.
Only install packages from repositories you trust. Checksums are strongly
recommended; CARM warns when a package has no SHA-256 value.

## Updates

Interactive invocations silently attempt a short `git fetch`. If the configured
upstream branch has a fast-forward update, CARM asks whether to update. Network
errors, timeouts, non-fast-forward changes, and non-interactive invocations are
silent. `carm update` performs an explicit repository update.

## Important initial limitations

- This is an initial scaffold, not yet a Chromebook-validated release.
- Package upgrades currently install the version declared in the checked-out recipe.
- The first implementation keeps previous version directories, but cleanup policy
  and full transactional recovery still need additional testing.
- Desktop entry installation currently targets the invoking user's home; system-wide
  desktop integration and multi-user ownership need to be finalized.
- The bundled CRAS ALSA config is opt-in per package and must be validated on the
  target Modmium image before being enabled for real applications.
