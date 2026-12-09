#!/usr/bin/env bash
set -Eeuo pipefail

GITHUB_REPO="${CARM_GITHUB_REPO:-slinkybuky/carm}"
BASE="${CARM_ROOT:-/usr/local/share/carm}"
REPO="$BASE/repo"
ENV_DIR="$BASE/environment"
BIN="${CARM_BIN_DIR:-/usr/local/bin}"
STATE="${CARM_STATE:-/var/lib/carm}"
TEMP_ROOT=""
BACKUP_ROOT=""
HAD_REPO=0
HAD_ENV=0
INSTALLED_REPO=0
INSTALLED_ENV=0
ACTIVATING=0
COMMITTED=0

if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    printf 'Run with root privileges:\n'
    printf 'curl -fsSL https://raw.githubusercontent.com/slinkybuky/carm/main/carm-installer.sh | sudo bash\n'
    exit 1
fi

if [[ ! "$GITHUB_REPO" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then
    printf 'Invalid GitHub repository: %s\n' "$GITHUB_REPO" >&2
    exit 1
fi

for tool in curl tar sha256sum; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf '%s is required to install CARM.\n' "$tool" >&2
        exit 1
    fi
done

get_revision() {
    local branch="$1" response revision status
    response="$(mktemp "$TEMP_ROOT/revision.XXXXXX")"
    status="$(curl --location --silent --show-error --connect-timeout 5 --max-time 10 \
        --output "$response" --write-out '%{http_code}' \
        "https://api.github.com/repos/$GITHUB_REPO/commits/$branch")" || {
        rm -f -- "$response"
        return 1
    }
    if [[ "$status" == 404 || "$status" == 422 ]]; then
        rm -f -- "$response"
        return 2
    fi
    if [[ "$status" != 200 ]]; then
        rm -f -- "$response"
        return 1
    fi
    revision="$(sed -n 's/^[[:space:]]*"sha":[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p' "$response" |
        head -n 1)"
    rm -f -- "$response"
    [[ "$revision" =~ ^[0-9a-f]{40}$ ]] || return 1
    printf '%s\n' "$revision"
}

download_branch() {
    local branch="$1" destination="$2" revision="$3" archive
    archive="$TEMP_ROOT/$branch.tar.gz"
    printf 'Downloading the CARM snapshot...\n'
    curl --fail --location --silent --show-error --retry 2 --connect-timeout 10 --max-time 120 \
        "https://codeload.github.com/$GITHUB_REPO/tar.gz/$revision" -o "$archive"
    mkdir -p "$destination"
    tar -xzf "$archive" --strip-components=1 -C "$destination"
    printf '%s\n' "$revision" > "$destination/.carm-revision"
    (
        cd "$destination"
        find . -type f ! -name .carm-revision ! -name .carm-tree-hash -print0 |
            sort -z | xargs -0 sha256sum | sha256sum | awk '{print $1}'
    ) > "$destination/.carm-tree-hash"
}

cleanup() {
    local status=$?
    if (( ! COMMITTED && ACTIVATING )); then
        if [[ -n "$BACKUP_ROOT" && -d "$BACKUP_ROOT" ]]; then
            if (( HAD_REPO )) && [[ -e "$BACKUP_ROOT/repo" || -L "$BACKUP_ROOT/repo" ]]; then
                rm -rf "$REPO"
                mv "$BACKUP_ROOT/repo" "$REPO"
            elif (( ! HAD_REPO && INSTALLED_REPO )); then
                rm -rf "$REPO"
            fi
            if (( HAD_ENV )) && [[ -e "$BACKUP_ROOT/environment" || -L "$BACKUP_ROOT/environment" ]]; then
                rm -rf "$ENV_DIR"
                mv "$BACKUP_ROOT/environment" "$ENV_DIR"
            elif (( ! HAD_ENV && INSTALLED_ENV )); then
                rm -rf "$ENV_DIR"
            fi
        fi
    fi
    [[ -n "$TEMP_ROOT" ]] && rm -rf "$TEMP_ROOT"
    if (( COMMITTED )) && [[ -n "$BACKUP_ROOT" ]]; then rm -rf "$BACKUP_ROOT"; fi
    if (( ! COMMITTED && ! ACTIVATING )) && [[ -n "$BACKUP_ROOT" ]]; then rm -rf "$BACKUP_ROOT"; fi
    exit "$status"
}
trap cleanup EXIT

mkdir -p "$BASE" "$BIN" "$STATE"
TEMP_ROOT="$(mktemp -d "$BASE/.repo-install.XXXXXX")"
BACKUP_ROOT="$(mktemp -d "$BASE/.repo-backup.XXXXXX")"

printf 'Checking the CARM revision...\n'
MAIN_REVISION="$(get_revision main)" || {
    printf 'Could not retrieve the main branch revision from GitHub.\n' >&2
    exit 1
}
download_branch main "$TEMP_ROOT/main-source" "$MAIN_REVISION"

if [[ ! -f "$TEMP_ROOT/main-source/carm" ||
      ! -f "$TEMP_ROOT/main-source/carm-uninstaller.sh" ||
      ! -d "$TEMP_ROOT/main-source/catalog" ||
      ! -f "$TEMP_ROOT/main-source/environment/environment.sh" ||
      ! -f "$TEMP_ROOT/main-source/environment/asound.conf" ]]; then
    printf 'The downloaded main branch snapshot is missing required CARM files.\n' >&2
    exit 1
fi

CARM_ROOT="$BASE" CARM_NO_AUTO_UPDATE=1 \
    bash "$TEMP_ROOT/main-source/carm" __bootstrap_jq >/dev/null

mkdir "$TEMP_ROOT/repo"
cp -a "$TEMP_ROOT/main-source/." "$TEMP_ROOT/repo/"
chmod 0755 "$TEMP_ROOT/repo/carm" "$TEMP_ROOT/repo/carm-uninstaller.sh"
cp "$TEMP_ROOT/repo/carm" "$TEMP_ROOT/carm-command"
chmod 0755 "$TEMP_ROOT/carm-command"
printf '%s\n' "$MAIN_REVISION" > "$TEMP_ROOT/repo/.carm-revision"
(
    cd "$TEMP_ROOT/repo"
    find . -type f ! -name .carm-revision ! -name .carm-tree-hash -print0 |
        sort -z | xargs -0 sha256sum | sha256sum | awk '{print $1}'
) > "$TEMP_ROOT/repo/.carm-tree-hash"
mkdir -p "$TEMP_ROOT/environment"
cp "$TEMP_ROOT/main-source/environment/environment.sh" "$TEMP_ROOT/environment/environment.sh"
cp "$TEMP_ROOT/main-source/environment/asound.conf" "$TEMP_ROOT/environment/asound.conf"
chmod 0644 "$TEMP_ROOT/environment/"*

if [[ -e "$BIN/carm" || -L "$BIN/carm" ]]; then
    if ! { [[ -L "$BIN/carm" && "$(readlink "$BIN/carm")" == "$REPO/carm" ]] ||
           grep -q '^# CARM managed command$' "$BIN/carm" 2>/dev/null; }; then
        printf 'Refusing to overwrite an existing command: %s/carm\n' "$BIN" >&2
        exit 1
    fi
fi

ACTIVATING=1
if [[ -e "$REPO" || -L "$REPO" ]]; then mv "$REPO" "$BACKUP_ROOT/repo"; HAD_REPO=1; fi
if [[ -e "$ENV_DIR" || -L "$ENV_DIR" ]]; then mv "$ENV_DIR" "$BACKUP_ROOT/environment"; HAD_ENV=1; fi

mv "$TEMP_ROOT/repo" "$REPO"
INSTALLED_REPO=1
mv "$TEMP_ROOT/environment" "$ENV_DIR"
INSTALLED_ENV=1
mv -f "$TEMP_ROOT/carm-command" "$BIN/carm"
COMMITTED=1

printf '\nCARM installed successfully.\n'
printf 'Run: carm doctor\n'
printf 'Manager snapshot: %s\n' "$REPO"
printf 'Uninstaller:      %s/carm-uninstaller.sh\n' "$REPO"
