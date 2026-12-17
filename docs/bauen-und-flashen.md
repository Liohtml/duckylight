# Bauen und Flashen

## Firmware oder App aktualisieren

Wer schon die SF-RGB-Firmware 0.1.0 verwendet, kann die Desktop-App auf Windows, macOS
und Linux ohne erneutes Flashen aktualisieren. Für die Ersteinrichtung gibt es im
[Release](https://github.com/Liohtml/duckylight/releases/latest) das fertige Abbild
`duckylight-0.1.0-firmware-one3-sf-rgb-iso.bin`. Es ist ausschließlich für die Ducky
One 3 SF RGB ISO mit 68 Tasten und USB-ID `3233:5311` vorgesehen.
Vergleiche vor dem Flashen den SHA-256-Wert mit `SHA256SUMS`. Mit dem fertigen Abbild
kannst du direkt zum Abschnitt [Flashen](#flashen) springen.

## Werkzeuge

| Werkzeug | Version / Commit | Ort |
|---|---|---|
| ARM-Übersetzer | xPack GNU Arm Embedded GCC 15.2.1 (20251203) | `~/.local/xpack-arm-none-eabi-gcc` |
| QMK-CLI | 1.2.0 | `~/.local/qmk-venv` |
| QMK-Baum | `a209d1ce` (Zweig `develop`, flacher Klon) | `firmware/` |
| ChibiOS | `6170ddf9` (QMK-Submodul) | `firmware/lib/chibios` |
| **ChibiOS-Contrib** | **`37c06f92`** — Merge von PR #454, der den NUC126-HAL bringt | `firmware/lib/chibios-contrib` |
| LUFA | `549b9732` (QMK-Submodul) | `firmware/lib/lufa` |
| printf | `c2e3b4e1` (QMK-Submodul) | `firmware/lib/printf` |

`firmware/` ist ein Klon, kein Submodul, und bewusst nicht mitversioniert (`.gitignore`). Der
NUC126-HAL steckt nicht in QMKs eigenem ChibiOS-Contrib-Fork, sondern nur im Upstream. Er kommt
deshalb als losgelöster Checkout von `37c06f92` aus `github.com/ChibiOS/ChibiOS-Contrib` (Standardzweig
`chibios-21.11.x`, **nicht** `master`). GitHub liefert einen nackten SHA nicht direkt aus, darum:

```bash
cd firmware/lib/chibios-contrib
git remote add upstream https://github.com/ChibiOS/ChibiOS-Contrib.git
git fetch --depth 300 upstream chibios-21.11.x
git checkout --detach 37c06f9
```

Der Referenzport des Full-Size-Modells liegt als `firmware/keyboards/ducky/one3/rgb` im Baum
(QMK-PR #26499, als Patch in `build/pr26499.diff`). Er ist die Vorlage für Boarddateien,
Linkerskript und später den MBI5042-Treiber — und die unabhängige Gegenprobe für die aus dem
Werksabbild hergeleitete Hardwarezuordnung.

## Wo der Port liegt

Die Quelle des Ports liegt im Projektrepo unter `keyboards/ducky/one3/sf_rgb/` und ist von dort als
Symlink in den Klon gehängt:

```bash
ln -s ../../../../keyboards/ducky/one3/sf_rgb firmware/keyboards/ducky/one3/sf_rgb
```

Grund: `firmware/` ist ein eigener Klon und ignoriert; was darin liegt, wäre nicht versioniert. So
baut QMK unverändert gegen den Pfad, den es erwartet, und die Dateien hängen trotzdem an unserer
Historie.

## Bauen

```bash
export PATH="$HOME/.local/xpack-arm-none-eabi-gcc/bin:$HOME/.local/qmk-venv/bin:$PATH"
cd firmware
qmk lint -kb ducky/one3/sf_rgb
qmk compile -kb ducky/one3/sf_rgb -km default
```

Ergebnis: `firmware/.build/ducky_one3_sf_rgb_default.bin`.

## Flashen

Die Desktop-App flasht die Tastatur nicht. Der mitgelieferte Helfer `tools/flash.sh` setzt
WSL2 und einen Windows-Rechner mit angeschlossener Tastatur voraus. Für die macOS- und
Linux-App bleibt die Einrichtung der Firmware ein separater Schritt.

Klone [ducky-one3-isp](https://github.com/mdmower/ducky-one3-isp) unter Windows und
richte das Werkzeug nach dessen Anleitung ein. Setze in WSL2 `DUCKY_ISP_WIN_DIR` auf
den Windows-Pfad zum Klon. Bei Bedarf legt `DUCKY_ISP_PYTHON` den Python-Interpreter
unter Windows fest. Lege das heruntergeladene Abbild im Projektordner ab.

**Halte beim Einstecken der Tastatur D und L gedrückt**, wenn das Werkzeug auf den
Bootloader wartet. `Fn`+`Esc` startet die Tastatur neu, erreicht den Bootloader aber
nicht zuverlässig. Prüfe zuerst den Trockenlauf. Mit `--yes` schreibt das Werkzeug
nach erneuter Prüfung das Abbild.

```bash
export DUCKY_ISP_WIN_DIR='C:\Users\Name\ducky-one3-isp'
image=duckylight-0.1.0-firmware-one3-sf-rgb-iso.bin
tools/flash.sh "$image"
tools/flash.sh "$image" --yes
```

Für den eigenen Build lautet der Pfad `firmware/.build/ducky_one3_sf_rgb_default.bin`.

## Werksstand zurückspielen

```bash
tools/flash.sh build/One_3_SF_RGB_V1.16.bin --yes
```

Danach meldet `isp.py version` wieder `DK-V1.16-251110`. Das Werksabbild liegt lokal und wird nicht
veröffentlicht.

## Zwei Verbote

* **LDROM nie schreiben.** Dort sitzt der Bootloader, der den Rettungsweg trägt.
* **CONFIG0 und CONFIG1 nie schreiben.** `CONFIG0 = 0xF7FFFF7C` startet immer aus dem LDROM, und
  genau das hält `D`+`L` am Leben. Darum steht in `mcuconf.h` `NUC126_CONFIG_ENABLED FALSE`.
