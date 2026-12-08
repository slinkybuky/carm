PKG_NAME="osu"
PKG_VERSION="2026.1117.0-lazer"
PKG_DESCRIPTION="osu! rhythm game"
PKG_URL="https://github.com/ppy/osu/releases/latest/download/osu.AppImage"
PKG_FILENAME="osu.AppImage"
PKG_TYPE="appimage"
PKG_APPIMAGE_EXTRACT=true
PKG_EXECUTABLE="squashfs-root/AppRun"
PKG_LAUNCHER_NAME="osu"
PKG_DESKTOP_NAME="osu!"
PKG_CATEGORY="Game"
PKG_INSTALL_COMMANDS=(
    '
        cd "$APP_DIR"
        if ! apt-get download libstdc++6; then
            printf "Refreshing Debian package indexes before retrying...\n"
            apt-get update
            apt-get download libstdc++6
        fi
    '
    '
        deb="$(find "$APP_DIR" -maxdepth 1 -name "libstdc++6_*.deb" -print -quit)"
        [[ -n "$deb" ]] || { printf "libstdc++6 package was not downloaded\n" >&2; exit 1; }
        extract_dir="$(mktemp -d "$APP_DIR/.libstdc.XXXXXX")"
        dpkg-deb -x "$deb" "$extract_dir"
        libstdc="$(find "$extract_dir/usr/lib" -name libstdc++.so.6 -print -quit)"
        [[ -n "$libstdc" ]] || { printf "libstdc++.so.6 was not found in the Debian package\n" >&2; exit 1; }
        mkdir -p "$APP_DIR/lib"
        cp -L -- "$libstdc" "$APP_DIR/lib/libstdc++.so.6"
        chmod 0755 "$APP_DIR/lib"
        chmod 0644 "$APP_DIR/lib/libstdc++.so.6"
        rm -rf -- "$extract_dir" "$deb"
    '
)
PKG_ENV=("LD_LIBRARY_PATH=$APP_DIR/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}")
