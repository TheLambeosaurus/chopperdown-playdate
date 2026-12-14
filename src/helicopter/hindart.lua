-- The Hind: a heavy rocket gunship, drawn in code, facing left like the
-- helicopter art, in an imagetable the same size and layout as the
-- helicopter's (so the same animations, gun mount and hitbox work):
--   1-4 the rotor turning, 5 hit flash, 6-11 tilting nose-up (flying in
--   and out), 12 crashing, the rotor stopped.
-- A long dark body, two stepped bubble cockpits (gunner in front, pilot up
-- behind), a chin gun where the helicopter's gun mounts, stub wings with a
-- rocket pod under each, a long tail boom with a fin and a tail rotor.
-- Rocket pods flash white when it's about to fire (podsLit frames: the
-- same layout again, 13-24).

local gfx <const> = playdate.graphics

HindArt = {}

local W <const>, H <const> = 136, 75   -- (the helicopter's frame)

-- turn 1..4 (the rotor), flash (hit: the body black), lit (pods glowing)
local function body(turn, flash, lit)
    local img = gfx.image.new(W, H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the tail boom out to the right, a fin and the tail rotor
        gfx.setColor(white)
        gfx.fillPolygon(84, 30, 128, 26, 128, 32, 86, 42)
        gfx.setColor(black)
        ditherBlack(0.55, gfx.image.kDitherTypeBayer4x4)
        gfx.fillPolygon(84, 30, 128, 26, 128, 32, 86, 42)
        gfx.setColor(black)
        gfx.drawPolygon(84, 30, 128, 26, 128, 32, 86, 42)
        gfx.fillPolygon(122, 10, 130, 10, 132, 30, 124, 30)            -- the fin
        local tr = ({{-7, 0}, {-5, -5}, {0, -7}, {5, -5}})[turn]
        gfx.drawLine(126 + tr[1], 18 + tr[2], 126 - tr[1], 18 - tr[2])   -- tail rotor
        gfx.drawCircleAtPoint(126, 18, 7)
        -- the body: long and angular, the nose down to the left
        local hull = {20, 44, 30, 30, 50, 24, 88, 24, 96, 32, 92, 46, 70, 52, 34, 52}
        gfx.setColor(flash and black or white)
        gfx.fillPolygon(table.unpack(hull))
        if not flash then
            gfx.setColor(black)
            ditherBlack(0.5, gfx.image.kDitherTypeBayer4x4)
            gfx.fillPolygon(table.unpack(hull))
            -- camouflage blotches
            ditherBlack(0.8, gfx.image.kDitherTypeBayer4x4)
            gfx.fillEllipseInRect(58, 30, 14, 8)
            gfx.fillEllipseInRect(76, 38, 10, 6)
        end
        gfx.setColor(black)
        gfx.drawPolygon(table.unpack(hull))
        -- the two stepped cockpits: the gunner's in the nose, the pilot's up behind
        for _, c in ipairs({{24, 32, 16, 12}, {40, 22, 18, 13}}) do
            gfx.setColor(white)
            gfx.fillEllipseInRect(c[1], c[2], c[3], c[4])
            gfx.setColor(black)
            ditherBlack(0.25, gfx.image.kDitherTypeBayer4x4)
            gfx.fillEllipseInRect(c[1], c[2], c[3], c[4])
            gfx.setColor(black)
            gfx.drawEllipseInRect(c[1], c[2], c[3], c[4])
            gfx.drawLine(c[1] + c[3] // 2, c[2], c[1] + c[3] // 2, c[2] + c[4])   -- the frame
            gfx.setColor(white)
            gfx.drawLine(c[1] + 3, c[2] + 3, c[1] + 6, c[2] + 2)                  -- a glint
            gfx.setColor(black)
        end
        -- the engine housing and exhausts on top, the rotor mast
        gfx.fillRoundRect(52, 16, 34, 9, 3)
        gfx.setColor(white)
        for x = 56, 80, 6 do gfx.drawLine(x, 18, x, 22) end                     -- intake slats
        gfx.setColor(black)
        gfx.fillRect(84, 18, 8, 4)                                              -- exhaust
        gfx.fillRect(66, 9, 4, 8)
        -- the stub wing, a rocket pod hanging under it
        gfx.fillPolygon(58, 40, 86, 40, 92, 44, 60, 44)
        local podX, podY = 62, 46
        gfx.setColor(white)
        gfx.fillRoundRect(podX, podY, 22, 8, 3)
        gfx.setColor(black)
        if not lit then
            ditherBlack(0.6, gfx.image.kDitherTypeBayer4x4)
            gfx.fillRoundRect(podX, podY, 22, 8, 3)
            gfx.setColor(black)
        end
        gfx.drawRoundRect(podX, podY, 22, 8, 3)
        for y = podY + 2, podY + 5, 3 do                                        -- the tubes' mouths
            gfx.setColor(lit and black or white)
            gfx.fillCircleAtPoint(podX + 3, y, 1)
        end
        gfx.setColor(black)
        -- the chin gun, at the helicopter's mount (40, 60)
        gfx.fillCircleAtPoint(38, 54, 4)
        gfx.drawLine(38, 56, 40, 60)
        -- skids? none: wheels, tucked up
        gfx.fillCircleAtPoint(36, 56, 2)
        gfx.fillCircleAtPoint(82, 54, 3)
        -- the main rotor: five blades blurring, foreshortened as it turns
        ditherBlack(0.85, gfx.image.kDitherTypeBayer4x4)
        gfx.fillEllipseInRect(6, 4, 124, 6)
        gfx.setColor(black)
        local half = ({60, 40, 14, 40})[turn]
        gfx.fillRect(68 - half, 5, half * 2, 3)
        gfx.fillRect(64, 4, 8, 6)                                               -- hub
    gfx.popContext()
    return img
end

-- with a white edge round it, so it shows on any background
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

local function tilted(img, angle)
    local out = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(out)
        img:drawRotated(W / 2, H / 2, angle)
    gfx.popContext()
    return out
end

local cache = {}

-- frames 1-12 as the helicopter's; 13-24 the same with the pods lit
function HindArt.imagetable(scale)
    scale = scale or 1
    if not Assets.exporting then return Assets.scaledImagetable("baked/hind", scale) end
    if cache[scale] then return cache[scale] end
    local frames = {}
    for set = 0, 1 do
        local lit = set == 1
        local base = set * 12
        for i = 1, 4 do frames[base + i] = edged(body(i, false, lit)) end
        frames[base + 5] = edged(body(1, true, lit))
        frames[base + 6] = frames[base + 1]
        for i = 7, 11 do frames[base + i] = tilted(frames[base + (i - 7) % 4 + 1], (i - 6) * 3) end
        frames[base + 12] = tilted(edged(body(1, false, false)), -28)
    end
    local tbl = gfx.imagetable.new(#frames)
    for i, img in ipairs(frames) do
        tbl:setImage(i, scale == 1 and img or img:scaledImage(scale))
    end
    cache[scale] = tbl
    return tbl
end
