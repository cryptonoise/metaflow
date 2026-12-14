#!/bin/bash
# MetaFlow: установка одной командой.
#   curl -fsSLO https://raw.githubusercontent.com/cryptonoise/metaflow/main/install.sh && bash install.sh
# Скрипт скачивает репозиторий в ./metaflow (рядом с собой), собирает приложение и запускает его.
set -euo pipefail

REPO="cryptonoise/metaflow"
BRANCH="main"
DIR="${PWD}/metaflow"

if ! command -v swift >/dev/null 2>&1; then
    echo "✗ Не найден Swift. Установите Xcode или выполните: xcode-select --install"
    exit 1
fi

echo "→ Скачиваю MetaFlow (${REPO})…"
TMP="$(mktemp -d)"
curl -fsSL "https://codeload.github.com/${REPO}/tar.gz/refs/heads/${BRANCH}" -o "${TMP}/metaflow.tgz"
mkdir -p "${DIR}"
tar xzf "${TMP}/metaflow.tgz" -C "${DIR}" --strip-components=1
rm -rf "${TMP}"

cd "${DIR}"
chmod +x build.sh
./build.sh

echo "✓ Папка проекта: ${DIR}"
