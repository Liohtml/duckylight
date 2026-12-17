# Ducky One 3 SF RGB (ISO)

65 % ISO, 68 keys, NUC1261SG4AE. Matrix, LED chain and key table were derived from the shipped
firmware; the derivation and its evidence are in `docs/hardware-sf.md` of the project repo that
carries this port.

* Keyboard Maintainer: Liohtml (@Liohtml)
* Hardware Supported: Ducky One 3 SF RGB, ISO layout, shipped firmware `DK-V1.16-251110`
* Hardware Availability: <https://ducky.global/products/one-3-rgb>

Make example for this keyboard (after setting up your build environment):

    make ducky/one3/sf_rgb:default

## Flashing

The release includes a prebuilt ISO firmware image. If you already use SF-RGB firmware
0.1.0, update only the desktop app. The WSL2 wrapper runs the ISP tool on Windows.
Run the dry check from the repository root with `DUCKY_ISP_WIN_DIR` configured.

    tools/flash.sh firmware/.build/ducky_one3_sf_rgb_default.bin

Hold `D`+`L` while plugging in the board to enter its LDROM bootloader. `Fn`+`Esc`
does not reliably enter this mode. Keep LDROM and the boot configuration in
`CONFIG0` and `CONFIG1` intact so recovery remains available.

See [docs/bauen-und-flashen.md](../../../../docs/bauen-und-flashen.md).
