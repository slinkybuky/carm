#!/usr/bin/env bash
for _carm_var in WAYLAND_DISPLAY DISPLAY XDG_RUNTIME_DIR DBUS_SESSION_BUS_ADDRESS; do
    [[ -n "${!_carm_var:-}" ]] && export "$_carm_var"
done
unset _carm_var

if [[ "${CARM_USE_ALSA_CONFIG:-0}" == "1" ]]; then
    if [[ -f "${CARM_ENV_DIR:-/usr/local/share/carm/environment}/asound.conf" ]]; then
        export ALSA_CONFIG_PATH="${CARM_ENV_DIR:-/usr/local/share/carm/environment}/asound.conf"
        pcm_plugin=""
        ctl_plugin=""
        for candidate in \
            /root/cras-plugins/libasound_module_pcm_cras.so \
            /usr/local/lib/alsa-lib/libasound_module_pcm_cras.so \
            /usr/lib/alsa-lib/libasound_module_pcm_cras.so \
            /usr/lib/x86_64-linux-gnu/alsa-lib/libasound_module_pcm_cras.so \
            /lib/x86_64-linux-gnu/alsa-lib/libasound_module_pcm_cras.so; do
            [[ -f "$candidate" ]] && pcm_plugin="$candidate" && break
        done
        for candidate in \
            /root/cras-plugins/libasound_module_ctl_cras.so \
            /usr/local/lib/alsa-lib/libasound_module_ctl_cras.so \
            /usr/lib/alsa-lib/libasound_module_ctl_cras.so \
            /usr/lib/x86_64-linux-gnu/alsa-lib/libasound_module_ctl_cras.so \
            /lib/x86_64-linux-gnu/alsa-lib/libasound_module_ctl_cras.so; do
            [[ -f "$candidate" ]] && ctl_plugin="$candidate" && break
        done
        if [[ -n "$pcm_plugin" && -n "$ctl_plugin" ]]; then
            generated="${XDG_RUNTIME_DIR:-/tmp}/carm-asound-${UID:-$(id -u)}.conf"
            if [[ -d "$(dirname -- "$generated")" ]] && cat > "$generated" <<EOF
</usr/share/alsa/alsa.conf>

pcm_type.cras {
    lib "$pcm_plugin"
}

pcm.cras {
    type cras
}

pcm.!default {
    type cras
}

ctl_type.cras {
    lib "$ctl_plugin"
}

ctl.cras {
    type cras
}

ctl.!default {
    type cras
}
EOF
            then
                export ALSA_CONFIG_PATH="$generated"
            fi
        fi
        unset pcm_plugin ctl_plugin candidate generated
    fi
fi
