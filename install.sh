#!/usr/bin/env bash
set -Eeuo pipefail

REPO_URL="${CARM_REPO_URL:-https://github.com/slinkybuky/carm.git}"
BRANCH="${CARM_BRANCH:-main}"

BASE="/usr/local/share/carm"
REPO="$BASE/repo"
BIN="/usr/local/bin"
STATE="/var/lib/carm"
TEMP_REPO="$BASE/.repo-install"

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    printf 'Run with root privileges:\n'
    printf 'curl -fsSL https://raw.githubusercontent.com/slinkybuky/carm/main/install.sh | sudo bash\n'
    exit 1
fi

install_git() {
    command -v git >/dev/null 2>&1 && return 0

    printf 'Git is missing. Installing it...\n'

    if command -v apt-get >/dev/null 2>&1; then
        apt-get update
        apt-get install -y git
    elif command -v pacman >/dev/null 2>&1; then
        pacman -Sy --noconfirm git
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y git
    elif command -v zypper >/dev/null 2>&1; then
        zypper --non-interactive install git
    elif command -v apk >/dev/null 2>&1; then
        apk add git
    else
        printf 'Could not identify a supported package manager to install Git.\n' >&2
        exit 1
    fi
}

command -v curl >/dev/null 2>&1 || {
    printf 'curl is required to bootstrap the installer.\n' >&2
    exit 1
}

install_git

mkdir -p "$BASE" "$BIN" "$STATE" "$BASE/apps" "$BASE/environment"

cleanup() {
    rm -rf "$TEMP_REPO"
}
trap cleanup EXIT

printf 'Downloading CARM from GitHub...\n'

rm -rf "$TEMP_REPO"

git clone \
    --depth 1 \
    --branch "$BRANCH" \
    "$REPO_URL" \
    "$TEMP_REPO"

if [[ ! -f "$TEMP_REPO/carm" || ! -f "$TEMP_REPO/environment/environment.sh" ]]; then
    printf 'The downloaded repository is missing required CARM files.\n' >&2
    exit 1
fi

chmod 0755 "$TEMP_REPO/carm"

if [[ -d "$REPO" ]]; then
    BACKUP="$BASE/.repo-backup"
    rm -rf "$BACKUP"
    mv "$REPO" "$BACKUP"

    if ! mv "$TEMP_REPO" "$REPO"; then
        mv "$BACKUP" "$REPO"
        exit 1
    fi

    rm -rf "$BACKUP"
else
    mv "$TEMP_REPO" "$REPO"
fi

ln -sfn "$REPO/carm" "$BIN/carm"

cp "$REPO/environment/environment.sh" "$BASE/environment/environment.sh"
cp "$REPO/environment/asound.conf" "$BASE/environment/asound.conf"

chmod 0644 \
    "$BASE/environment/environment.sh" \
    "$BASE/environment/asound.conf"

printf '\nCARM installed successfully.\n'
printf 'Run: carm doctor\n'
printf 'Repository: %s\n' "$REPO"
