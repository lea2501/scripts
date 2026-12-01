#!/usr/bin/env bash
# Install/update the latest official BrowserStack Local binary (Linux x64).
set -euo pipefail

if [[ $EUID -eq 0 ]]; then
  echo 'Run as your normal user, without sudo.' >&2
  exit 1
fi
if [[ $(uname -s) != Linux || $(uname -m) != x86_64 ]]; then
  echo 'This installer requires Linux x86_64.' >&2
  exit 1
fi
for cmd in curl unzip sha256sum awk mktemp install mv; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Missing dependency: $cmd (install curl, unzip, coreutils and mawk)." >&2
    exit 1
  fi
done

mkdir -p "$HOME/bin"
# Stage on the destination filesystem so replacement is atomic.
workdir=$(mktemp -d "$HOME/bin/.browserstack-local.XXXXXX")
trap 'rm -rf -- "$workdir"' EXIT
base_url='https://local-downloads.browserstack.com'
archive='BrowserStackLocal-linux-x64.zip'

curl --fail --show-error --location --retry 3 "$base_url/$archive" -o "$workdir/$archive"
curl --fail --show-error --location --retry 3 "$base_url/BrowserStackLocal-SHA256SUMS" -o "$workdir/SHA256SUMS"
awk -v archive="$archive" '$2 == archive || $2 == "*" archive' "$workdir/SHA256SUMS" > "$workdir/selected.sha256"
(cd "$workdir" && sha256sum --check selected.sha256)

# Extract only the executable; keep the previous installation if any step fails.
unzip -p "$workdir/$archive" BrowserStackLocal > "$workdir/BrowserStackLocal"
test -s "$workdir/BrowserStackLocal"
install -m 755 "$workdir/BrowserStackLocal" "$workdir/ready"
mv -fT -- "$workdir/ready" "$HOME/bin/BrowserStackLocal"
printf 'Installed latest BrowserStack Local: %s/bin/BrowserStackLocal\n' "$HOME"
