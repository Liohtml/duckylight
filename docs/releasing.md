# Building and checking a release

Use the same Git commit on every build machine. Keep `host/` and `keyboards/` together.
The app reads the LED geometry from the firmware at build time. Bump the app version in
`host/Cargo.toml` and the matching package entry in `host/Cargo.lock`. Update the
[changelog](../CHANGELOG.md) and [platform status](../README.md#status).

## Tests

From the repository root with stable Rust, a C compiler, Make and pytest installed, run

```sh
make -C tests/fmc
make -C tests/lighting
make -C tests/host_rgb
python3 -m pytest -q tools/test_check_pinmap.py
cd host
cargo test --locked --no-default-features
```

All commands below start in `host/`. The Linux build needs libudev development files
even for the core tests.

## Windows x86_64

On Linux with mingw-w64 installed, run

```sh
rustup target add x86_64-pc-windows-gnu
packaging/build-release.sh
```

Run the resulting EXE on Windows with `--version` and check its file properties.
For a combined build, set `LINUX_BUILD_HOST=user@host` to an SSH host with the Linux
dependencies and rsync. This syncs the source into a dedicated `~/duckylight-build/host/`
on that machine, removing stale source files. Keep unrelated files out of that directory.

## Linux x86_64

Install the development files for GTK 3, ALSA, PipeWire, D-Bus, libudev and an AppIndicator
implementation, plus pkg-config and Clang. Build on a system with the oldest glibc you intend
to support. Check the actual version requirement in the executable.

```sh
cargo test --locked --release
packaging/build-release.sh --linux-only
readelf --version-info target/release/duckylight | grep -oE 'GLIBC_[0-9.]+' | sort -Vu | tail -1
```

Unpack the tarball and run `./duckylight --version`. Check that `ldd ./duckylight`
finds the shared libraries and that `install.sh` is executable.

## macOS 13 and later

Use the Xcode Command Line Tools and Rust on a Mac. The native sample test feeds generated
Core Media buffers to the capture delegate and needs no recording permission.

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
export MACOSX_DEPLOYMENT_TARGET=13.0
cargo test --locked
clang -fobjc-arc -Wall -Wextra -mmacosx-version-min=13.0 \
    -framework AppKit -framework CoreAudio -framework CoreMedia -framework CoreVideo \
    -framework ScreenCaptureKit -framework CoreGraphics tests/macos_samples.m -o target/macos_samples
target/macos_samples
packaging/build-release.sh
```

The default signature is ad hoc. Set `MACOS_SIGN_IDENTITY` to select a signing identity
from the keychain. The script does not notarize the app. Unzip the result with Finder
or `ditto -x -k`, then run these checks in the unpacked directory.

```sh
codesign --verify --strict --verbose duckylight.app
lipo -archs duckylight.app/Contents/MacOS/duckylight
duckylight.app/Contents/MacOS/duckylight --version
open duckylight.app --args --hidden
```

Expect both `arm64` and `x86_64`. Reopen the hidden window from the menu bar and confirm
that a second process trying to control the keyboard exits with code 3.

## Publishing

1. Check the version of each packaged app. With the app closed and music playing, run
   `duckylight probe` and read each result. Record any missing permissions or hardware.
   With an SF-RGB keyboard attached, verify `info`, all six modes and brightness after
   reconnecting. Identify any untested platforms or features in the release notes.
2. Collect the three app packages and the ISO firmware image in an empty staging directory.
   If firmware is unchanged, reuse the exact image from the previous release and verify its
   digest against the previous checksums. Keep the firmware version in its filename.
3. In the staging directory, run `sha256sum duckylight-* > SHA256SUMS` and
   `sha256sum -c SHA256SUMS`. On macOS use `shasum -a 256` in place of `sha256sum`.
4. Tag the reviewed commit on `main` with `v` followed by the app version. Attach the
   four files and `SHA256SUMS` to a draft release. Compare the uploaded digests to the local
   files before publishing. Download the published assets and recheck the manifest.
