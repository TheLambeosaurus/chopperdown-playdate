#!/bin/bash
# Export the game's original launcher lettering, scenery and sprites.
# Usage: bash tools/store_art.sh build/launch/media
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:-build/launch/media}
w=$(mktemp -d "${TMPDIR:-/tmp}/chopper-art.XXXXXXXX")
trap 'rm -f "$w"/{mark,craft,pilot,craft-edge,pilot-edge}.png; rmdir "$w"' EXIT
mkdir -p "$out"/{catalog,website,itch}
magick src/assets/card.png -crop 195x69+12+78 +repage -trim +repage -threshold 50% -transparent white "$w/mark.png"
# The first Viper frame has the fully extended rotor used for the game card.
magick src/baked/viper-table-136-75.png -crop 136x75+0+0 +repage -trim +repage "$w/craft.png"
magick -size 38x30 xc:none \( src/images/player-table-17-30.png -crop 17x30+0+0 +repage \) -geometry +0+0 -composite \
    \( src/images/guns/machinegun-new.png -sample 500% -background none -rotate -26 -sample 20% \) \
    -geometry +9+4 -composite -channel A -threshold 50% +channel -channel RGB -threshold 50% +channel "$w/pilot.png"

mono=(-depth 1 -type bilevel -define png:color-type=0 -define png:bit-depth=1)
poster() {
    local name=$1 size=$2 ground=$3 title=$4 header=$5 craft=$6 bird=$7 pilot=$8 feet=$9
    local sky=white hills=black ink=black terrain=100%
    local flags=("${mono[@]}")
    if [[ $name != catalog/* ]]; then
        terrain=200%; sky='#ffc639'; hills='#d7761b'; ink='#181529'; flags=(-depth 8)
    fi
    # Separate white outlines keep the figures clear over dithered terrain.
    for sprite in craft pilot; do
        local scale=$craft
        if [[ $sprite = pilot ]]; then scale=$pilot; fi
        magick "$w/$sprite.png" -sample "$scale" -fill "$ink" -opaque black -bordercolor none -border 2 \
            \( +clone -channel A -morphology Dilate Diamond:2 +channel -fill "$sky" -colorize 100 \) +swap -composite "$w/$sprite-edge.png"
    done
    magick -size "$size" "xc:$sky" \
        \( src/scenery/jungle.png -sample "$terrain" -transparent white -fill "$hills" -colorize 100 \) -geometry "$ground" -composite \
        \( "$w/mark.png" -sample "$title" -fill "$ink" -colorize 100 \) -geometry "$header" -composite \
        "$w/craft-edge.png" -geometry "$bird" -composite \
        "$w/pilot-edge.png" -geometry "$feet" -composite \
        -alpha off "${flags[@]}" "$out/$name.png"
}
poster catalog/header 400x208 -115+53 229 +16+13 222 +166+58 200% +38+143
poster catalog/billboard 380x180 -4+65 215 +13+10 212 +157+50 200% +33+114
poster catalog/wide 380x90 -92+11 186 +10+9 155 +215+9 100% +157+55
poster catalog/small 185x90 -4+8 101 +6+6 98 +82+28 90% +25+59
poster website/feature 800x480 -8+164 480 +36+30 300% +386+127 600% +72+288
poster website/wide 800x240 -120+54 362 +22+22 300% +396+52 200% +286+173
poster itch/cover 630x500 -8+198 300% +38+26 300% +218+220 500% +38+339
cp "$out/website/feature.png" "$out/website/small.png"
magick "$out/website/feature.png" -sample 200% "$out/website/feature.png"
magick "$out/website/wide.png" -sample 200% "$out/website/wide.png"
magick "$w/mark.png" -sample 1086 -gravity center -background none -extent 1200x400 "$out/website/header.png"
magick "$out/website/wide.png" -sample 960x288 "$out/itch/banner.png"
