#!/bin/sh
# Runs Microsoft's AirSimNH (Windows build, Unreal Engine 4.27) on Apple Silicon through Wine.
#
#   ./airsimnh.sh setup              download AirSimNH 1.8.1 (1.6 GB) and unpack it
#   ./airsimnh.sh [settings.json] [UE args...]   start the simulator (default: ./settings.json)
#   ./airsimnh.sh stop               kill the simulator and its Wine prefix
#
# Environment:
#   WINE_RUNNER  Wine runner directory with bin/wine and lib/renderers (default: steamplay-mac runner)
#   GRAPHICS     dxmt (default, D3D11 -> Metal) | d3dmetal | wined3d
#   QUALITY      low (default, ~2x fps) | high
#   RES          window size, default 1280x720
set -eu

here=$(cd "$(dirname "$0")" && pwd)
game="$here/AirSimNH/WindowsNoEditor/AirSimNH/Binaries/Win64/AirSimNH.exe"
url="https://github.com/microsoft/AirSim/releases/download/v1.8.1-windows/AirSimNH.zip"
runner="${WINE_RUNNER:-}"
if [ -z "$runner" ]; then  # steamplay-mac runner: installed copy first, then the build tree
  for r in "$HOME/Library/Application Support/notproton/runners/selfbuilt-cx26.3-r1" \
           "$HOME/Projekte/steamplay-mac/dist/runners/selfbuilt-cx26.3-r1"; do
    [ -x "$r/bin/wine" ] && { runner=$r; break; }
  done
fi

export WINEPREFIX="$here/prefix"
export WINELOADER="$runner/bin/wine" WINESERVER="$runner/bin/wineserver"
export WINEDLLPATH="$runner/lib/wine/x86_64-windows:$runner/lib/wine/x86_64-unix"
export DYLD_FALLBACK_LIBRARY_PATH="$runner/lib:/usr/local/lib:/usr/lib"
export WINEMSYNC="${WINEMSYNC:-1}"
export WINEDEBUG="${WINEDEBUG:-err+all,fixme-all}"
export WINEDLLOVERRIDES="winemenubuilder.exe=d;mscoree,mshtml="

case "${1:-}" in
  setup)
    [ -f "$game" ] && { echo "AirSimNH already unpacked"; exit 0; }
    curl -L --fail -C - -o "$here/AirSimNH.zip" "$url"
    unzip -q "$here/AirSimNH.zip" -d "$here" && rm "$here/AirSimNH.zip"
    exit 0 ;;
  stop)
    "$WINESERVER" -k 2>/dev/null || true
    exit 0 ;;
esac

[ -x "$WINELOADER" ] || { echo "no Wine runner at $runner (set WINE_RUNNER)" >&2; exit 1; }
[ -f "$game" ] || { echo "AirSimNH missing, run: $0 setup" >&2; exit 1; }

settings="$here/settings.json"
case "${1:-}" in *.json) settings=$(cd "$(dirname "$1")" && pwd)/$(basename "$1"); shift ;; esac
[ -f "$settings" ] || { echo "settings not found: $settings" >&2; exit 1; }

case "${GRAPHICS:-dxmt}" in
  dxmt)     export WINEDLLPATH_PREPEND="$runner/lib/renderers/dxmt" ;;
  d3dmetal) export WINEDLLPATH_PREPEND="$runner/lib/renderers/d3dmetal"
            export CX_APPLEGPTK_LIBD3DSHARED_PATH="$runner/lib/external/libd3dshared.dylib" ;;
esac

# Low settings double the frame rate under Wine (~40 -> ~80 fps on an M2 Pro). More frames = sim steps
# closer to the requested 0.1 s, because AirSim can only pause on a frame boundary.
low="-ExecCmds=sg.ShadowQuality 0,sg.PostProcessQuality 0,sg.EffectsQuality 0,sg.FoliageQuality 0,sg.ViewDistanceQuality 0,sg.AntiAliasingQuality 0,t.MaxFPS 200,r.VSync 0"
[ "${QUALITY:-low}" = high ] && low="-ExecCmds=t.MaxFPS 200"

res="${RES:-1280x720}"
# Wine maps the macOS root to drive Z:
win_settings="Z:$(printf '%s' "$settings" | tr '/' '\\')"
exec "$WINELOADER" "$game" AirSimNH -windowed -ResX="${res%x*}" -ResY="${res#*x}" "-settings=$win_settings" "$low" "$@"
