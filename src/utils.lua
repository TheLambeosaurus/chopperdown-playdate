local gfx <const> = playdate.graphics

-- Flip to true while developing: enables logging and the FPS counter.
DEBUG = false

-- The debug panel in the system menu (it takes the "restart" slot: the
-- menu only fits three items; restart is in the panel instead). Set false
-- for a release build to get "restart" back.
DEBUG_PANEL = false

-- Only prints when DEBUG is on. Pass extra args instead of concatenating
-- so the string isn't built when logging is off.
function log(...)
    if DEBUG then
        print(...)
    end
end

function clamp(value, low, high)
    if value < low then return low end
    if value > high then return high end
    return value
end

-- Angle in degrees from (x1,y1) to (x2,y2), normalized to [0, 360).
-- 0 = right, 90 = down, 180 = left, 270 = up (screen coordinates).
function angleTo(x1, y1, x2, y2)
    return math.deg(math.atan(y2 - y1, x2 - x1)) % 360
end

-- The launch angle (screen degrees) that lands a shot thrown at speed `v`
-- with gravity `g` (both per frame) on (tx, ty) from (x, y). Takes the low
-- arc; if the target is out of reach, throws at 45 degrees toward it.
function ballisticAngle(x, y, tx, ty, v, g)
    local dx, up = tx - x, y - ty
    if math.abs(dx) < 1 then return up >= 0 and 270 or 90 end
    local v2 = v * v
    local disc = v2 * v2 - g * (g * dx * dx + 2 * up * v2)
    local theta = 45
    if disc >= 0 then
        theta = math.deg(math.atan((v2 - math.sqrt(disc)) / (g * math.abs(dx))))
    end
    if dx >= 0 then return (360 - theta) % 360 end
    return 180 + theta
end

-- Loading images from disk is slow on device, so every image and
-- imagetable is loaded once and shared.
Assets = {exporting = false}
local imageCache = {}
local imagetableCache = {}

function Assets.image(path)
    local img = imageCache[path]
    if not img then
        img = gfx.image.new(path)
        assert(img, "missing image: " .. path)
        imageCache[path] = img
    end
    return img
end

function Assets.imagetable(path)
    local tbl = imagetableCache[path]
    if not tbl then
        tbl = gfx.imagetable.new(path)
        assert(tbl, "missing imagetable: " .. path)
        imagetableCache[path] = tbl
    end
    return tbl
end

-- An imagetable scaled down (or up) for smaller variants such as the scout
-- helicopter. Built once per path and scale.
local scaledCache = {}

function Assets.scaledImagetable(path, scale)
    if scale == 1 then return Assets.imagetable(path) end
    local key = path .. "@" .. scale
    local tbl = scaledCache[key]
    if not tbl then
        local source = Assets.imagetable(path)
        tbl = gfx.imagetable.new(#source)
        for i = 1, #source do
            tbl:setImage(i, source[i]:scaledImage(scale))
        end
        scaledCache[key] = tbl
    end
    return tbl
end

-- Sets a black dither pattern by how much of the area is black: 0 nothing,
-- 1 solid. (setDitherPattern's alpha for black is the *white* fraction:
-- 0.1 draws 90% black. Measured on the Playdate runtime; see
-- tests/sim/levels_simtest.lua.)
function ditherBlack(coverage, ditherType)
    playdate.graphics.setDitherPattern(1 - coverage, ditherType or playdate.graphics.image.kDitherTypeBayer4x4)
end

-- gfx.drawTextAligned without its garbage (it allocates about 700 bytes a
-- call): one line of text in `font` (the font being drawn with), right- or
-- centre-aligned on x
function drawTextAt(text, x, y, align, font)
    local w = font:getTextWidth(text)
    if align == kTextAlignment.right then
        x -= w
    elseif align == kTextAlignment.center then
        x -= w // 2
    end
    playdate.graphics.drawText(text, x, y)
end
