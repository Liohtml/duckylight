# duckylight

**Light for the Ducky One 3 SF RGB — a picture, your screen's colours, your own key colours,
animations, or the music that is playing. Live, on the keyboard.**

![duckylight playing an animation](docs/images/animation.gif)

duckylight is two things that belong together:

- a **firmware** for the Ducky One 3 SF RGB (ISO), a QMK port that can be lit from the computer
  and still does everything by itself when the computer is off, and
- a **desktop program** for Windows, macOS and Linux that does the lighting. Its window is the keyboard
  itself: a model built to the board's real measurements that shows, key by key, what is lit.

> This is an independent project. It is not made, endorsed or supported by Ducky.

## What it does

Six modes. Choosing one starts it — there is nothing to apply.

| | |
|---|---|
| ![Picture mode](docs/images/mode-picture.png) | **Picture.** Drop an image on the window and drag the bright frame to the part you want. |
| ![Screen mode](docs/images/mode-screen.png) | **Screen.** Every key takes the colour of the part of the screen above it, live. Whole screen or just its lower edge; calm or lively. |
| ![Key painter](docs/images/mode-keys.png) | **Keys.** Pick a colour and paint on the keyboard. Keep as many layouts as you like; *save to keyboard* burns one into the board, and it then lights up without the computer. |
| ![Music mode](docs/images/music.gif) | **Music.** Follows what the computer is playing: bass on the left, treble on the right. Only playback is analysed — never the microphone. |
| ![Keyboard mode](docs/images/mode-keyboard.png) | **Keyboard.** The board's own twelve effects, which run without this program. |

Plus **animations** (the one at the top of this page is one of six) and your own **GIFs**.

Closing the window keeps the lights running on Windows, macOS and X11 with a system tray.
Use the tray or menu bar icon to reopen the window or quit. On Wayland, keep the
window open or run a command from the terminal.

The app remembers your brightness setting and restores it when you reconnect the keyboard.
The interface is in German.

## Before you start: the firmware

duckylight talks to its own firmware, not to the one the keyboard ships with. With the stock
firmware, the program recognises the keyboard and tells you what is missing; it does not flash
anything itself.

**Flashing firmware is at your own risk.** What keeps it recoverable on this board:

- The bootloader lives in a separate part of the flash that this project never writes, and the
  chip is configured to always start it first. **Hold `D` + `L` while plugging in** and the
  keyboard is in its bootloader, whatever firmware is on it.
- From there the ISP tool below writes any image, including Ducky's own, which is how this
  project went back to stock firmware and forth again while it was built.

How to build and flash is in [`docs/bauen-und-flashen.md`](docs/bauen-und-flashen.md) (German).
In short: the firmware is the keyboard directory [`keyboards/ducky/one3/sf_rgb`](keyboards/ducky/one3/sf_rgb)
inside a QMK tree with the NUC126 HAL, and it is written with
[ducky-one3-isp](https://github.com/mdmower/ducky-one3-isp). A ready-built image is attached to
each [release](https://github.com/Liohtml/duckylight/releases).

This port is for the **One 3 SF RGB with ISO layout** (USB ID `3233:5311`, 68 keys). Other One 3
models have other matrices and LED maps and need their own port.

## Install

[Deutschsprachige Anleitung](host/README.md)

Get the [latest release](https://github.com/Liohtml/duckylight/releases/latest).
**Already running SF-RGB firmware 0.1.0?** Update just the desktop app. Quit the old version
first. Your settings and key profiles stay in place. The release includes `SHA256SUMS`
for checking the downloads.

**Windows** — double-click `duckylight-…-windows.exe`.
Click **Installieren** in the window: it puts itself into the Start menu and starts with Windows
from then on. No administrator rights. Remove it like any other app under *Installed apps*.
The file is not code-signed, so Windows SmartScreen may ask before the first start.

**macOS 13 or later** — unzip `duckylight-…-macos-universal.zip` and drag `duckylight.app`
to Applications. The app includes Apple Silicon and Intel binaries. It is ad hoc signed
and has no Apple notarization. If macOS blocks the first launch, see
[Apple’s guidance on opening apps safely](https://support.apple.com/en-us/102445).

- Screen and Music use ScreenCaptureKit. Grant recording access under **System Settings →
  Privacy & Security**, then quit duckylight via the menu bar and reopen it. The other
  four modes work without that permission.
- To start in the menu bar at login, enable **Mit der Anmeldung starten**.
  Turn it off before moving or deleting the app.

**Linux** — download `duckylight-…-linux-x86_64.tar.gz`, unpack it and run `./install.sh`. It
installs for your user and sets up one udev rule (the only step that asks for `sudo`), so the
keyboard's lighting interface can be opened without root.

- Screen colours work on Hyprland, Sway and X11. On GNOME and KDE under Wayland the desktop only
  hands out the screen through a permission dialog; that path is not built, and the program says so.
- Music mode needs `parec` (package `libpulse` or `pulseaudio-utils`).
- The x86_64 archive requires glibc 2.43 or later. On older distributions, build from source.

## From scripts

On macOS, use `/Applications/duckylight.app/Contents/MacOS/duckylight` in the terminal.

```
duckylight screen                      screen colours until Ctrl-C
duckylight image picture.png           show a picture
duckylight anim fire --speed 1.5       rainbow, wave, breathe, wheel, aurora, fire
duckylight gif dance.gif
duckylight music
duckylight profile "Arbeit" --slot 1   burn a saved layout into the keyboard
duckylight device                      hand the lighting back to the keyboard
duckylight info | state | probe        what the firmware and the computer report
```

Only one instance controls the keyboard. Commands that need control exit with code 3
while another instance is running, including in the tray or menu bar.

## Left out on purpose

- **Effects that react to key presses, done on the computer.** The program would have to read
  every keystroke on the system. The keyboard can do reactive effects by itself, with nobody
  listening: they are among its own twelve.
- **Music from the microphone.** Only what the computer plays is analysed. A microphone would
  record the room.

## How it holds together

- The keyboard never depends on the program. Two seconds without a frame from the computer and it
  returns to the lighting it has saved — a crashed program does not leave a dark keyboard.
- The keyboard's flash is written only when you ask for it (*save to keyboard*), never per frame.
- The wire format is small and documented: [`docs/protokoll.md`](docs/protokoll.md) (German).
  Anything that can send 32-byte HID reports can light the board.
- How the board's wiring was worked out: [`docs/hardware-sf.md`](docs/hardware-sf.md) (German).

## Status

[Version 0.2.0](https://github.com/Liohtml/duckylight/releases/tag/v0.2.0) adds macOS support. See the [changelog](CHANGELOG.md).

| | |
|---|---|
| Firmware | accepted on the real board: typing under a continuous animation, about 89 frames a second over raw HID, pulling the cable mid-frame, an empty data flash, and the way back to stock firmware |
| Windows 11 | Version 0.2.0 identified the SF-RGB firmware and 68 LEDs over USB. Earlier testing covered all modes and installation without administrator rights. |
| macOS | Tested app launch, menu bar and single-instance handling on Apple Silicon. Tested image and audio processing with generated samples. Live recording, physical keyboard access and Intel execution still need verification. |
| Linux (Hyprland) | built and run; screen capture and audio capture measured there. **Not yet run with the keyboard attached**, so the udev rule is untested |
| Suspend and resume | not yet tested |
| `Fn` + `Esc` | restarts the keyboard but does not reliably reach the bootloader; `D` + `L` while plugging in always does |

## Build

Run the following from the repository root with a current stable Rust toolchain.
See [Building and checking a release](docs/releasing.md) for platform dependencies,
native tests, packaging and checksums.

```sh
cd host
cargo test --locked --no-default-features  # core tests
cargo run --locked                        # desktop app with native dependencies
```

For the firmware, see the [build and flash guide](docs/bauen-und-flashen.md) (German).

## Thanks

- [QMK](https://qmk.fm) and ChibiOS-Contrib's NUC126 HAL.
- The QMK port for the full-size Ducky One 3 RGB by doombadroid, which showed how this family of
  boards is put together.
- [ducky-one3-isp](https://github.com/mdmower/ducky-one3-isp), which makes flashing these boards
  possible without Ducky's updater.

## Licence

GPL-2.0-or-later, see [`LICENSE`](LICENSE). Ducky's own firmware is not part of this repository.
