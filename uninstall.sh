#!/usr/bin/env bash
set -Eeuo pipefail
if [[ ${EUID:-$(id -u)} -ne 0 ]]; then
    printf 'Run as root.\n' >&2
    exit 1
fi
printf 'This removes CARM itself, not installed applications.\n'
read -r -p 'Continue? [y/N] ' answer
[[ "${answer,,}" == y || "${answer,,}" == yes ]] || exit 0
for launcher in /usr/local/bin/*; do
    [[ -f "$launcher" ]] || continue
    if grep -q '^# CARM managed launcher$' "$launcher" 2>/dev/null; then
        rm -f -- "$launcher"
    fi
done
rm -f /root/.local/share/applications/carm-*.desktop
if [[ -n "${SUDO_USER:-}" ]]; then
    USER_HOME="$(getent passwd "$SUDO_USER" | awk -F: '{print $6}')"
    rm -f "$USER_HOME"/.local/share/applications/carm-*.desktop
fi
rm -f /usr/local/bin/carm
rm -rf /usr/local/share/carm/repo /usr/local/share/carm/app-repo /usr/local/share/carm/environment
printf 'CARM manager removed. Application files and launchers were preserved.\n'
