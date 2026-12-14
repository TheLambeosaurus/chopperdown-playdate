#!/bin/bash
# Build the full-lineup loops in a staged source directory.
set -euo pipefail
target=${1:?staged source folder required}/mixes
mkdir -p "$target"
target=$(cd "$target" && pwd)
cd "$(dirname "$0")/.."
dir=$(mktemp -d "${TMPDIR:-/tmp}/chopper-music.XXXXXXXX")
trap 'rm -rf "$dir"' EXIT
cc -O2 tools/band_mix.c -lm -o "$dir/mix"
"${LUA:-lua}" tools/band_score.lua "$dir"
for file in "$dir"/*.score; do
    name=$(basename "$file" .score)
    "$dir/mix" < "$file" | ffmpeg -nostdin -loglevel error -y -f s16le -ac 1 -ar 22050 -i - \
        -c:a adpcm_ima_wav -block_size 256 "$target/$name.wav"
done
