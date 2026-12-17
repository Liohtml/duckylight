#!/bin/sh
# Build a universal macOS app. On a Mac, install the Xcode command line tools and
# rustup target add aarch64-apple-darwin x86_64-apple-darwin
set -eu
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=13.0
# Stripping host proc-macro dylibs on macOS removes metadata rustc needs to load them.
# Keep the normal release strip setting for the app itself.
export CARGO_PROFILE_RELEASE_BUILD_OVERRIDE_STRIP=none
version=$(sed -n 's/^version = "\(.*\)"/\1/p' Cargo.toml | head -1)
cargo build --locked --release --target aarch64-apple-darwin --target x86_64-apple-darwin

mkdir -p dist
stage=$(mktemp -d "$PWD/dist/.macos.XXXXXX")
trap 'rm -rf "$stage"' EXIT
app="$stage/duckylight.app"
exe="$app/Contents/MacOS/duckylight"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
sed -e "s/@VERSION@/$version/g" -e "s/@MIN_OS@/$MACOSX_DEPLOYMENT_TARGET/g" \
    packaging/macos/Info.plist > "$app/Contents/Info.plist"
cp packaging/macos/duckylight.icns "$app/Contents/Resources/"
target=${CARGO_TARGET_DIR:-target}
lipo -create "$target/aarch64-apple-darwin/release/duckylight" \
    "$target/x86_64-apple-darwin/release/duckylight" -output "$exe"
chmod 755 "$exe"
for arch in arm64 x86_64; do
    lipo -archs "$exe" | grep -qw "$arch"
done

if [ "$(uname -s)" = Darwin ]; then
    plutil -lint "$app/Contents/Info.plist"
    codesign --force --sign "${MACOS_SIGN_IDENTITY:--}" --options runtime "$app"
    codesign --verify --strict --verbose "$app"
    ditto -c -k --keepParent "$app" "$stage/app.zip"
else
    # Cross builds use an externally configured Apple SDK, linker, llvm-lipo and rcodesign.
    rcodesign sign "$app"
    (cd "$stage" && python3 -m zipfile -c app.zip duckylight.app)
fi
archive="dist/duckylight-$version-macos-universal.zip"
mv "$stage/app.zip" "$archive"
echo "$archive"
