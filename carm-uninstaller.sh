#!/usr/bin/env bash
set -Eeuo pipefail

BASE="${CARM_ROOT:-/usr/local/share/carm}"
BIN="${CARM_BIN_DIR:-/usr/local/bin}"
APPS="${CARM_APPS:-$BASE/apps}"
LIB_DIR="$BASE/lib"
STATE="${CARM_STATE:-/var/lib/carm}"
LOCK="${CARM_LOCK:-$STATE/update.lock}"

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    printf 'Run this command with root privileges.\n' >&2
    exit 1
fi
for path in "$BASE" "$APPS" "$LIB_DIR" "$STATE"; do
    if [[ -z "$path" || "$path" == "/" ]]; then
        printf 'Refusing to remove files from an unsafe CARM path: %s\n' "$path" >&2
        exit 1
    fi
done

printf 'This removes CARM and all CARM-managed applications, versions, and launchers.\n'
read -r -p 'Continue? [y/N] ' answer
[[ "${answer,,}" == y || "${answer,,}" == yes ]] || exit 0

if [[ -d "$APPS" ]]; then
    for app_dir in "$APPS"/*; do
        [[ -d "$app_dir" ]] || continue
        "$BASE/carm" uninstall "$(basename -- "$app_dir")"
    done
fi
for launcher in "$BIN"/*; do
    [[ -f "$launcher" ]] || continue
    if grep -q '^# CARM managed launcher$' "$launcher" 2>/dev/null; then
        rm -f -- "$launcher"
    fi
done

rm -f /root/.local/share/applications/carm-*.desktop
if [[ -n "${SUDO_USER:-}" ]]; then
    user_home="$(awk -F: -v user="$SUDO_USER" '$1 == user { print $6; exit }' /etc/passwd 2>/dev/null || true)"
    if [[ -n "$user_home" ]]; then
        rm -f "$user_home"/.local/share/applications/carm-*.desktop
    fi
fi
if [[ -L "$BIN/carm" && "$(readlink "$BIN/carm")" == "$BASE/carm" ]]; then
    rm -f "$BIN/carm"
elif [[ -f "$BIN/carm" ]] && grep -q '^# CARM managed command$' "$BIN/carm" 2>/dev/null; then
    rm -f "$BIN/carm"
fi

rm -rf -- "$APPS" "$LIB_DIR" "$BASE/tools" \
    "$STATE/cache" "$STATE/installed" "$STATE/tmp"
rm -f -- "$STATE/repos"
rm -f -- "$LOCK"
if [[ -d "$STATE" ]] && ! rmdir -- "$STATE"; then
    printf 'Left non-empty CARM state directory: %s\n' "$STATE" >&2
fi

if [[ ! -d "$BASE/.git" ]]; then
    rm -rf -- "$BASE/catalog"
    rm -rf -- "$BASE/catalog" "$BASE/environment" "$BASE/repo" "$BASE/app-repo" "$BASE/packages"
    rm -f -- "$BASE/carm" "$BASE/carm-installer.sh" "$BASE/carm-uninstaller.sh"
    rm -f -- "$BASE/README.md" "$BASE/.gitignore" "$BASE/.carm-revision" "$BASE/.carm-tree-hash"
    if [[ -d "$BASE" ]] && ! rmdir -- "$BASE"; then
        printf 'Left non-empty CARM directory: %s\n' "$BASE" >&2
    fi
fi
printf 'CARM and its managed applications were removed.\n'
