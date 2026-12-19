#!/bin/bash
# MetaFlow: установка одной командой.
#   curl -fsSLO https://raw.githubusercontent.com/cryptonoise/metaflow/main/macos/install.sh && bash install.sh
# Скрипт скачивает репозиторий в ./metaflow (рядом с собой), собирает приложение и запускает его.
set -euo pipefail

REPO="cryptonoise/metaflow"
BRANCH="main"
DIR="${PWD}/metaflow"

BRAILLE=(⠋ ⠙ ⠹ ⠸ ⠼ ⠴ ⠦ ⠧ ⠇ ⠏)
COLORS=(45 51 87 123 159 195 159 123 87 51)
trap 'printf "\033[?25h"' EXIT INT TERM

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

if ! command -v swift >/dev/null 2>&1; then
    echo "✗ Не найден Swift. Установите Xcode или выполните: xcode-select --install"
    exit 1
fi

fetch_repo() {
    local tmp
    tmp="$(mktemp -d)"
    curl -fsSL "https://codeload.github.com/${REPO}/tar.gz/refs/heads/${BRANCH}" -o "${tmp}/metaflow.tgz"
    mkdir -p "${DIR}"
    tar xzf "${tmp}/metaflow.tgz" -C "${DIR}" --strip-components=1
    rm -rf "${tmp}"
}

spin_run "Скачиваю MetaFlow (${REPO})" fetch_repo

cd "${DIR}/macos"
chmod +x build.sh
./build.sh

echo "✓ Папка проекта: ${DIR}"
