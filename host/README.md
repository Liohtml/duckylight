# duckylight

Licht für die **Ducky One 3 SF RGB**: ein Bild, die Farben des Bildschirms, einzelne Tasten,
Animationen oder die Musik, die gerade läuft — auf der Tastatur, live. Für Windows, macOS und Linux.

Voraussetzung ist die eigene **SF-RGB-Firmware** auf der Tastatur ([Anleitung](../docs/bauen-und-flashen.md)).
Mit der Werksfirmware erkennt duckylight die Tastatur und sagt, was fehlt.

## Installieren

Die [aktuelle Veröffentlichung](https://github.com/Liohtml/duckylight/releases/latest) enthält
Pakete für alle drei Systeme und die Prüfsummen in `SHA256SUMS`. Wer schon die SF-RGB-Firmware
0.1.0 nutzt, aktualisiert nur die App. Vorher duckylight vollständig beenden.
Profile, Einstellungen und die gewählte Helligkeit bleiben erhalten.

**Windows** — `duckylight-…-windows.exe` herunterladen und doppelklicken. Im Fenster auf
**Installieren** klicken: das Programm legt sich ins Startmenü und startet künftig mit Windows.
Keine Adminrechte nötig. Entfernen wie jede andere App unter „Installierte Apps".

**macOS ab 13 (Apple Silicon und Intel)** — `duckylight-…-macos-universal.zip` entpacken und
`duckylight.app` nach „Programme“ ziehen. Die App ist ad hoc signiert und nicht von Apple
notarisiert. Falls macOS den ersten Start blockiert, lies [Apples Hinweise zum sicheren Öffnen](https://support.apple.com/de-de/102445).

„Bildschirm“ und „Musik“ brauchen die Freigabe für Bildschirm- und Systemaudioaufnahme unter
„Systemeinstellungen → Datenschutz & Sicherheit“. Nach der Freigabe duckylight über das Symbol
in der Menüleiste beenden und neu öffnen. Der Musikmodus verwendet nur den Systemton.
Die anderen vier Betriebsarten kommen ohne diese Freigabe aus.
„Mit der Anmeldung starten“ legt `~/Library/LaunchAgents/org.duckylight.app.plist` an.
Vor dem Löschen oder Verschieben der App den Haken wieder entfernen.

**Linux** — `duckylight-…-linux-x86_64.tar.gz` entpacken und `./install.sh` ausführen. Das legt das
Programm nach `~/.local/bin` und richtet einmalig (mit `sudo`) eine udev-Regel ein, damit die
Tastatur ohne root erreichbar ist. Bildschirmfarben gehen unter Hyprland, Sway und X11; unter GNOME
und KDE mit Wayland nicht (dort gibt das System den Bildschirm nur über einen Nachfrage-Dialog frei).
Das Paket benötigt glibc ab 2.43. Für den Musikmodus wird `parec` gebraucht (Paket `libpulse` bzw. `pulseaudio-utils`).

## Bedienen

Oben die Tastatur, wie sie gerade leuchtet. Darunter sechs Betriebsarten — was man wählt, läuft sofort:

| | |
|---|---|
| **Tastatur** | die eingebauten Effekte der Tastatur; laufen auch ohne dieses Programm |
| **Bild** | ein Bild hineinziehen, den hellen Rahmen dorthin schieben, wo es passt |
| **Bildschirm** | jede Taste nimmt die Farbe des Bildschirmbereichs über ihr |
| **Tasten** | Farbe wählen und auf der Tastatur malen; „In der Tastatur speichern" brennt die Belegung ein, sie leuchtet dann auch ohne PC |
| **Animation** | sechs Bewegungen oder ein eigenes GIF |
| **Musik** | folgt dem, was der Computer abspielt — Bässe links, Höhen rechts |

Unter Windows, macOS und X11 mit Infobereich läuft das Licht nach dem Schließen des Fensters
weiter. Das Symbol in der Menüleiste oder im Infobereich öffnet das Fenster wieder. Über das
Kontextmenü lässt sich duckylight beenden. Unter Wayland das Fenster offen lassen oder einen
der folgenden Befehle verwenden.

## Aus Skripten

Auf dem Mac lässt sich das Programm im Terminal über den Pfad in der App aufrufen,
zum Beispiel mit `/Applications/duckylight.app/Contents/MacOS/duckylight info`.

```
duckylight screen                  Bildschirmfarben, bis Strg-C
duckylight image bild.png          ein Bild zeigen
duckylight anim fire --speed 1.5   rainbow, wave, breathe, wheel, aurora, fire
duckylight gif tanz.gif
duckylight music
duckylight profile "Arbeit" --slot 1   eine gespeicherte Belegung in die Tastatur brennen
duckylight device                  das Licht an die Tastatur zurückgeben
duckylight info | state | probe    was Firmware und Rechner melden
```

Läuft duckylight schon, enden weitere Aufrufe zur Steuerung der Tastatur mit Rückgabecode 3.
Das gilt auch bei ausgeblendetem Fenster.

## Was bewusst fehlt

- **Effekte, die auf Tastendrücke reagieren.** Dafür müsste das Programm jeden Anschlag des Systems
  mitlesen. Die Tastatur kann das selbst, ohne dass jemand mitliest: Betriebsart „Tastatur".
- **Musik über das Mikrofon.** Es wird nur mitgeschnitten, was der Computer abspielt. Ein Mikrofon
  würde den Raum aufnehmen.

## Bauen

```
cd host
cargo test --locked --no-default-features          # die Kernlogik, überall
packaging/build-release.sh --linux-only  # auf Linux für Linux x86_64
LINUX_BUILD_HOST=user@rechner packaging/build-release.sh   # unter Linux für Windows und Linux
```

Die Windows-Datei wird unter Linux quergebaut (`x86_64-pc-windows-gnu`, mingw-w64). Der Linux-Bau
braucht die Entwicklungspakete von GTK 3, ALSA, PipeWire und D-Bus.

Auf einem Mac mit Rust und den Xcode Command Line Tools erzeugt derselbe Release-Befehl
eine Universal-App in `host/dist/`. Aus dem Ordner `host/` ausführen.

```sh
rustup target add aarch64-apple-darwin x86_64-apple-darwin
MACOSX_DEPLOYMENT_TARGET=13.0 cargo test --locked
packaging/build-release.sh
```

Optional wählt `MACOS_SIGN_IDENTITY` eine Signatur aus dem Schlüsselbund.
Der Build führt keine Notarisierung durch.

Weitere Details stehen in der [Release-Anleitung](../docs/releasing.md).
