#!/usr/bin/env python3
import json
import re
import sys
from urllib.parse import urlparse


def fail(message):
    print(f"carm: invalid .cpkg file: {message}", file=sys.stderr)
    raise SystemExit(2)


def string_field(data, key, required=False, default=""):
    value = data.get(key, default)
    if not isinstance(value, str) or "\0" in value:
        fail(f"{key} must be a string")
    if "\n" in value or "\r" in value:
        fail(f"{key} must not contain line breaks")
    if required and not value.strip():
        fail(f"{key} is required")
    return value


def string_list(data, key, pattern=None):
    value = data.get(key, [])
    if not isinstance(value, list):
        fail(f"{key} must be an array")
    for item in value:
        if not isinstance(item, str) or "\0" in item or not item:
            fail(f"{key} must contain non-empty strings")
        if pattern and not re.fullmatch(pattern, item):
            fail(f"invalid value in {key}: {item}")
    return value


def main(path):
    try:
        with open(path, encoding="utf-8") as source:
            data = json.load(source)
    except (OSError, UnicodeError, json.JSONDecodeError) as error:
        fail(str(error))
    if not isinstance(data, dict):
        fail("top level must be an object")

    allowed = {
        "format_version", "name", "version", "description", "download_url",
        "filename", "type", "executable", "sha256", "extract_appimage",
        "launcher_name", "desktop_name", "icon", "terminal", "category",
        "mime_types", "dependencies", "patch_commands", "uninstall_commands",
        "arguments",
    }
    unknown = sorted(set(data) - allowed)
    if unknown:
        fail(f"unknown field(s): {', '.join(unknown)}")
    if type(data.get("format_version")) is not int or data["format_version"] != 1:
        fail("format_version must be 1")

    name = string_field(data, "name", required=True)
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._+-]*", name):
        fail("name contains unsupported characters")
    version = string_field(data, "version", required=True)
    description = string_field(data, "description")
    download_url = string_field(data, "download_url", required=True)
    parsed_url = urlparse(download_url)
    if parsed_url.scheme not in ("http", "https") or not parsed_url.netloc:
        fail("download_url must be an http or https URL")
    filename = string_field(data, "filename", required=True)
    if filename in (".", "..") or "/" in filename or "\\" in filename:
        fail("filename must be a simple file name")
    package_type = string_field(data, "type", required=True)
    if package_type not in ("appimage", "archive", "file"):
        fail("type must be appimage, archive, or file")
    executable = string_field(data, "executable", required=True)
    if executable.startswith("/") or any(part in ("", ".", "..") for part in executable.split("/")):
        fail("executable must be a safe relative path")
    sha256 = string_field(data, "sha256")
    if sha256 and not re.fullmatch(r"[0-9a-fA-F]{64}", sha256):
        fail("sha256 must contain exactly 64 hexadecimal characters")

    extract_appimage = data.get("extract_appimage", False)
    terminal = data.get("terminal", False)
    if not isinstance(extract_appimage, bool) or not isinstance(terminal, bool):
        fail("extract_appimage and terminal must be booleans")
    if extract_appimage and package_type != "appimage":
        fail("extract_appimage is only valid for appimage packages")
    launcher_name = string_field(data, "launcher_name", default=name)
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._+-]*", launcher_name):
        fail("launcher_name contains unsupported characters")
    desktop_name = string_field(data, "desktop_name", default=name)
    icon = string_field(data, "icon")
    if icon and (
        icon.startswith("/")
        or any(part in ("", ".", "..") for part in icon.split("/"))
    ):
        fail("icon must be a safe relative path")
    category = string_field(data, "category", default="Utility")
    dependencies = string_list(data, "dependencies", r"[a-z0-9][a-z0-9+.-]*")
    patch_commands = string_list(data, "patch_commands")
    uninstall_commands = string_list(data, "uninstall_commands")
    arguments = string_list(data, "arguments")
    mime_types = string_list(
        data, "mime_types", r"[A-Za-z0-9][A-Za-z0-9.+-]*/[A-Za-z0-9][A-Za-z0-9.+-]*"
    )

    fields = [
        name, version, description, download_url, filename, package_type,
        executable, launcher_name, desktop_name, sha256,
        str(extract_appimage).lower(), str(terminal).lower(), icon, category,
        str(len(dependencies)), *dependencies,
        str(len(patch_commands)), *patch_commands,
        str(len(uninstall_commands)), *uninstall_commands,
        str(len(arguments)), *arguments,
        str(len(mime_types)), *mime_types,
    ]
    sys.stdout.buffer.write(b"".join(value.encode("utf-8") + b"\0" for value in fields))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        fail("usage: carm-cpkg.py <manifest>")
    main(sys.argv[1])
