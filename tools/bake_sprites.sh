#!/bin/bash
# Export original Lua sprite frames once. Requires the Mac SDK and ImageMagick.
set -euo pipefail
cd "$(dirname "$0")/.."
sdk=${PLAYDATE_SDK_PATH:-$HOME/Developer/PlaydateSDK}
job=$(mktemp -d "/private/tmp/cd.XXXXXXXX")
echo "Exporting in $job"
mkdir -p "$job"/{raw,baked}
cp -R src "$job/src"
sed -i '' 's/^bundleID=.*/bundleID=com.trent.chopperdown.export/' "$job/src/pdxinfo"
cat > "$job/src/main.lua" <<'LUA'
import 'CoreLibs/object'
import 'CoreLibs/graphics'
import 'CoreLibs/sprites'
import 'utils'
import 'constants'
import 'effects'
import 'gun/gunart'
import 'helicopter/heliarts'
import 'helicopter/boatart'
import 'helicopter/landerart'
import 'helicopter/hindart'
Assets.exporting = true
local gfx = playdate.graphics
local dir = playdate.argv[#playdate.argv]
local function store(name, img)
    local w,h=img:getSize()
    for _,bg in ipairs({gfx.kColorWhite,gfx.kColorBlack}) do
        local layer=gfx.image.new(w,h,bg)
        gfx.pushContext(layer)
        img:draw(0,0)
        gfx.popContext()
        playdate.simulator.writeToFile(layer,dir.."/"..name..(bg==gfx.kColorWhite and ".png" or ".mask.png"))
    end
end
local function sheet(name, frames)
    local w,h = frames[1]:getSize()
    local columns = #frames == 14 and 7 or 6
    local img = gfx.image.new(w*columns,h*(#frames//columns),gfx.kColorClear)
    gfx.pushContext(img)
    for i=0,#frames-1 do frames[i+1]:draw(i%columns*w,i//columns*h) end
    gfx.popContext()
    store(name.."-table-"..w.."-"..h,img)
end
local ticks=0
function playdate.update()
    ticks+=1
    if ticks==120 then
        local marker=assert(playdate.file.open("done.txt",playdate.file.kFileWrite))
        marker:write("25 sprite assets exported")
        marker:close()
        playdate.simulator.exit()
        return
    end
    if ticks<=7 then
        local id=GunArt.NAMES[ticks]
        sheet(id,GunArt.sheet(id))
        store(id.."-icon",GunArt.icon(id))
    elseif ticks<=12 then
        local id=HeliArts.DESIGNS[ticks-7]
        sheet(id,HeliArts.imagetable(id,1))
    elseif ticks==13 then sheet("boat",BoatArt.imagetable(1))
    elseif ticks==14 then sheet("lander",LanderArt.imagetable(1))
    elseif ticks==15 then sheet("hind",HindArt.imagetable(1))
    elseif ticks<=18 then
        local size = 10+(ticks-16)*8
        math.randomseed(721+size)
        sheet("blast"..size,Blast.export(size))
    end
end
LUA
"$sdk/bin/pdc" -k "$job/src" "$job/Export.pdx"
"$sdk/bin/Playdate Simulator.app/Contents/MacOS/Playdate Simulator" "$job/Export.pdx" "$job/raw" >"$job/export.log" 2>&1
for mask in "$job"/raw/*.mask.png; do
    raw=${mask%.mask.png}.png
    magick "$raw" \( "$raw" "$mask" -compose Difference -composite -negate \) -alpha off -compose CopyOpacity -composite -strip "$job/baked/$(basename "$raw")"
done
test "$(find "$job/baked" -name '*.png' | wc -l)" -eq 25
mkdir -p src/baked
cp "$job"/baked/*.png src/baked/
echo "Export complete"
