#!/usr/bin/env bash
set -Eeuo pipefail
BASE="${CARM_ROOT:-/usr/local/share/carm}"
BIN="${CARM_BIN_DIR:-/usr/local/bin}"
APPS="${CARM_APPS:-$BASE/apps}"
LIB_DIR="$BASE/lib"
TOOLS_DIR="$BASE/tools"
STATE="${CARM_STATE:-/var/lib/carm}"
LOCK="${CARM_LOCK:-$STATE/update.lock}"

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    printf 'Run this command with root privileges.\n' >&2
    exit 1
fi
for path in "$BASE" "$APPS" "$LIB_DIR" "$TOOLS_DIR" "$STATE"; do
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
        if [[ ! -x "$BIN/carm" ]]; then
            printf 'Cannot run package uninstall hooks; CARM command is missing: %s/carm\n' "$BIN" >&2
            exit 1
        fi
        "$BIN/carm" uninstall "$(basename -- "$app_dir")"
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
    USER_HOME="$(awk -F: -v user="$SUDO_USER" '$1 == user { print $6; exit }' /etc/passwd 2>/dev/null || true)"
    if [[ -n "$USER_HOME" ]]; then
        rm -f "$USER_HOME"/.local/share/applications/carm-*.desktop
    fi
fi
rm -f "$BIN/carm"
rm -rf "$BASE/repo" "$BASE/app-repo" "$BASE/environment" "$LIB_DIR" "$TOOLS_DIR"
rm -f "$BASE/carm-uninstaller.sh"
rm -rf "$STATE/cache" "$STATE/installed" "$STATE/tmp"
rm -f "$LOCK"
if [[ -d "$STATE" ]] && ! rmdir -- "$STATE"; then
    printf 'Left non-empty CARM state directory: %s\n' "$STATE" >&2
fi
if [[ -d "$APPS" ]] && ! rmdir -- "$APPS"; then
    printf 'Left non-empty application directory: %s\n' "$APPS" >&2
fi
printf 'CARM and its managed applications were removed.\n'
