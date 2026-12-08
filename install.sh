#!/usr/bin/env bash
set -Eeuo pipefail

SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_URL="${CARM_REPO_URL:-https://github.com/slinkybuky/carm.git}"
BASE="/usr/local/share/carm"
REPO="$BASE/repo"
BIN="/usr/local/bin"
STATE="/var/lib/carm"

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    if command -v sudo >/dev/null 2>&1; then
        exec sudo -E bash "$0" "$@"
    fi
    printf 'Run this installer as root (or install sudo).\n' >&2
    exit 1
fi

command -v git >/dev/null 2>&1 || { printf 'git is required.\n' >&2; exit 1; }
command -v curl >/dev/null 2>&1 || { printf 'curl is required.\n' >&2; exit 1; }

mkdir -p "$BASE" "$BIN" "$STATE" "$BASE/apps" "$BASE/environment"

if [[ -d "$SOURCE_DIR/.git" ]]; then
    if [[ -d "$REPO/.git" ]]; then
        printf 'CARM repository already exists at %s\n' "$REPO"
    else
        git clone "$SOURCE_DIR" "$REPO"
        if git -C "$SOURCE_DIR" remote get-url origin >/dev/null 2>&1; then
            git -C "$REPO" remote set-url origin "$(git -C "$SOURCE_DIR" remote get-url origin)"
        else
            git -C "$REPO" remote set-url origin "$REPO_URL"
        fi
    fi
else
    printf 'The installer must be run from a Git checkout of CARM.\n' >&2
    printf 'Clone the repository first, then run ./install.sh.\n' >&2
    exit 1
fi

chmod 0755 "$REPO/carm"
ln -sfn "$REPO/carm" "$BIN/carm"
cp "$REPO/environment/environment.sh" "$BASE/environment/environment.sh"
cp "$REPO/environment/asound.conf" "$BASE/environment/asound.conf"
chmod 0644 "$BASE/environment/environment.sh" "$BASE/environment/asound.conf"

printf '\nCARM installed.\n'
printf 'Run: carm doctor\n'
printf 'Repository: %s\n' "$REPO"
