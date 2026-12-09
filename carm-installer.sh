#!/usr/bin/env bash
set -Eeuo pipefail

GITHUB_REPO="${CARM_GITHUB_REPO:-slinkybuky/carm}"
BASE="${CARM_ROOT:-/usr/local/share/carm}"
BIN="${CARM_BIN_DIR:-/usr/local/bin}"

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
    command -v "$tool" >/dev/null 2>&1 || {
        printf '%s is required to install CARM.\n' "$tool" >&2
        exit 1
    }
done
if [[ -z "$BASE" || "$BASE" == "/" ]]; then
    printf 'Refusing to install CARM into an unsafe path: %s\n' "$BASE" >&2
    exit 1
fi
mkdir -p "$BASE" "$BIN"
BASE="$(cd -- "$BASE" && pwd -P)"
BIN="$(cd -- "$BIN" && pwd -P)"

TEMP_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/carm-install.XXXXXX")"
trap 'rm -rf -- "$TEMP_ROOT"' EXIT

printf 'Checking the CARM revision...\n'
curl --fail --location --silent --show-error --retry 2 --connect-timeout 10 --max-time 30 \
    "https://api.github.com/repos/$GITHUB_REPO/commits/main" -o "$TEMP_ROOT/revision.json"
REVISION="$(sed -n 's/^[[:space:]]*"sha":[[:space:]]*"\([0-9a-f]\{40\}\)".*/\1/p' "$TEMP_ROOT/revision.json" | head -n 1)"
[[ "$REVISION" =~ ^[0-9a-f]{40}$ ]] || {
    printf 'Could not determine the main branch revision.\n' >&2
    exit 1
}

printf 'Downloading the CARM repository files...\n'
curl --fail --location --silent --show-error --retry 2 --connect-timeout 10 --max-time 120 \
    "https://codeload.github.com/$GITHUB_REPO/tar.gz/$REVISION" -o "$TEMP_ROOT/carm.tar.gz"
mkdir "$TEMP_ROOT/source"
tar -xzf "$TEMP_ROOT/carm.tar.gz" --strip-components=1 -C "$TEMP_ROOT/source"
if [[ ! -f "$TEMP_ROOT/source/carm" ||
      ! -f "$TEMP_ROOT/source/carm-uninstaller.sh" ||
      ! -d "$TEMP_ROOT/source/catalog" ||
      ! -f "$TEMP_ROOT/source/environment/environment.sh" ||
      ! -f "$TEMP_ROOT/source/environment/asound.conf" ]]; then
    printf 'The downloaded CARM files are incomplete.\n' >&2
    exit 1
fi

CARM_ROOT="$BASE" CARM_NO_AUTO_UPDATE=1 \
    bash "$TEMP_ROOT/source/carm" __bootstrap_jq >/dev/null

if [[ -e "$BIN/carm" || -L "$BIN/carm" ]] &&
   ! { [[ -L "$BIN/carm" &&
         ( "$(readlink "$BIN/carm")" == "$BASE/carm" ||
           "$(readlink "$BIN/carm")" == "$BASE/repo/carm" ) ]] ||
       grep -q '^# CARM managed command$' "$BIN/carm" 2>/dev/null; }; then
    printf 'Refusing to overwrite an unrelated command: %s/carm\n' "$BIN" >&2
    exit 1
fi

cp -a "$TEMP_ROOT/source/." "$BASE/"
chmod 0755 "$BASE/carm" "$BASE/carm-installer.sh" "$BASE/carm-uninstaller.sh"
chmod 0644 "$BASE/environment/environment.sh" "$BASE/environment/asound.conf"
rm -f -- "$BASE/carm-cpkg.py"
rm -rf -- "$BASE/repo" "$BASE/app-repo" "$BASE/packages"
printf '%s\n' "$REVISION" > "$BASE/.carm-revision"
(
    cd "$BASE"
    find . \( -path './apps' -o -path './lib' -o -path './tools' -o -path './.git' \) \
        -prune -o -type f ! -name .carm-revision ! -name .carm-tree-hash -print0 |
        sort -z | xargs -0 sha256sum | sha256sum | awk '{print $1}'
) > "$BASE/.carm-tree-hash"

LINK="$BIN/.carm-link.$$"
ln -s "$BASE/carm" "$LINK"
mv -Tf "$LINK" "$BIN/carm"

printf '\nCARM installed successfully.\n'
printf 'Run: carm doctor\n'
printf 'Manager files: %s\n' "$BASE"
printf 'Uninstaller:   %s/carm-uninstaller.sh\n' "$BASE"
