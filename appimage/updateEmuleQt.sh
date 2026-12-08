#!/bin/bash

set -euo pipefail

readonly RELEASES_URL='https://github.com/ModderMule/emule-qt/releases'
readonly APPLICATIONS_DIR="$HOME/Applications"
readonly DESTINATION="$APPLICATIONS_DIR/eMuleQt.AppImage"

if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]]; then
    echo '[ERROR] Este instalador requiere Linux x86_64.' >&2
    exit 1
fi

# Resolver la etiqueta sin consumir la cuota de la API de GitHub.
release_url=$(curl -fsSL --retry 3 -o /dev/null -w '%{url_effective}' "$RELEASES_URL/latest")
tag=${release_url#"$RELEASES_URL/tag/"}
if [[ ! $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "[ERROR] No se pudo determinar la última versión de eMule Qt: $release_url" >&2
    exit 1
fi

asset="eMuleQt-$tag-linux-x86_64.AppImage"
download_url="$RELEASES_URL/download/$tag"
checksums=$(curl -fsSL --retry 3 "$download_url/SHA256SUMS.txt")
expected=$(awk -v asset="$asset" '{ sub(/\r$/, "") } $2 == asset { print $1 }' <<< "$checksums")
if [[ ! $expected =~ ^[0-9a-fA-F]{64}$ ]]; then
    echo "[ERROR] No se encontró un SHA-256 válido para $asset." >&2
    exit 1
fi

verify() {
    local actual
    actual=$(sha256sum < "$1") || return 1
    [[ ${actual%% *} == "${expected,,}" ]]
}

if [[ -f $DESTINATION && ! -L $DESTINATION ]] && verify "$DESTINATION"; then
    chmod +x -- "$DESTINATION"
    echo "[OK] eMule Qt $tag ya está actualizado: $DESTINATION"
    exit 0
fi

mkdir -p -- "$APPLICATIONS_DIR"
workdir=$(mktemp -d "$APPLICATIONS_DIR/.emuleqt-update.XXXXXX")
trap 'rm -rf -- "$workdir"' EXIT

echo "Descargando $asset..."
curl -fSL --retry 3 -o "$workdir/$asset" "$download_url/$asset"
if ! verify "$workdir/$asset"; then
    echo '[ERROR] El SHA-256 no coincide. No se reemplazó la AppImage anterior.' >&2
    exit 1
fi

chmod 0755 -- "$workdir/$asset"
mv -fT -- "$workdir/$asset" "$DESTINATION"
echo "[OK] eMule Qt $tag instalado y verificado: $DESTINATION"
