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
        case "$(uname -m)" in
            x86_64) deb_arch=amd64 ;;
            aarch64|arm64) deb_arch=arm64 ;;
            armv7l|armv8l) deb_arch=armhf ;;
            i386|i486|i586|i686) deb_arch=i386 ;;
            ppc64le) deb_arch=ppc64el ;;
            riscv64|s390x) deb_arch="$(uname -m)" ;;
            *)
                printf "Unsupported architecture for Debian libstdc++6: %s\n" "$(uname -m)" >&2
                exit 1
                ;;
        esac

        dependency_dir="$APP_DIR/.debian-dependencies"
        mkdir -p "$dependency_dir"
        download_extract_deb() {
            package="$1"
            package_dir="$dependency_dir/$package"
            mkdir -p "$package_dir"
            page="$package_dir/download.html"
            curl --fail --location --silent --show-error --retry 2 --connect-timeout 15 \
                "https://packages.debian.org/stable/$deb_arch/$package/download" -o "$page"
            if ! deb_path="$(grep -Eo "pool/main/[^\" ]+\\.deb" "$page" | head -n 1)"; then
                printf "Could not find the Debian %s package for %s\n" "$package" "$deb_arch" >&2
                exit 1
            fi
            if ! expected_sha="$(grep -Eo "[[:xdigit:]]{64}" "$page" | head -n 1)"; then
                printf "Could not find the Debian %s package SHA-256 checksum\n" "$package" >&2
                exit 1
            fi
            [[ "$expected_sha" =~ ^[[:xdigit:]]{64}$ ]] ||
                { printf "Invalid Debian %s package SHA-256 checksum\n" "$package" >&2; exit 1; }

            deb="$package_dir/package.deb"
            curl --fail --location --show-error --retry 2 --connect-timeout 15 --progress-bar \
                "https://deb.debian.org/debian/$deb_path" -o "$deb"
            actual_sha="$(sha256sum "$deb")"
            actual_sha="${actual_sha%% *}"
            [[ "$actual_sha" == "$expected_sha" ]] ||
                { printf "Debian %s package checksum mismatch\n" "$package" >&2; exit 1; }

            package_extract_dir="$package_dir/extracted"
            mkdir -p "$package_extract_dir"
            if command -v dpkg-deb >/dev/null 2>&1; then
                dpkg-deb -x "$deb" "$package_extract_dir"
            elif command -v dd >/dev/null 2>&1; then
                archive_offset=8
                data_member=""
                while :; do
                    header="$(dd if="$deb" bs=1 skip="$archive_offset" count=58 2>/dev/null)"
                    [[ "${#header}" -eq 58 ]] || break
                    member_name="${header:0:16}"
                    member_name="${member_name%% *}"
                    member_name="${member_name%/}"
                    member_size="${header:48:10}"
                    member_size="${member_size// /}"
                    [[ "$member_size" =~ ^[0-9]+$ ]] || break
                    if [[ "$member_name" =~ ^data\.tar\.(xz|zst|gz|bz2)$ ]]; then
                        data_member="$member_name"
                        dd if="$deb" of="$package_dir/$data_member" bs=1 \
                            skip="$((archive_offset + 60))" count="$member_size" 2>/dev/null
                        break
                    fi
                    archive_offset=$((archive_offset + 60 + member_size + member_size % 2))
                done
                [[ -n "$data_member" ]] ||
                    { printf "No supported data archive in Debian %s package\n" "$package" >&2; exit 1; }
                case "$data_member" in
                    data.tar.xz) tar -xJf "$package_dir/$data_member" -C "$package_extract_dir" ;;
                    data.tar.zst) tar --zstd -xf "$package_dir/$data_member" -C "$package_extract_dir" ;;
                    data.tar.gz) tar -xzf "$package_dir/$data_member" -C "$package_extract_dir" ;;
                    data.tar.bz2) tar -xjf "$package_dir/$data_member" -C "$package_extract_dir" ;;
                esac
            else
                printf "Extracting Debian packages requires dpkg-deb or dd\n" >&2
                exit 1
            fi
        }

        download_extract_deb libstdc++6
        extract_dir="$package_extract_dir"
        libstdc="$(find "$extract_dir/usr/lib" -name libstdc++.so.6 -print -quit 2>/dev/null || true)"
        [[ -n "$libstdc" ]] ||
            { printf "libstdc++.so.6 was not found in the Debian package\n" >&2; exit 1; }
        mkdir -p "$APP_DIR/lib"
        cp -L -- "$libstdc" "$APP_DIR/lib/libstdc++.so.6"

        icu_metadata="$dependency_dir/icu-metadata.html"
        curl --fail --location --silent --show-error --retry 2 --connect-timeout 15 \
            "https://packages.debian.org/stable/$deb_arch/libicu-dev" -o "$icu_metadata"
        if ! icu_package="$(grep -Eo "href=\"/[^\"]+/$deb_arch/libicu[0-9]+\"" "$icu_metadata" |
            head -n 1 | sed -E "s|.*/(libicu[0-9]+)\"|\\1|")"; then
            printf "Could not determine the Debian ICU runtime package for %s\n" "$deb_arch" >&2
            exit 1
        fi
        [[ "$icu_package" =~ ^libicu[0-9]+$ ]] ||
            { printf "Invalid Debian ICU runtime package name\n" >&2; exit 1; }
        download_extract_deb "$icu_package"
        icu_extract_dir="$package_extract_dir"
        while IFS= read -r -d "" library; do
            cp -a -- "$library" "$APP_DIR/lib/"
        done < <(find "$icu_extract_dir/usr/lib" \( -type f -o -type l \) \
            -name "libicu*.so*" -print0)
        for library in libicuuc.so libicui18n.so libicudata.so; do
            compgen -G "$APP_DIR/lib/$library.*" >/dev/null ||
                { printf "Debian ICU package is missing %s\n" "$library" >&2; exit 1; }
        done
        chmod 0755 "$APP_DIR/lib"
        rm -rf -- "$dependency_dir"
    '
)
PKG_ENV=("LD_LIBRARY_PATH=$APP_DIR/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}")
