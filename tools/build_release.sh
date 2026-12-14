#!/bin/bash
# Builds the game as released: ChopperDown.pdx exactly as src/ and
# src/pdxinfo describe it (bundle ID, version and build number), zipped as
# ChopperDown-vX.Y.Z.pdx.zip. Build the Playdate extension in a
# temporary source tree. Direct pdc builds keep the Lua fallback.
#
#   tools/build_release.sh [output-dir]
#
# Writes <output-dir>/ChopperDown.pdx and
# <output-dir>/ChopperDown-v<version>.pdx.zip (default output-dir:
# build/release).
#
# Runs on macOS and Linux (CI and the release workflow use Linux).
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=$(pwd)

OUT=${1:-$REPO/build/release}
VERSION=$(sed -n 's/^version=//p' src/pdxinfo)
[ -n "$VERSION" ] || { echo "no version in src/pdxinfo" >&2; exit 1; }

SDK=${PLAYDATE_SDK_PATH:-}
if [ -z "$SDK" ] && [ -f ~/.Playdate/config ]; then
    SDK=$(grep -E '^\s*SDKRoot' ~/.Playdate/config | head -n 1 | cut -c9-)
fi
[ -n "$SDK" ] || SDK=$HOME/Developer/PlaydateSDK
if [ ! -x "$SDK/bin/pdc" ]; then
    echo "Playdate SDK not found; set PLAYDATE_SDK_PATH" >&2
    exit 1
fi

LOG=$(mktemp "${TMPDIR:-/tmp}/chopperdown-release.XXXXXX")
stage=$(mktemp -d "${TMPDIR:-/tmp}/chopperdown-stage.XXXXXX")
trap 'rm -f "$LOG"; rm -rf "$stage"' EXIT
cp -R src "$stage/src"
PLAYDATE_SDK_PATH="$SDK" tools/build_native.sh "$stage/src"
tools/bake_music.sh "$stage/src"

mkdir -p "$OUT"
rm -rf "$OUT/ChopperDown.pdx" "$OUT/ChopperDown-v$VERSION.pdx.zip"
PDCFLAGS=()
[ "$(uname -s)" = Linux ] && PDCFLAGS=(-sdkpath "$SDK")
if ! "$SDK/bin/pdc" ${PDCFLAGS[@]+"${PDCFLAGS[@]}"} -s "$stage/src" "$OUT/ChopperDown.pdx" > "$LOG" 2>&1; then
    echo "PDC FAILED"
    cat "$LOG"
    exit 1
fi
test -s "$OUT/ChopperDown.pdx/pdex.bin"
(cd "$OUT" && zip -qr "ChopperDown-v$VERSION.pdx.zip" ChopperDown.pdx)

echo "built $OUT/ChopperDown-v$VERSION.pdx.zip (version $VERSION, build $(sed -n 's/^buildNumber=//p' src/pdxinfo))"
