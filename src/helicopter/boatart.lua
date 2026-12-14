-- The patrol boat that stands in for the helicopters on the water (the
-- reef). Drawn in code, facing left like the helicopter art, in an
-- imagetable laid out like the helicopter's so the same animations play:
--   1-4 bobbing with a bow wave, 5 hit flash, 6-11 bobbing (the
--   helicopter's tilt frames), 12 sinking bow first.
-- The waterline is WATERLINE px down the image: below it is the hull under
-- the surface.

local gfx <const> = playdate.graphics

BoatArt = {}

local W <const>, H <const> = 120, 50
local WATERLINE <const> = 36
BoatArt.W, BoatArt.H, BoatArt.WATERLINE = W, H, WATERLINE

-- where its gun sits (from the top-left, full size): low on the bow, so it
-- can fire down into the water
BoatArt.MOUNT = {
    left = {x = 16, y = 31},
    right = {x = W - 16, y = 31},
    leftTilted = {x = 16, y = 31},
    rightTilted = {x = W - 16, y = 31},
}

-- one frame: `bob` drops it a pixel, `wave` (0-3) moves the foam along,
-- `flash` paints the hull black (hit)
local function body(bob, wave, flash)
    local img = gfx.image.new(W, H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        gfx.setDrawOffset(0, bob)
        -- the mast: radar bar, aerial, and a flag on the stern pole
        gfx.setColor(black)
        gfx.fillRect(71, 0, 2, 11)
        gfx.fillRect(64, 3, 16, 2)
        gfx.drawLine(80, 4, 84, 1)
        gfx.drawLine(110, 8, 110, 24)
        ditherBlack(0.5)
        gfx.fillRect(111, 8, 7, 5)
        gfx.setColor(black)
        gfx.drawRect(111, 8, 7, 5)
        -- the bridge: sloped front, dark windows, a door
        ditherBlack(0.3)
        gfx.fillPolygon(44, 24, 52, 10, 90, 10, 92, 24)
        gfx.setColor(black)
        gfx.drawPolygon(44, 24, 52, 10, 90, 10, 92, 24)
        gfx.fillPolygon(50, 18, 54, 13, 72, 13, 72, 18)
        gfx.fillRect(76, 13, 10, 5)
        gfx.drawRect(78, 19, 5, 5)
        gfx.setColor(white)
        gfx.drawLine(56, 14, 70, 14)                       -- glint on the glass
        -- the hull: raised bow on the left, a stripe, portholes
        gfx.setColor(flash and black or white)
        gfx.fillPolygon(0, 18, 14, 24, 119, 24, 119, 38, 110, 45, 22, 45)
        gfx.setColor(black)
        gfx.drawPolygon(0, 18, 14, 24, 119, 24, 119, 38, 110, 45, 22, 45)
        if not flash then
            gfx.fillRect(10, 29, 109, 2)
            for _, px in ipairs({34, 46, 98}) do
                gfx.drawCircleAtPoint(px, 27, 1)
            end
            -- the bottom paint, under the water
            ditherBlack(0.6)
            gfx.fillPolygon(10, WATERLINE, 119, WATERLINE, 119, 38, 110, 45, 22, 45)
        end
        -- rails and a bow turret on the foredeck
        gfx.setColor(black)
        gfx.drawLine(16, 21, 42, 21)
        for x = 18, 42, 6 do gfx.drawLine(x, 21, x, 24) end
        gfx.drawLine(94, 21, 118, 21)
        for x = 96, 118, 6 do gfx.drawLine(x, 21, x, 24) end
        gfx.fillRoundRect(20, 17, 12, 7, 3)
        -- foam: a bow wave, and the wake off the stern
        gfx.setDrawOffset(0, 0)
        gfx.setColor(white)
        for i = 0, 2 do
            local fx = (wave * 3 + i * 4) % 12
            gfx.fillRect(fx, WATERLINE - 1 + (i % 2), 3, 2)
            gfx.fillRect(W - 1 - fx - 3, WATERLINE - 1 + ((i + 1) % 2), 3, 2)
        end
        gfx.setColor(black)
        for i = 0, 2 do
            local fx = (wave * 3 + i * 4) % 12
            gfx.drawPixel(fx + 1, WATERLINE + 1)
        end
    gfx.popContext()
    return img
end

-- a white edge all round (the helicopters have one too)
local function edged(img)
    local out = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(out)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        for dy = -1, 1 do
            for dx = -1, 1 do
                if dx ~= 0 or dy ~= 0 then img:draw(dx, dy) end
            end
        end
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
        img:draw(0, 0)
    gfx.popContext()
    return out
end

local function sinking()
    local img = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(img)
        edged(body(0, 0, false)):drawRotated(W / 2, H / 2, -18)
    gfx.popContext()
    return img
end

local cache = {}

-- the boat's imagetable at a scale (0.6: the fast little one)
function BoatArt.imagetable(scale)
    scale = scale or 1
    if not Assets.exporting then return Assets.scaledImagetable("baked/boat", scale) end
    if cache[scale] then return cache[scale] end
    local frames = {}
    for i = 1, 4 do frames[i] = edged(body((i - 1) // 2, i - 1, false)) end
    frames[5] = edged(body(0, 0, true))
    frames[6] = frames[1]
    for i = 7, 11 do frames[i] = frames[(i - 7) % 4 + 1] end
    frames[12] = sinking()
    local tbl = gfx.imagetable.new(#frames)
    for i, img in ipairs(frames) do
        tbl:setImage(i, scale == 1 and img or img:scaledImage(scale))
    end
    cache[scale] = tbl
    return tbl
end
