-- The map weapons' guns, drawn in code (gun_ammo_types: GUN_TYPE entries
-- with `art`): their sheets, HUD icons and shots, in the style of the new
-- look's guns (tools/weapon_art.py): solid black bodies with white detail,
-- a 1 px white rim round the black so they read on dithered scenery, white
-- flashes with a black edge, and smoke (black with no rim) that thins out.
--
-- GunArt.sheet(name)       imagetable, 14 frames laid out like every gun
--                          sheet (7 facing right, then the same 7 flipped
--                          top to bottom for aiming left): 1 idle and
--                          loaded, 2-6 firing, 7 idle not loaded. The
--                          barrel runs along the middle row; the sheet is
--                          laid out round the middle of all 7 frames' art.
-- GunArt.icon(name)        the HUD's picture of it (the loaded frame with
--                          no rim, cropped, at most 15 px tall)
-- GunArt.shot(name)        its shot's image, facing right (nil: none)
-- GunArt.MUZZLE[name]      px in from the sheet's right edge to the muzzle
--
-- Each is drawn once, the first time it's asked for, and kept.

local gfx <const> = playdate.graphics
local floor <const>, max <const>, min <const>, abs <const> = math.floor, math.max, math.min, math.abs
local sqrt <const>, cos <const>, sin <const>, rad <const> = math.sqrt, math.cos, math.sin, math.rad

GunArt = {}

GunArt.NAMES = {"BOOMERANG", "FROST", "TORPEDO", "FLAMER", "MORTAR", "STORM", "TRACTOR"}
-- (the sheets check these against the art when they're drawn)
GunArt.MUZZLE = {
    BOOMERANG = 4, FROST = 20, TORPEDO = 14, FLAMER = 15, MORTAR = 17, STORM = 9, TRACTOR = 9,
}

local ICON_MAX_H <const> = 15   -- the HUD is 16 px tall

local function round(v) return floor(v + 0.5) end

-- ------------------------------------------------------------------ frames
-- A frame's pixels in design coordinates: x along the barrel, y down from
-- its axis (row 0). B black, W white, S smoke (black that gets no rim).
-- `ox` shifts what's drawn along the barrel (the recoil).

local B <const>, W <const>, S <const> = 1, 2, 3
local CHARS <const> = {["#"] = B, o = W, [":"] = S}
local OFF_X <const>, OFF_Y <const>, ROW <const> = 512, 256, 1024

local function key(x, y) return (y + OFF_Y) * ROW + x + OFF_X end
local function keyX(k) return k % ROW - OFF_X end
local function keyY(k) return k // ROW - OFF_Y end

local Frame = {}
Frame.__index = Frame

local function newFrame()
    return setmetatable({px = {}, ox = 0}, Frame)
end

function Frame:put(x, y, c)
    self.px[key(x + self.ox, y)] = c or B
end

function Frame:erase(x, y)
    self.px[key(x + self.ox, y)] = nil
end

function Frame:rect(x1, y1, x2, y2, c)
    for y = y1, y2 do
        for x = x1, x2 do self:put(x, y, c) end
    end
end

-- a black outline, filled
function Frame:box(x1, y1, x2, y2, fill)
    self:rect(x1, y1, x2, y2, B)
    if x2 - x1 > 1 and y2 - y1 > 1 then self:rect(x1 + 1, y1 + 1, x2 - 1, y2 - 1, fill or W) end
end

function Frame:line(x1, y1, x2, y2, c)
    local n = max(abs(x2 - x1), abs(y2 - y1), 1)
    for i = 0, n do
        self:put(round(x1 + (x2 - x1) * i / n), round(y1 + (y2 - y1) * i / n), c)
    end
end

-- c, or pattern(x, y) -> colour or nil for a dithered fill
function Frame:disc(cx, cy, r, c, pattern)
    for y = floor(cy - r), -floor(-(cy + r)) do
        for x = floor(cx - r), -floor(-(cx + r)) do
            if (x - cx) ^ 2 + (y - cy) ^ 2 <= r * r then
                local col = c
                if pattern then col = pattern(x, y) end
                if col then self:put(x, y, col) end
            end
        end
    end
end

-- the pixels in the box where inside(x, y): black round the edge, `fill`
-- (default white) within
function Frame:shape(x1, y1, x2, y2, inside, fill)
    for y = y1, y2 do
        for x = x1, x2 do
            if inside(x, y) then
                local edge = not (inside(x - 1, y) and inside(x + 1, y) and inside(x, y - 1) and inside(x, y + 1))
                self:put(x, y, edge and B or (fill or W))
            end
        end
    end
end

-- a glow: white where inside(x, y), edged in black just outside it
function Frame:flare(x1, y1, x2, y2, inside, edge)
    for y = floor(y1) - 1, -floor(-y2) + 1 do
        for x = floor(x1) - 1, -floor(-x2) + 1 do
            if inside(x, y) then
                self:put(x, y, W)
            elseif inside(x - 1, y) or inside(x + 1, y) or inside(x, y - 1) or inside(x, y + 1) then
                if not self.px[key(x + self.ox, y)] then self:put(x, y, edge or B) end
            end
        end
    end
end

-- art: rows of '#' black, 'o' white, ':' smoke, anything else clear, its
-- top-left at (x0, y0)
function Frame:stamp(art, x0, y0)
    for y, row in ipairs(art) do
        for x = 1, #row do
            local c = CHARS[row:sub(x, x)]
            if c then self:put(x0 + x - 1, y0 + y - 1, c) end
        end
    end
end

-- draws another frame in front, with a white edge round its black
function Frame:over(other)
    local px, opx = self.px, other.px
    for k, c in pairs(opx) do
        if c == B then
            for dy = -1, 1 do
                for dx = -1, 1 do
                    local n = k + dy * ROW + dx
                    if not opx[n] then px[n] = W end
                end
            end
        end
    end
    for k, c in pairs(opx) do px[k] = c end
end

-- left, top, right, bottom (+1 all round for the rim when rim)
function Frame:bbox(rim)
    local l, t, r, b = math.huge, math.huge, -math.huge, -math.huge
    for k in pairs(self.px) do
        local x, y = keyX(k), keyY(k)
        l, r, t, b = min(l, x), max(r, x), min(t, y), max(b, y)
    end
    local e = rim and 1 or 0
    return l - e, t - e, r + e, b + e
end

-- drawn into a w x h image with (left, top) at its top-left corner; rim:
-- white round the black (not smoke); flip: top to bottom
function Frame:render(left, top, w, h, rim, flip)
    local img = gfx.image.new(w, h, gfx.kColorClear)
    local px = self.px
    local function at(x, y)
        local iy = y - top
        if flip then iy = h - 1 - iy end
        gfx.drawPixel(x - left, iy)
    end
    gfx.pushContext(img)
        if rim then
            gfx.setColor(gfx.kColorWhite)
            for k, c in pairs(px) do
                if c == B then
                    for dy = -1, 1 do
                        for dx = -1, 1 do
                            if not px[k + dy * ROW + dx] then at(keyX(k) + dx, keyY(k) + dy) end
                        end
                    end
                end
            end
        end
        for k, c in pairs(px) do
            gfx.setColor(c == W and gfx.kColorWhite or gfx.kColorBlack)
            at(keyX(k), keyY(k))
        end
    gfx.popContext()
    return img
end

-- ----------------------------------------------------------------- helpers

local BAYER <const> = {{0, 8, 2, 10}, {12, 4, 14, 6}, {3, 11, 1, 9}, {15, 7, 13, 5}}

local function bayer(x, y) return BAYER[y % 4 + 1][x % 4 + 1] end

-- the distance from (x, y) to the segment (x1, y1)-(x2, y2)
local function segDist(x, y, x1, y1, x2, y2)
    local dx, dy = x2 - x1, y2 - y1
    local t = ((x - x1) * dx + (y - y1) * dy) / (dx * dx + dy * dy)
    t = max(0, min(1, t))
    local ex, ey = x1 + dx * t - x, y1 + dy * t - y
    return sqrt(ex * ex + ey * ey)
end

-- how far back the gun is in firing frame k (0-based): kick px on the
-- shot, easing back
local function recoiled(k, kick)
    if k >= 1 then return max(0, kick - (k - 1)) end
    return 0
end

local FLASH_MID <const> = {
    "..#....",
    "##o##.#",
    "ooooooo#",
    "##o##.#",
    "..#....",
}
local FLASH_SMALL <const> = {
    ".#..",
    "#oo#",
    ".#..",
}
local WISP <const> = {
    {".:.:", ":.:.", ".:.:"},
    {"..:.:", ".:.:.", "..:.."},
    {"...:.", "..:..", "....."},
}

-- each is stamped with its middle row on y and its left column just past
-- the barrel's end
local function flash(f, art, tip, y)
    f.ox = 0
    f:stamp(art, tip + 1, (y or 0) - #art // 2)
end

local function wisp(f, k, tip, y)
    f.ox = 0
    f:stamp(WISP[k + 1], tip + 1 + k, (y or 0) - 1 - k)
end

-- puffs of smoke billowing out along the barrel and thinning (k 2-5):
-- an outlined grey at first. puffs: {dx, dy, r} from (x, 0); dir +1
-- forward, -1 back
local function puffs(f, k, x, list, dir, scale)
    f.ox = 0
    scale = scale or 1
    local density = ({[2] = 8, [3] = 6, [4] = 3, [5] = 1})[k]
    if not density then return end
    for _, p in ipairs(list) do
        local cx = x + dir * (p[1] * scale + (k - 2) * 1.5)
        local cy = p[2] * scale
        local r = (p[3] + (k - 2) * 0.8) * scale * 0.85
        if k <= 3 then f:disc(cx, cy, r + 1, k == 2 and B or S) end
        f:disc(cx, cy, r, nil, function(px, py)
            if bayer(px, py) < density then return S end
            return k <= 3 and W or nil
        end)
    end
end

-- lays the 7 frames out round the middle of all their art: the sheet (the
-- 7, then the same flipped top to bottom), the icon (the loaded frame, no
-- rim, cropped to 15 px tall at most) and the muzzle's inset. tip: the
-- design x of the barrel's end (shots start just past it)
local function layout(name, frames, tip)
    local left, right, reach = math.huge, -math.huge, 0
    for _, f in ipairs(frames) do
        local l, t, r, b = f:bbox(true)
        left, right = min(left, l), max(right, r)
        reach = max(reach, -t, b)
    end
    local w, h = right - left + 1, reach * 2 + 1
    local sheet = gfx.imagetable.new(14)
    for i, f in ipairs(frames) do
        sheet:setImage(i, f:render(left, -reach, w, h, true, false))
        sheet:setImage(i + 7, f:render(left, -reach, w, h, true, true))
    end
    local l, t, r, b = frames[1]:bbox(false)
    if b - t + 1 > ICON_MAX_H then
        t, b = -(ICON_MAX_H // 2), ICON_MAX_H // 2
    end
    local icon = frames[1]:render(l, t, r - l + 1, b - t + 1, false, false)
    -- the muzzle is just past the tip: right + 1 - (tip + 1) in from the edge
    assert(GunArt.MUZZLE[name] == right - tip,
        name .. " muzzle: the art says " .. (right - tip) .. ", GunArt.MUZZLE says " .. tostring(GunArt.MUZZLE[name]))
    return sheet, icon
end

-- a shot: f's art in an image just big enough for it and its rim
local function shotImage(f)
    local l, t, r, b = f:bbox(true)
    return f:render(l, t, r - l + 1, b - t + 1, true, false)
end

-- ---------------------------------------------------------------- the guns
-- Each returns its 7 frames (1 loaded, 2-6 firing, 7 empty) and the
-- barrel's end. (x, y): x along the barrel from about where it's held, y
-- down from the barrel's axis.

-- the boomerang seen flat, its elbow at (ex, ey) pointing right, its arms
-- len back and spread out either side, thick px from their middles
local function boomerangShape(f, ex, ey, len, spread, thick)
    local tx, ty1, ty2 = ex - len, ey - spread, ey + spread
    local inside = function(x, y)
        return segDist(x, y, ex, ey, tx, ty1) <= thick or segDist(x, y, ex, ey, tx, ty2) <= thick
    end
    f:shape(floor(tx - thick - 1), floor(ty1 - thick - 1), -floor(-(ex + thick + 1)), -floor(-(ty2 + thick + 1)),
        inside, B)
    -- painted dots along each arm
    for i = 1, 3 do
        local t = i / 4
        f:put(round(ex - len * t), round(ey - spread * t), W)
        f:put(round(ex - len * t), round(ey + spread * t), W)
    end
end

-- a crossbow that throws boomerangs: a carved stock, the bow's limbs and
-- its string drawn back, the boomerang sat on the rail in front
local function boomerang()
    local function body(x, drawn, loaded)
        local f = newFrame()
        f.ox = x
        f:rect(-17, -2, -15, 2)                -- butt
        f:rect(-16, -1, -16, 1, W)
        f:rect(-14, -1, -3, 1)                 -- stock
        f:rect(-13, 0, -7, 0, W)               -- (grain)
        f:rect(-9, 2, -7, 5)                   -- grip
        f:rect(-10, 5, -8, 6)
        f:rect(-6, 2, -4, 2)                   -- trigger guard
        f:put(-4, 3)
        f:rect(-2, -1, 14, 1)                  -- the rail
        f:rect(0, 0, 13, 0, W)                 -- (its groove)
        f:rect(-3, -2, -1, -2)                 -- the catch
        -- the limbs, bending forward from the rail
        local bend = drawn and 0 or 1
        f:rect(5, -3, 7, -2)
        f:rect(4 + bend, -5, 6 + bend, -4)
        f:rect(3 + bend * 2, -7, 4 + bend * 2, -6)
        f:rect(5, 2, 7, 3)
        f:rect(4 + bend, 4, 6 + bend, 5)
        f:rect(3 + bend * 2, 6, 4 + bend * 2, 7)
        f:put(6, -2, W)                        -- (lashings)
        f:put(6, 2, W)
        -- the string: back to the catch, or slack across the limbs' tips
        if drawn then
            f:line(3, -7, -2, -3)
            f:line(3, 7, -2, 3)
            f:rect(-2, -2, -2, 2)
        else
            f:rect(4 + bend * 2, -6, 4 + bend * 2, 6)
        end
        if loaded then
            local b = newFrame()
            boomerangShape(b, 20 + x, 0, 8, 6, 1.4)
            f:over(b)
        end
        return f
    end
    local frames = {}
    for k = 0, 6 do
        local r = recoiled(k, 1)
        local f = body(-r, k == 0, k == 0)
        local tip = 21 - r
        f.ox = 0
        if k == 1 then
            -- a whoosh where it was: it's spinning away
            f:flare(14, -6, 22, 6, function(x, y)
                local d = sqrt((x - 10) ^ 2 + y * y * 1.5)
                return x >= 15 and d >= 8 and d <= 9.3
            end)
        elseif k == 2 then
            for _, y in ipairs({-4, 0, 4}) do f:rect(tip - 5 + abs(y) // 2, y, tip - 2 + abs(y) // 2, y, S) end
        elseif k == 3 then
            for _, y in ipairs({-4, 0, 4}) do f:rect(tip - 1 + abs(y) // 2, y, tip + 1 + abs(y) // 2, y, S) end
        elseif k == 4 then
            wisp(f, 1, 14, 0)
        end
        frames[#frames + 1] = f
    end
    return frames, 21
end

-- frost cannon: a bulky gun with a frost tank on its back, a collared
-- barrel, a bell of a muzzle with icicles hanging off it
local function frost()
    local function body(x, charged)
        local f = newFrame()
        f.ox = x
        f:rect(-18, -3, -17, 3)                -- butt
        f:rect(-16, -2, -12, 1)                -- stock
        f:rect(-15, -1, -13, -1, W)
        f:rect(-11, -3, 3, 3)                  -- the body
        f:erase(-11, -3) f:erase(3, -3) f:erase(-11, 3) f:erase(3, 3)
        f:rect(-9, 0, 1, 0, W)                 -- (a seam)
        f:put(-9, -2, W) f:put(-7, -2, W)      -- (dials)
        f:rect(-8, 4, -6, 7)                   -- grip
        f:rect(-5, 4, -3, 4)                   -- trigger guard
        f:put(-3, 5)
        -- the frost tank on top, a snowflake on it while it's charged
        f:shape(-10, -7, 0, -3, function(xx, yy)
            if yy < -7 or yy > -3 or xx < -10 or xx > 0 then return false end
            return not ((yy == -7 or yy == -3) and (xx == -10 or xx == 0))
        end, charged and W or B)
        if charged then
            f:put(-5, -5) f:put(-6, -6) f:put(-4, -6) f:put(-6, -4) f:put(-4, -4)
            f:put(-7, -5) f:put(-3, -5)
        else
            f:put(-8, -5, W)                   -- (a glint)
        end
        f:rect(1, -5, 3, -5)                   -- a pipe to the barrel
        f:rect(3, -4, 3, -3)
        f:rect(4, -2, 11, 2)                   -- the barrel
        f:rect(6, -3, 7, 3)                    -- collars
        f:rect(10, -3, 10, 3)
        f:put(5, -1, W) f:put(8, 1, W) f:put(9, -1, W)   -- (frost)
        f:rect(12, -3, 12, 3)                  -- the bell
        f:rect(13, -4, 14, 4)
        f:rect(14, -2, 14, 2, W)
        f:put(13, 5) f:put(13, 6) f:put(14, 5) -- icicles
        f:put(8, 3) f:put(8, 4)
        f:put(5, 3)
        return f
    end
    local frames = {}
    for k = 0, 6 do
        local r = recoiled(k, 2)
        local f = body(-r, k ~= 6)
        local tip = 14 - r
        f.ox = 0
        if k == 1 then
            -- a burst of frost: a snowflake of white edged in black
            local cx = tip + 6
            f:flare(cx - 4, -4, cx + 4, 4, function(xx, yy)
                local dx, dy = xx - cx, yy
                if dx * dx + dy * dy <= 2 then return true end
                if abs(dy) <= 3 and dx == 0 then return true end
                if abs(dx) <= 4 and dy == 0 then return true end
                return abs(dx) == abs(dy) and abs(dx) <= 3
            end)
        elseif k >= 2 and k <= 5 then
            puffs(f, k, tip, {{4, 0, 2.5}, {8, -2, 2.5}, {8, 2, 2.5}, {12, 0, 3}}, 1)
            -- flakes drifting out of the mist
            local flakes = {{6, -5}, {11, 5}, {14, -4}, {17, 2}}
            for i, p in ipairs(flakes) do
                if i <= 6 - k then
                    local fx, fy = tip + p[1] + k, p[2] + (p[2] > 0 and 1 or -1) * (k - 2) // 2
                    f:put(fx, fy, B) f:put(fx - 1, fy, S) f:put(fx + 1, fy, S)
                    f:put(fx, fy - 1, S) f:put(fx, fy + 1, S)
                end
            end
        end
        frames[#frames + 1] = f
    end
    return frames, 14
end

local BUBBLE_S <const> = {".#.", "#.#", ".#."}
local BUBBLE_L <const> = {".##.", "#o.#", "#..#", ".##."}

-- torpedo launcher: a banded tube with a hatch at the back, a periscope
-- sight, and the torpedo's nose showing at the mouth
local function torpedo()
    local function body(x, loaded)
        local f = newFrame()
        f.ox = x
        f:rect(-18, -4, -16, 4)                -- the breech hatch
        f:rect(-17, -2, -17, 2, W)
        f:put(-17, 0)
        f:rect(-15, -3, 10, 3)                 -- the tube
        f:rect(-14, -2, 9, -2, W)              -- (a shine)
        for _, xx in ipairs({-11, -2, 7}) do   -- bands
            f:rect(xx, -4, xx + 1, 4)
        end
        f:rect(-6, -6, -3, -5)                 -- the periscope sight
        f:rect(-6, -7, -5, -7)
        f:put(-3, -6, W)
        f:rect(-5, -4, -4, -4)
        f:rect(-10, 4, -8, 6)                  -- grip
        f:rect(-11, 6, -9, 7)
        f:rect(-7, 4, -6, 4)
        f:rect(2, 4, 4, 6)                     -- fore grip
        f:rect(11, -4, 12, 4)                  -- the mouth
        if loaded then
            -- the torpedo's nose: a rounded white cone with a band
            f:shape(12, -3, 19, 3, function(xx, yy)
                if xx < 12 then return false end
                return (xx - 12) ^ 2 / 42 + yy * yy / 10 <= 1
            end)
            f:rect(14, -2, 14, 2)
            f:put(17, -1)
        else
            f:rect(11, -2, 12, 2, W)           -- the empty tube
            f:rect(12, -1, 12, 1)
        end
        return f
    end
    local frames = {}
    for k = 0, 6 do
        local r = recoiled(k, 2)
        local f = body(-r, k == 0)
        local tip = 12 - r
        if k == 1 then
            flash(f, FLASH_MID, tip)
        end
        -- bubbles boiling out of the mouth and rising
        local bubbles = {
            [1] = {{0, -5, BUBBLE_S}, {3, 4, BUBBLE_S}},
            [2] = {{1, -4, BUBBLE_L}, {6, 0, BUBBLE_S}, {2, 4, BUBBLE_S}},
            [3] = {{3, -5, BUBBLE_L}, {8, -1, BUBBLE_S}, {4, 3, BUBBLE_L}},
            [4] = {{5, -6, BUBBLE_S}, {9, -3, BUBBLE_L}, {6, 1, BUBBLE_S}},
            [5] = {{10, -6, BUBBLE_S}, {7, -2, BUBBLE_S}},
        }
        f.ox = 0
        for _, b in ipairs(bubbles[k] or {}) do
            f:stamp(b[3], tip + 1 + b[1], b[2] - #b[3] // 2)
        end
        frames[#frames + 1] = f
    end
    return frames, 12
end

local PILOT_LIT <const> = {".##..", "#oo##", ".##.."}
local PILOT_LOW <const> = {".#.", "#o#", ".#."}

-- flamethrower: a fuel tank slung under it, a long perforated nozzle and
-- a pilot light flickering under the tip
local function flamer()
    local function body(x, pilot)
        local f = newFrame()
        f.ox = x
        f:rect(-19, -2, -17, 2)                -- butt
        f:rect(-16, -1, -12, 1)
        f:rect(-11, -3, -1, 2)                 -- the body
        f:rect(-10, -1, -3, -1, W)
        f:rect(-7, -5, -4, -4)                 -- the valve wheel
        f:put(-6, -5, W)
        f:rect(-6, -3, -5, -3)
        -- the fuel tank slung underneath, with a hazard band
        f:shape(-16, 3, -4, 7, function(xx, yy)
            if yy < 3 or yy > 7 or xx < -16 or xx > -4 then return false end
            return not ((yy == 3 or yy == 7) and (xx == -16 or xx == -4))
        end)
        for xx = -12, -8 do
            for yy = 4, 6 do
                if (xx + yy) % 4 < 2 then f:put(xx, yy) end
            end
        end
        f:rect(-1, 3, 1, 5)                    -- grip
        f:rect(-2, 6, 0, 7)
        f:rect(0, -2, 11, 1)                   -- the heat shield
        for xx = 1, 10, 2 do f:put(xx, -1, W) f:put(xx + 1, 0, W) end
        f:rect(12, -1, 17, 0)                  -- the nozzle
        f:rect(18, -2, 19, 1)
        f:rect(15, 1, 16, 2)                   -- the pilot light's jet
        f.ox = 0
        if pilot == 2 then
            f:stamp(PILOT_LIT, x + 17, 2)
        elseif pilot == 1 then
            f:stamp(PILOT_LOW, x + 17, 2)
        end
        return f
    end
    -- a tongue of flame: swelling out of the nozzle, ragged, licking up
    local function tongue(f, tip, len, half, seed)
        local x0 = tip + 1
        f.ox = 0
        f:flare(x0, -half - 2, x0 + len, half + 2, function(xx, yy)
            local t = (xx - x0) / len
            if t < 0 or t > 1 then return false end
            local env = t < 0.35 and (0.4 + t / 0.35 * 0.6) or (1 - (t - 0.35) / 0.65) ^ 0.7
            local top = -half * env - 1.2 * sin(xx * 2.1 + seed) * t
            local bottom = half * env * 0.8 + 1.0 * sin(xx * 1.7 + seed * 2) * t
            return yy >= top and yy <= bottom
        end)
        -- black flickers in its outer half
        for xx = x0 + len // 2, x0 + len do
            for yy = -half - 1, half + 1 do
                if f.px[key(xx, yy)] == W and bayer(xx + seed, yy) < 3 then f.px[key(xx, yy)] = S end
            end
        end
        -- a lick of flame breaking off the top
        f:flare(x0 + len - 3, -half - 2, x0 + len - 1, -half - 1, function(xx, yy)
            return yy == round(-half - 1.5) and xx >= x0 + len - 3 + seed % 2 and xx <= x0 + len - 2 + seed % 2
        end)
    end
    local frames = {}
    local pilots = {2, 2, 2, 2, 1, 1, 1}
    for k = 0, 6 do
        local r = k == 1 and 1 or 0
        local f = body(-r, pilots[k + 1])
        local tip = 19 - r
        if k == 1 then
            tongue(f, tip, 9, 2.5, 0)
        elseif k == 2 then
            tongue(f, tip, 12, 3.5, 2)
        elseif k == 3 then
            tongue(f, tip, 11, 3, 5)
        elseif k == 4 then
            tongue(f, tip, 7, 2, 1)
        elseif k == 5 then
            wisp(f, 1, tip)
        end
        frames[#frames + 1] = f
    end
    return frames, 19
end

local FLICKER <const> = {".#.", "#o#", "#o#", ".#."}

-- moonshine mortar: a stubby, fat tube, a whiskey barrel's pale hooped staves, a
-- flared mouth and a knob at the back; loaded, the jug's white shoulder
-- and neck poke out of the mouth, its rag lit
local function mortar()
    local function body(x, loaded)
        local f = newFrame()
        f.ox = x
        f:rect(-15, -1, -14, 1)                -- the knob
        f:rect(-13, -3, -12, 3)                -- the back cap
        f:box(-11, -5, 5, 5, W)                -- the tube: pale staves,
        f:erase(-11, -5) f:erase(-11, 5)
        f:rect(-5, -2, -1, -2)                 -- (a seam)
        for xx = -10, 4 do                     -- (shaded underneath)
            if xx % 2 == 0 then f:put(xx, 3, S) else f:put(xx, 4, S) end
        end
        for _, xx in ipairs({-8, 1}) do        -- black hoops
            f:rect(xx, -6, xx + 1, 6)
        end
        f:rect(6, -6, 6, 6)                    -- the flared mouth
        f:rect(7, -7, 8, 7)
        f:rect(8, -5, 8, 5, W)
        f:rect(-5, 6, -3, 8)                   -- grip
        f:rect(-2, 6, -1, 6)
        if loaded then
            local j = newFrame()
            j:shape(8 + x, -5, 14 + x, 5, function(xx, yy)   -- the jug's shoulder
                return xx >= 8 + x and (xx - 8 - x) ^ 2 / 36 + yy * yy / 22 <= 1
            end)
            j:rect(11 + x, -3, 11 + x, 3)      -- (its glaze line)
            j:box(14 + x, -1, 16 + x, 1, W)    -- the neck
            j:put(17 + x, 0)                   -- the rag
            j:stamp(FLICKER, 17 + x, -4)       -- lit
            f:over(j)
        end
        return f
    end
    local frames = {}
    for k = 0, 6 do
        local r = recoiled(k, 3)
        local f = body(-r, k == 0)
        local tip = 8 - r
        if k == 1 then
            flash(f, FLASH_MID, tip)
        else
            puffs(f, k, tip, {{3, 0, 2.5}, {6, -2, 2.5}, {6, 2, 2.5}, {9, 0, 3}}, 1)
        end
        frames[#frames + 1] = f
    end
    return frames, 8
end

-- storm caller: a staff wound with coils, a crossguard, and a storm orb
-- held in a claw at its tip that crackles with sparks when it fires
local function storm()
    local function body(x, charged)
        local f = newFrame()
        f.ox = x
        f:rect(-21, -2, -20, 2)                -- the pommel
        f:rect(-19, -1, 3, 1)                  -- the staff
        f:rect(-18, 0, -12, 0, W)              -- (grain)
        for _, xx in ipairs({-10, -8, -6}) do f:put(xx, -1, W) f:put(xx, 1, W) end   -- (the wrap)
        f:rect(-9, 2, -7, 5)                   -- grip
        f:rect(-3, -3, -2, 3)                  -- crossguard
        for xx = 3, 9, 2 do f:rect(xx, -3, xx, 3) end   -- the coils
        f:rect(3, -1, 10, 1)
        f:rect(11, -2, 12, 2)                  -- the claw
        f:line(12, -3, 14, -5)
        f:line(12, 3, 14, 5)
        f:put(15, -5) f:put(15, 5)
        -- the orb: glowing while charged
        f:shape(13, -4, 20, 4, function(xx, yy)
            return (xx - 16.5) ^ 2 + yy * yy <= 11
        end, charged and W or B)
        if charged then
            f:put(17, -2) f:put(16, -1) f:put(17, 0) f:put(16, 1) f:put(17, 2)   -- (a spark inside)
        else
            f:put(15, -2, W)                   -- (a glint)
        end
        return f
    end
    -- each firing frame's sparks: zigzags off the orb
    local SPARKS = {
        [1] = {{20, -1, 22, -3, 24, -1, 27, -4}, {19, 2, 22, 3, 21, 5, 24, 7}, {17, -4, 18, -7}},
        [2] = {{20, 1, 23, 0, 25, 2, 28, 0}, {18, -3, 20, -6, 23, -5}, {17, 4, 18, 7}},
        [3] = {{20, -1, 23, -2, 25, 1}, {19, 3, 21, 6}},
        [4] = {{19, -3, 21, -4}},
    }
    local frames = {}
    for k = 0, 6 do
        local r = recoiled(k, 1)
        local f = body(-r, k <= 3)
        f.ox = -r
        for _, pts in ipairs(SPARKS[k] or {}) do
            for i = 1, #pts - 3, 2 do f:line(pts[i], pts[i + 1], pts[i + 2], pts[i + 3], B) end
        end
        if k == 5 then wisp(f, 0, 20 - r) end
        frames[#frames + 1] = f
    end
    return frames, 20
end

-- tractor beam: a sleek emitter with lights along it, a dish at the front
-- and an antenna in the dish; it glows and sends out rings when it fires
local function tractor()
    local function body(x, lit)
        local f = newFrame()
        f.ox = x
        f:rect(-17, -5, -15, -3)               -- fins
        f:rect(-17, 3, -15, 5)
        f:shape(-17, -3, 4, 3, function(xx, yy)
            -- a capsule, rounded at the back
            if xx > 4 or abs(yy) > 3 then return false end
            if xx < -13 then return (xx + 13) ^ 2 / 16 + yy * yy / 9.6 <= 1 end
            return true
        end, B)
        f:rect(-12, 0, 1, 0, W)                -- (a stripe)
        for _, xx in ipairs({-10, -7, -4}) do f:put(xx, -2, W) end   -- lights
        f:rect(-9, 4, -7, 7)                   -- grip
        f:rect(-6, 4, -4, 4)
        f:put(-4, 5)
        f:rect(5, -1, 7, 1)                    -- the neck
        -- the dish, facing right: its black back, its white face
        f:shape(7, -7, 13, 7, function(xx, yy)
            return abs(yy) <= 7 and xx >= 7.5 + yy * yy / 8 and xx <= 13
        end, B)
        f:shape(11, -7, 15, 7, function(xx, yy)
            return (xx - 13) ^ 2 / 3 + yy * yy / 50 <= 1
        end)
        for yy = -4, 4, 2 do f:put(13, yy, S) end   -- (its hollow, shaded)
        f:rect(10, 0, 14, 0)                   -- the antenna
        f:shape(14, -2, 18, 2, function(xx, yy)
            return (xx - 16) ^ 2 + yy * yy <= 2.6
        end, lit and W or B)
        return f
    end
    local frames = {}
    for k = 0, 6 do
        local f = body(0, k <= 4)
        local tip = 17
        f.ox = 0
        if k == 1 then
            flash(f, FLASH_SMALL, tip)
        end
        -- rings pushing out of the dish
        local rings = {[2] = {4}, [3] = {4, 8}, [4] = {8, 12}, [5] = {12}}
        for i, rr in ipairs(rings[k] or {}) do
            local fading = (k == 4 and i == 2) or k == 5
            for a = -70, 70, 3 do
                local px = round(tip - 4 + rr * cos(rad(a)))
                local py = round((rr * 0.35 + 3.2) * sin(rad(a)))
                if not fading or (px + py) % 2 == 0 then f:put(px, py, fading and S or B) end
            end
        end
        frames[#frames + 1] = f
    end
    return frames, 17
end

local BUILD <const> = {
    BOOMERANG = boomerang, FROST = frost, TORPEDO = torpedo, FLAMER = flamer,
    MORTAR = mortar, STORM = storm, TRACTOR = tractor,
}

-- ----------------------------------------------------------------- shots

local SHOTS <const> = {
    -- a boomerang seen flat, its elbow forward, dotted like a painted one
    -- (its middle about the image's, so it spins in place)
    BOOMERANG = function()
        local f = newFrame()
        boomerangShape(f, 12.5, 7, 9, 5.5, 1.6)
        return f
    end,
    -- an ice ball: frosty grey (dithered), darker underneath, a glint
    FROST = function()
        local f = newFrame()
        f:shape(0, 0, 8, 8, function(x, y) return (x - 4) ^ 2 + (y - 4) ^ 2 <= 12.5 end)
        for y = 1, 7 do
            for x = 1, 7 do
                local glint = (x - 2.6) ^ 2 + (y - 2.6) ^ 2 <= 1.6
                if f.px[key(x, y)] == W and not glint and ((x + y) % 2 == 0 or x + y >= 11) then
                    f:put(x, y, B)
                end
            end
        end
        return f
    end,
    -- a torpedo facing right: a rounded nose, a band, fins and a propeller
    TORPEDO = function()
        local f = newFrame()
        f:shape(4, -2, 21, 2, function(x, y)
            if x > 16 then return (x - 16) ^ 2 / 30 + y * y / 6.5 <= 1 end
            if x < 7 then return x >= 4 and abs(y) <= (x - 3) * 0.7 end
            return x >= 4 and abs(y) <= 2
        end)
        f:rect(15, -2, 15, 2)                  -- a band
        f:rect(3, -3, 6, -3)                   -- fins
        f:rect(3, 3, 6, 3)
        f:rect(4, -2, 5, -2) f:rect(4, 2, 5, 2)
        f:rect(3, -1, 4, 1)                    -- the hub
        f:rect(1, -2, 1, 2)                    -- the propeller
        f:put(2, 0)
        f:put(10, -1) f:put(12, -1)            -- (rivets)
        return f
    end,
    -- a moonshine jug marked XXX, its rag lit
    MORTAR = function()
        local f = newFrame()
        f:stamp(FLICKER, 4, 0)                 -- the flame
        f:put(5, 4)                            -- the rag
        f:box(4, 5, 6, 6, W)                   -- the neck
        f:rect(3, 6, 7, 6)                     -- the shoulder
        f:shape(0, 7, 10, 13, function(x, y)
            if x < 0 or x > 10 or y < 7 or y > 13 then return false end
            return not ((y == 7 or y == 13) and (x == 0 or x == 10))
        end)
        f:rect(1, 7, 9, 7)                     -- (the dark glaze on top)
        for _, p in ipairs({{2, 9}, {4, 9}, {6, 9}, {8, 9}, {3, 10}, {5, 10}, {7, 10},
                            {2, 11}, {4, 11}, {6, 11}, {8, 11}}) do
            f:put(p[1], p[2], B)
        end
        f:rect(7, 4, 8, 4)                     -- the handle
        f:put(8, 5)
        return f
    end,
}

-- ------------------------------------------------------------------ cache

local sheets, icons, shots = {}, {}, {}

local function build(name)
    if not Assets.exporting then
        sheets[name] = Assets.imagetable("baked/"..name)
        icons[name] = Assets.image("baked/"..name.."-icon")
        return
    end
    local frames, tip = BUILD[name]()
    sheets[name], icons[name] = layout(name, frames, tip)
end

function GunArt.sheet(name)
    if not sheets[name] then build(name) end
    return sheets[name]
end

function GunArt.icon(name)
    if not icons[name] then build(name) end
    return icons[name]
end

function GunArt.shot(name)
    local make = SHOTS[name]
    if not make then return nil end
    if not shots[name] then shots[name] = shotImage(make()) end
    return shots[name]
end
