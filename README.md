# AirSimNH auf dem Mac (Apple Silicon)

Startet Microsofts **AirSimNH 1.8.1** (die Windows-Version, Unreal Engine 4.27, Map „Neighborhood“)
auf einem Apple-Silicon-Mac über Wine. Das ist kein Nachbau: Es läuft die echte `AirSimNH.exe`, mit
derselben Physik, denselben Sensoren und derselben RPC-Schnittstelle auf Port 41451. Python-Code für
AirSim (z. B. das Praktikum *2D Kalman-Filter Lokalisierung*) läuft unverändert auf macOS dagegen.

![AirSimNH-Kamerabild, aufgenommen auf einem M2 Pro](docs/scene.png)

> Ein echter Port ist nicht möglich. Microsoft verteilt AirSimNH nur als fertiges Windows/Linux-Binary,
> die Map-Assets sind nicht öffentlich. Dieses Repo enthält deshalb nur Skripte. Das Binary wird direkt
> von Microsofts GitHub-Release geladen. Kein offizielles Projekt von Microsoft.

## Getestet

MacBook Pro M2 Pro, macOS 26.6, Wine-Runner `selfbuilt-cx26.3-r1` aus
[steamplay-mac](https://github.com/Kalimai/steamplay-mac) (Wine 11.0 mit DXMT 0.80 und D3DMetal 3.0), Grafik über DXMT
(Direct3D 11 → Metal).

| Prüfung | Ergebnis |
|---|---|
| Start bis RPC-Port offen | 7–35 s |
| `confirmConnection`, GPS, IMU, Fahren | ok (IMU in Ruhe −9,81 m/s²) |
| Bildrate 1280×720, `QUALITY=low` | ~80 fps (hoch: ~42 fps) |
| Praktikumsrunde mit perfekter Schätzung (Ground Truth an `Manager.update`) | 80,8 s, 0 Kollisionen, **Drive Score 90,8** |

## Voraussetzungen

- Apple-Silicon-Mac mit Rosetta 2
- Ein Wine-Runner mit DXMT, Standard ist der `steamplay-mac`-Runner. Gesucht wird in
  `~/Library/Application Support/notproton/runners/selfbuilt-cx26.3-r1`, dann in
  `~/Projekte/steamplay-mac/dist/runners/selfbuilt-cx26.3-r1`. Ein anderer Runner mit gleichem Aufbau
  (`bin/wine`, `lib/wine`, `lib/renderers/dxmt`) geht über `WINE_RUNNER=/pfad`. Andere Runner
  (CrossOver, Whisky) sind nicht getestet.
- Etwa 6 GB Platz: 1,6 GB Download, 3,3 GB entpackt, 0,6 GB Wine-Prefix

## Benutzung

```sh
./airsimnh.sh setup            # einmalig: AirSimNH laden und entpacken
./airsimnh.sh                  # Simulator mit ./settings.json starten
./airsimnh.sh eigene.json      # mit anderer settings.json
./airsimnh.sh stop             # beenden
```

| Variable | Werte |
|---|---|
| `QUALITY` | `low` (Standard, etwa doppelte Bildrate) · `high` |
| `GRAPHICS` | `dxmt` (Standard) · `d3dmetal` · `wined3d` |
| `RES` | Fenstergröße, Standard `1280x720` |
| `WINE_RUNNER` | Pfad zu einem anderen Runner |

Weitere Argumente nach der `settings.json` gehen direkt an Unreal.

## Python-Umgebung fürs Praktikum (ohne conda)

```sh
uv venv -p 3.8 .venv
uv pip install setuptools wheel numpy matplotlib pandas pymap3d msgpack-rpc-python
uv pip install --no-build-isolation airsim
.venv/bin/python check_sim.py      # Simulator muss laufen
```

Danach im Praktikumsordner `…/.venv/bin/python student_task.py` ausführen.

## Wichtig: Zeitbasis und `ClockSpeed`

Der Praktikums-`Manager` lässt die Simulation pro Schritt mit `simContinueForTime(0.1)` laufen, der
Kalman-Filter rechnet mit dt = 0,1 s. AirSim misst diese 0,1 s in Wanduhrzeit und pausiert erst ein bis
zwei Frames später. Unter Wine ist ein Schritt deshalb länger als 0,1 s Simulationszeit, und der Filter
schätzt die Geschwindigkeit systematisch zu hoch. Davor warnt die Aufgabenstellung bei langsamen
Rechnern. Gemessen auf dem M2 Pro:

| Einstellung | Simulationszeit pro 0,1-s-Schritt (min–max) |
|---|---|
| Grafik hoch, `ClockSpeed` 1 | 0,141 s (0,105–0,169) |
| Grafik niedrig, `ClockSpeed` 1 | 0,115 s (0,104–0,161) |
| **Grafik niedrig, `ClockSpeed` 0,87** (Standard in `settings.json`) | **0,100 s** (0,090–0,143) |

Die `settings.json` hier ist die des Praktikums plus `"ClockSpeed": 0.87`. Auf einem anderen Mac misst
`check_sim.py` die Schrittzeit und schlägt den passenden `ClockSpeed` vor:

```
sim time per 0.1 s step: mean 0.100 s, min 0.090, max 0.143
ClockSpeed now 0.87 -> for 0.1 s steps use ClockSpeed 0.87
```

## Dateien

| Datei | Zweck |
|---|---|
| `airsimnh.sh` | Download, Start und Stopp über Wine |
| `settings.json` | AirSim-Einstellungen (Praktikum + `ClockSpeed`) |
| `check_sim.py` | Verbindungstest und `ClockSpeed`-Kalibrierung |
