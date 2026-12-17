#!/bin/sh
# macOS: build the universal app. Linux: cross-build Windows and optionally use
# LINUX_BUILD_HOST=user@host for Linux, or pass --linux-only to build Linux locally.
set -eu
cd "$(dirname "$0")/.."
if [ "$(uname -s)" = Darwin ]; then
    exec packaging/build-macos.sh
fi
version=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -1)
mkdir -p dist
target=${CARGO_TARGET_DIR:-target}

if [ "${1:-}" = --linux-only ]; then
    [ "$(uname -sm)" = "Linux x86_64" ] || { echo "Linux x86_64 erforderlich" >&2; exit 1; }
    cargo build --locked --release
    stage=$(mktemp -d)
    trap 'rm -rf "$stage"' EXIT
    mkdir "$stage/duckylight-$version"
    cp "$target/release/duckylight" packaging/linux/install.sh packaging/linux/70-duckylight.rules \
        packaging/linux/duckylight.desktop packaging/linux/duckylight.png "$stage/duckylight-$version/"
    tar -C "$stage" -czf "dist/duckylight-$version-linux-x86_64.tar.gz" "duckylight-$version"
    exit 0
fi

cargo build --locked --release --target x86_64-pc-windows-gnu
cp "$target/x86_64-pc-windows-gnu/release/duckylight.exe" "dist/duckylight-$version-windows.exe"

if [ -n "${LINUX_BUILD_HOST:-}" ]; then
    ssh "$LINUX_BUILD_HOST" 'mkdir -p duckylight-build/host duckylight-build/keyboards/ducky/one3/sf_rgb'
    rsync -a --delete --exclude target --exclude dist ./ "$LINUX_BUILD_HOST:duckylight-build/host/"
    rsync -a ../keyboards/ducky/one3/sf_rgb/keyboard.json "$LINUX_BUILD_HOST:duckylight-build/keyboards/ducky/one3/sf_rgb/"
    ssh "$LINUX_BUILD_HOST" 'cd duckylight-build/host && packaging/build-release.sh --linux-only'
    scp -q "$LINUX_BUILD_HOST:duckylight-build/host/dist/duckylight-$version-linux-x86_64.tar.gz" dist/
else
    echo "LINUX_BUILD_HOST nicht gesetzt: nur die Windows-Datei gebaut."
fi
ls -la dist/
