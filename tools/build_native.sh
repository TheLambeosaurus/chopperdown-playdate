#!/bin/bash
# Compile the device accelerator into a staged source directory for pdc.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
target=${1:?staged source folder required}
sdk=${PLAYDATE_SDK_PATH:-$HOME/Developer/PlaydateSDK}
dir=$(mktemp -d "${TMPDIR:-/tmp}/chopper-stream.XXXXXXXX")
trap 'rm -rf "$dir"' EXIT
cp "$root"/native/{stream.c,Makefile} "$dir/"
mkdir "$dir/Source"
make -s -C "$dir" SDK="$sdk" device_bin
cp "$dir/Source/pdex.elf" "$target/"
if [[ ${2:-} == simulator ]]; then
    make -s -C "$dir" SDK="$sdk" simulator_bin
    cp "$dir/Source"/pdex.* "$target/"
fi
