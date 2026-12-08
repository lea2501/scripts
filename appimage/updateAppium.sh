#!/bin/bash

set -euo pipefail

case "$(uname -s):$(uname -m)" in
    Linux:x86_64) arch=x86_64 ;;
    Linux:aarch64|Linux:arm64) arch=arm64 ;;
    *) echo '[ERROR] Plataforma no admitida por Appium Inspector.' >&2; exit 1 ;;
esac

readonly applications_dir="$HOME/Applications"
mkdir -p -- "$applications_dir"

verify_asset() {
    local path=$1 size=$2 digest=$3 actual
    [[ -f $path && ! -L $path && $(stat -c %s -- "$path") == "$size" ]] || return 1
    [[ -n $digest ]] || return 0
    [[ $digest =~ ^sha256:[[:xdigit:]]{64}$ ]] || return 1
    actual=$(sha256sum < "$path") || return 1
    [[ ${actual%% *} == "${digest#sha256:}" ]]
}

install_latest() (
    local repo=$1 pattern=$2 asset name url size digest target temp
    if ! asset=$(curl -fsSL --retry 3 "https://api.github.com/repos/$repo/releases/latest" |
        jq -er --arg pattern "$pattern" '
            [.assets[] | select(.name | test($pattern))]
            | if length == 1 then
                .[0] | [.name, .browser_download_url, .size, (.digest // "")] | @tsv
              else error("se esperaba exactamente una AppImage compatible") end'); then
        echo "[ERROR] No se pudo seleccionar la AppImage de $repo." >&2
        exit 1
    fi
    IFS=$'\t' read -r name url size digest <<< "$asset"
    target="$applications_dir/$name"

    if verify_asset "$target" "$size" "$digest"; then
        echo "Ya actualizado: $name"
        exit 0
    fi

    temp=$(mktemp "$applications_dir/.appium-download.XXXXXX")
    trap 'rm -f -- "$temp"' EXIT
    echo "Descargando $name..."
    curl -fSL --retry 3 -o "$temp" "$url"
    if ! verify_asset "$temp" "$size" "$digest"; then
        echo "[ERROR] No se pudo verificar la descarga de $name." >&2
        exit 1
    fi
    chmod 0755 -- "$temp"
    mv -fT -- "$temp" "$target"
    echo "Instalado: $target"
)

install_latest appium/appium-inspector "^Appium-Inspector-[0-9][0-9A-Za-z.+-]*-linux-${arch}\\.AppImage\$"

# Appium Server GUI es independiente y solo tiene AppImage para x86_64.
if [[ $arch == x86_64 ]]; then
    install_latest appium/appium-desktop '^Appium-Server-GUI-linux-[0-9][0-9A-Za-z.+-]*\.AppImage$'
fi
