#!/bin/bash
# MetaFlow: сборка и запуск одной командой:  ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

APP="build/MetaFlow.app"
ET_DIR="Resources/exiftool"
VERSION=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)

# ---------- Анимация в консоли (шрифт Брайля) ----------
BRAILLE=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
COLORS=(45 51 87 123 159 195 159 123 87 51)
trap 'printf "\033[?25h"' EXIT INT TERM

# spin_run "Описание" команда аргументы…  — запускает команду под анимацией.
# Если команда упала, показывает её вывод целиком.
spin_run() {
    local label="$1"; shift
    local log; log="$(mktemp "${TMPDIR:-/tmp}/metaflow.XXXXXX")"
    if [ ! -t 1 ]; then
        echo "→ ${label}"
        "$@" >"${log}" 2>&1 || { cat "${log}"; rm -f "${log}"; return 1; }
        rm -f "${log}"; return 0
    fi
    "$@" >"${log}" 2>&1 &
    local pid=$! i=0 start=${SECONDS}
    printf '\033[?25l'
    while kill -0 "${pid}" 2>/dev/null; do
        printf '\r\033[38;5;%sm%s\033[0m %s \033[2m%ss\033[0m\033[K' \
            "${COLORS[$((i % 10))]}" "${BRAILLE[$((i % 10))]}" "${label}" "$((SECONDS - start))"
        i=$((i + 1))
        sleep 0.08
    done
    local rc=0
    wait "${pid}" || rc=$?
    printf '\r\033[K\033[?25h'
    if [ "${rc}" -eq 0 ]; then
        echo "✓ ${label} ($((SECONDS - start)) с)"
        rm -f "${log}"
    else
        echo "✗ ${label}"
        cat "${log}"
        rm -f "${log}"
        return "${rc}"
    fi
}

echo "▸ MetaFlow ${VERSION}"

# ---------- 1. ExifTool: последняя версия с GitHub ----------
latest_exiftool_tag() {
    local tags=""
    # git ls-remote не упирается в лимиты GitHub API
    if command -v git >/dev/null 2>&1; then
        tags="$(git ls-remote --tags --refs https://github.com/exiftool/exiftool.git 2>/dev/null \
            | sed 's|.*refs/tags/||' || true)"
    fi
    if [ -z "${tags}" ]; then
        tags="$(curl -fsSL --max-time 20 "https://api.github.com/repos/exiftool/exiftool/tags?per_page=100" 2>/dev/null \
            | grep -o '"name": *"[^"]*"' | sed 's/.*"\([^"]*\)"$/\1/' || true)"
    fi
    printf '%s\n' "${tags}" \
        | grep -E '^[0-9]+\.[0-9]+$' \
        | sort -t. -k1,1n -k2,2n \
        | tail -1
}

download_exiftool() {
    local tmp src
    tmp="$(mktemp -d)"
    if [ -n "${LATEST}" ]; then
        curl -fsSL "https://codeload.github.com/exiftool/exiftool/tar.gz/refs/tags/${LATEST}" -o "${tmp}/et.tgz"
        tar xzf "${tmp}/et.tgz" -C "${tmp}"
        src="${tmp}/exiftool-${LATEST}"
    else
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

LATEST="$(latest_exiftool_tag || true)"
INSTALLED=""
if [ -f "${ET_DIR}/exiftool" ]; then
    INSTALLED="$(perl "${ET_DIR}/exiftool" -ver 2>/dev/null || true)"
fi

if [ -z "${INSTALLED}" ] || { [ -n "${LATEST}" ] && [ "${LATEST}" != "${INSTALLED}" ]; }; then
    spin_run "Скачиваю ExifTool ${LATEST:-(master)} с GitHub" download_exiftool
elif [ -z "${LATEST}" ]; then
    echo "! GitHub недоступен, использую установленный ExifTool ${INSTALLED}"
fi
echo "▸ ExifTool $(perl "${ET_DIR}/exiftool" -ver)"

# ---------- 2. Сборка ----------
spin_run "Собираю MetaFlow" swift build -c release
BIN="$(swift build -c release --show-bin-path)/MetaFlow"

# ---------- 3. Упаковка в .app ----------
rm -rf "${APP}"
mkdir -p "${APP}/Contents/MacOS" "${APP}/Contents/Resources"
cp "${BIN}" "${APP}/Contents/MacOS/MetaFlow"
cp Resources/Info.plist "${APP}/Contents/Info.plist"
cp -R "${ET_DIR}" "${APP}/Contents/Resources/exiftool"
chmod +x "${APP}/Contents/Resources/exiftool/exiftool"

# ---------- 4. Иконка из icon.png (квадратный PNG) ----------
make_icon() {
    local iconset="build/AppIcon.iconset" s
    rm -rf "${iconset}"; mkdir -p "${iconset}"
    for s in 16 32 128 256 512; do
        sips -z ${s} ${s} icon.png --out "${iconset}/icon_${s}x${s}.png" >/dev/null
        sips -z $((s*2)) $((s*2)) icon.png --out "${iconset}/icon_${s}x${s}@2x.png" >/dev/null
    done
    iconutil -c icns "${iconset}" -o "${APP}/Contents/Resources/AppIcon.icns"
    rm -rf "${iconset}"
}
if [ -f icon.png ]; then
    spin_run "Делаю иконку" make_icon
fi

spin_run "Подписываю приложение" codesign --force --deep --sign - "${APP}" || true

echo "✓ Готово: ${APP}"
open "${APP}"
