-- The lunar landers that come instead of helicopters on the moon (there's
-- no air for a rotor). Drawn in code, facing left like the helicopter art,
-- in an imagetable the same size and layout as the helicopter's, so the
-- same animations, gun mount and hitbox work:
--   1-4 hovering, the thruster plume flickering under it, 5 hit flash,
--   6-11 tilting nose-up (as the helicopter does flying in and out),
--   12 crashing, tipped over, the plume out.

local gfx <const> = playdate.graphics

LanderArt = {}

local W <const>, H <const> = 136, 75   -- (the helicopter's frame)

-- the lander: an angular descent stage on four splayed legs, a faceted
-- cabin on top with windows, a gun pod under the nose (at the helicopter's
-- gun mount), and a thruster bell under the middle. plume 0 is none.
local function body(plume, flash)
    local img = gfx.image.new(W, H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the plume, flickering
        if plume > 0 then
            local len = 10 + plume * 4
            gfx.setColor(white)
            gfx.fillTriangle(60, 52, 76, 52, 68, 52 + len)
            gfx.setColor(black)
            gfx.drawTriangle(60, 52, 76, 52, 68, 52 + len)
            ditherBlack(0.3, gfx.image.kDitherTypeBayer4x4)
            gfx.fillTriangle(63, 52, 73, 52, 68, 52 + len - 6)
        end
        -- legs, splayed, with round footpads
        gfx.setColor(black)
        gfx.setLineWidth(2)
        for _, l in ipairs({{36, 42, 22, 64}, {100, 42, 114, 64}, {52, 46, 46, 66}, {84, 46, 90, 66}}) do
            gfx.drawLine(l[1], l[2], l[3], l[4])
        end
        gfx.setLineWidth(1)
        for _, f in ipairs({{22, 66}, {114, 66}, {46, 68}, {90, 68}}) do
            gfx.setColor(white)
            gfx.fillEllipseInRect(f[1] - 5, f[2] - 2, 10, 4)
            gfx.setColor(black)
            gfx.drawEllipseInRect(f[1] - 5, f[2] - 2, 10, 4)
        end
        -- the thruster bell
        gfx.setColor(black)
        gfx.fillPolygon(62, 44, 74, 44, 78, 53, 58, 53)
        -- the descent stage: a wide octagonal box, foil-wrapped (dithered)
        gfx.setColor(flash and black or white)
        gfx.fillPolygon(30, 30, 40, 24, 98, 24, 108, 30, 108, 42, 98, 46, 40, 46, 30, 42)
        if not flash then
            gfx.setColor(black)
            ditherBlack(0.35, gfx.image.kDitherTypeBayer4x4)
            gfx.fillPolygon(30, 30, 40, 24, 98, 24, 108, 30, 108, 42, 98, 46, 40, 46, 30, 42)
            gfx.setColor(black)
            for x = 44, 96, 13 do gfx.drawLine(x, 25, x, 45) end   -- panel seams
        end
        gfx.setColor(black)
        gfx.drawPolygon(30, 30, 40, 24, 98, 24, 108, 30, 108, 42, 98, 46, 40, 46, 30, 42)
        -- the cabin on top: faceted, two triangular windows facing left
        gfx.setColor(flash and black or white)
        gfx.fillPolygon(40, 24, 46, 8, 60, 2, 84, 2, 94, 10, 96, 24)
        gfx.setColor(black)
        gfx.drawPolygon(40, 24, 46, 8, 60, 2, 84, 2, 94, 10, 96, 24)
        gfx.drawLine(60, 2, 62, 24)
        gfx.drawLine(84, 2, 80, 24)
        gfx.fillPolygon(44, 20, 49, 9, 57, 6, 57, 20)          -- windows
        gfx.setColor(white)
        gfx.drawLine(50, 11, 54, 9)                            -- a glint
        gfx.setColor(black)
        -- antenna dish and an aerial
        gfx.drawLine(88, 4, 94, -2)
        gfx.drawArc(98, 4, 6, 200, 340)
        gfx.drawLine(70, 2, 70, -4)
        -- the gun pod under the nose, at the helicopter's mount (40, 60)
        gfx.fillRect(34, 46, 10, 6)
        gfx.drawLine(38, 52, 40, 58)
        -- RCS thrusters at the corners
        gfx.fillRect(28, 33, 3, 4)
        gfx.fillRect(107, 33, 3, 4)
    gfx.popContext()
    return img
end

-- with a white edge round it, so it shows against the starry dark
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

function LanderArt.imagetable(scale)
    scale = scale or 1
    if not Assets.exporting then return Assets.scaledImagetable("baked/lander", scale) end
    if cache[scale] then return cache[scale] end
    local frames = {}
    for i = 1, 4 do frames[i] = edged(body(({3, 2, 3, 1})[i], false)) end
    frames[5] = edged(body(2, true))
    frames[6] = frames[1]
    for i = 7, 11 do frames[i] = tilted(frames[(i - 7) % 4 + 1], (i - 6) * 3) end   -- nose up, to the right
    frames[12] = tilted(edged(body(0, false)), -28)
    local tbl = gfx.imagetable.new(#frames)
    for i, img in ipairs(frames) do
        tbl:setImage(i, scale == 1 and img or img:scaledImage(scale))
    end
    cache[scale] = tbl
    return tbl
end
