#!/bin/bash
# MetaFlow: сборка и запуск одной командой:  ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

APP="build/MetaFlow.app"
ET_DIR="Resources/exiftool"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)
echo "▸ MetaFlow ${VERSION}"

# 1. ExifTool: всегда последняя версия с официального сайта
LATEST=$(curl -fsSL --max-time 15 https://exiftool.org/ver.txt 2>/dev/null | tr -d '[:space:]' || true)
if ! [[ "${LATEST}" =~ ^[0-9]+\.[0-9]+$ ]]; then LATEST=""; fi

INSTALLED=""
if [ -f "${ET_DIR}/exiftool" ]; then
    INSTALLED=$(perl "${ET_DIR}/exiftool" -ver 2>/dev/null || true)
fi

download_exiftool() {
    local tmp src=""
    tmp="$(mktemp -d)"
    if [ -n "${LATEST}" ]; then
        echo "→ Скачиваю ExifTool ${LATEST} с exiftool.org…"
        if curl -fsSL "https://exiftool.org/Image-ExifTool-${LATEST}.tar.gz" -o "${tmp}/et.tgz" \
            && tar xzf "${tmp}/et.tgz" -C "${tmp}"; then
            src="${tmp}/Image-ExifTool-${LATEST}"
        fi
    fi
    if [ -z "${src}" ] || [ ! -f "${src}/exiftool" ]; then
        echo "→ exiftool.org недоступен, беру официальный репозиторий ExifTool на GitHub…"
        curl -fsSL "https://codeload.github.com/exiftool/exiftool/tar.gz/refs/heads/master" -o "${tmp}/et.tgz"
        tar xzf "${tmp}/et.tgz" -C "${tmp}"
        src="${tmp}/exiftool-master"
    fi
    rm -rf "${ET_DIR}"
    mkdir -p Resources
    mv "${src}" "${ET_DIR}"
    rm -rf "${ET_DIR}/t" "${ET_DIR}/html" "${ET_DIR}/arg_files" "${ET_DIR}/build_geolocation" \
           "${ET_DIR}/build_tag_lookup" "${ET_DIR}/config_files" "${ET_DIR}/fmt_files" "${ET_DIR}/validate"
    rm -rf "${tmp}"
}

if [ -z "${INSTALLED}" ] || { [ -n "${LATEST}" ] && [ "${LATEST}" != "${INSTALLED}" ]; }; then
    download_exiftool
elif [ -z "${LATEST}" ]; then
    echo "! Не удалось проверить новую версию ExifTool, использую установленную ${INSTALLED}"
fi
echo "▸ ExifTool $(perl "${ET_DIR}/exiftool" -ver)"

# 2. Сборка
echo "→ Собираю…"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/MetaFlow"

# 3. Упаковка в .app
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "${BIN}" "${APP}/Contents/MacOS/MetaFlow"
cp Resources/Info.plist "${APP}/Contents/Info.plist"
cp -R "${ET_DIR}" "${APP}/Contents/Resources/exiftool"
chmod +x "${APP}/Contents/Resources/exiftool/exiftool"

# 4. Иконка из icon.png (квадратный PNG)
if [ -f icon.png ]; then
    ICONSET="build/AppIcon.iconset"
    rm -rf "${ICONSET}"; mkdir -p "${ICONSET}"
    for s in 16 32 128 256 512; do
        sips -z ${s} ${s} icon.png --out "${ICONSET}/icon_${s}x${s}.png" >/dev/null
        sips -z $((s*2)) $((s*2)) icon.png --out "${ICONSET}/icon_${s}x${s}@2x.png" >/dev/null
    done
    iconutil -c icns "${ICONSET}" -o "${APP}/Contents/Resources/AppIcon.icns"
    rm -rf "${ICONSET}"
fi

codesign --force --deep --sign - "${APP}" >/dev/null 2>&1 || true

echo "✓ Готово: ${APP}"
open "${APP}"
