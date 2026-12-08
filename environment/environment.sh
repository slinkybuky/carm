#!/usr/bin/env bash
for _carm_var in WAYLAND_DISPLAY DISPLAY XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS; do
    [[ -n "${!_carm_var:-}" ]] && export "$_carm_var"
done
unset _carm_var

if [[ "${CARM_USE_ALSA_CONFIG:-0}" == "1" ]]; then
    export ALSA_CONFIG_PATH="${CARM_ENV_DIR:-/usr/local/share/carm/environment}/asound.conf"
fi
