-- The jungle: eight screens wide, a long run from the camp
-- over the rope bridge, through temple ruins, past a waterfall pool (with
-- a tunnel behind the falls), over a log across a ravine, to the enemy
-- outpost. Its tiles are drawn in code: mossy ground, carved stone, a
-- plank-and-rope bridge, ferns, monsteras, banana plants and vines. The
-- sky is see-through, so the mountains, the waterfall and the creatures'
-- cave show behind it.
--
-- The map is the text grid below, one character per 20 px tile:
--   .  open         #  earth (mossy on top)     S  temple stone
--   =  bridge deck  -  rope rail                L  log
--   B  sandbags     W  wooden planks            x  watchtower leg
--   plants and props, which you walk through:
--   f fern  g grass  b bush  y flower  o mushrooms  r mossy rock
--   M/m monstera (top/bottom)  N/n banana plant  C/c broken pillar
--   v hanging vines  F flag

import 'levels/levels'
import 'map/toucan'

local gfx <const> = playdate.graphics
local floor <const>, sin <const>, cos <const>, pi <const> = math.floor, math.sin, math.cos, math.pi

local MAP <const> = {
    "........................................................................................................................................................................",
    "........................................................................................................................................................................",
    "........................................................................................................................................................................",
    ".............................................................................CC...........................########......................................................",
    ".........................................................C...................cc...........................########......................................................",
    ".........................................................c.f................SSSS..........................########......................................................",
    "......................................................##SSSS................SSSS..........................########..................M....................WWWW.........##",
    "MM.................................N..................##SSSSSS............SSSSSSSS........................########........y........om....................x..x.........##",
    "mm............---------.......gg..yn.###.............###SSSSSSSS..........SSSSSSSS...SSS...M..............########..N..b.###LLLLLL####.g.................x..x.........##",
    "##.......N...#=========....b.#########........MM...g####SSSSSSSSSS.C....SSSSSSSSSSSS..v....m.yg............v.v..v...n.######vvvvvv#######.f...B........B.x..x.........##",
    "##.f.gg..n.by#........##fo.###########...f.r..mm.b######SSSSSSSSSS.c.rc.SSSSSSSSSSSSf...c.######...................f########......##########b.B..g...BBB.x..xF.WWWWWWW##",
    "##############........##################################SSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSSS##################################......######################################",
}
local COLUMNS <const> = #MAP[1]

-- ------------------------------------------------------------ tile art

-- tile ids
local MOSS <const>, MOSS_L <const>, MOSS_R <const>, MOSS_LR <const> = 1, 2, 3, 4
local EARTH <const>, EARTH_STONE <const>, EARTH_L <const>, EARTH_R <const>, EARTH_UNDER <const> = 5, 6, 7, 8, 9
local EARTH_ROOT <const> = 33
local STONE_TOP <const>, STONE <const>, STONE_GLYPH <const> = 10, 11, 12
local DECK <const>, RAIL <const>, LOG <const>, SANDBAGS <const>, PLANKS <const>, STRUT <const> = 13, 14, 15, 16, 17, 18
local FERN <const>, GRASS <const>, BUSH <const>, FLOWER <const>, MUSHROOMS <const>, ROCK <const> = 19, 20, 21, 22, 23, 24
local MONSTERA_TOP <const>, MONSTERA <const>, BANANA_TOP <const>, BANANA <const> = 25, 26, 27, 28
local PILLAR_TOP <const>, PILLAR <const>, VINES <const>, FLAG <const> = 29, 30, 31, 32

local function black() gfx.setColor(gfx.kColorBlack) end
local function white() gfx.setColor(gfx.kColorWhite) end

-- the bumpy top edge of the moss (repeats every 10 px, so tiles join up)
local function mossLine(x)
    return 3 + floor(sin(x * pi / 5) * 1.2 + 0.5)
end

-- dark earth from y0 down (solid: nothing behind shows through), with
-- `bits`: "stone" a buried stone, "root" a root, else a pebble or two
local function earth(y0, bits)
    white()
    gfx.fillRect(0, y0, 20, 20 - y0)
    black()
    ditherBlack(0.62, gfx.image.kDitherTypeBayer8x8)
    gfx.fillRect(0, y0, 20, 20 - y0)
    black()
    if bits == "stone" then
        white()
        gfx.fillEllipseInRect(4, 6, 10, 7)
        black()
        gfx.drawEllipseInRect(4, 6, 10, 7)
        gfx.drawLine(7, 9, 11, 8)
    elseif bits == "root" then
        gfx.drawLine(2, 4, 7, 8)
        gfx.drawLine(7, 8, 8, 13)
        gfx.drawLine(7, 8, 12, 9)
    elseif y0 < 10 then
        white()
        gfx.fillRect(13, y0 + 7 + (y0 % 3), 2, 2)
        black()
    end
end

-- moss across the top: a pale, lumpy band with blades of grass poking up
-- and drips hanging into the earth. `left`/`right`: that side is open, so
-- the corner's rounded off.
local function mossTop(left, right)
    earth(7)
    for x = 0, 19 do
        local top = mossLine(x)
        local cut = (left and x < 4 and 4 - x) or (right and x > 15 and x - 15) or 0
        top += cut
        local bottom = 8 + ((x % 7 == 2) and 3 or 0) + ((x % 5 == 4) and 1 or 0)
        white()
        gfx.drawLine(x, top, x, bottom)
        black()
        gfx.drawPixel(x, top)
        gfx.drawPixel(x, bottom + 1)
        if x % 4 == 1 then gfx.drawPixel(x, top + 3) end   -- texture in the moss
    end
    -- blades of grass
    for _, b in ipairs({{3, -2}, {8, 1}, {12, -1}, {17, 2}}) do
        local bx = b[1]
        if not (left and bx < 5) and not (right and bx > 14) then
            gfx.drawLine(bx, mossLine(bx), bx + b[2], mossLine(bx) - 4)
        end
    end
    if left then gfx.drawLine(0, 8, 0, 19) end
    if right then gfx.drawLine(19, 8, 19, 19) end
end

-- earth with its side open: an edge, and moss hanging down it
local function earthSide(side)
    earth(0)
    local x = side < 0 and 0 or 19
    black()
    gfx.drawLine(x, 0, x, 19)
    white()
    gfx.fillRect(side < 0 and 0 or 17, 0, 3, 7)
    gfx.fillRect(side < 0 and 0 or 18, 7, 2, 4)
    black()
end

-- the underside of a ledge: earth with roots and moss hanging below it
local function earthUnder()
    earth(0)
    -- (the bottom few px open: roots hang into the gap)
    gfx.setColor(gfx.kColorClear)
    gfx.fillRect(0, 13, 20, 7)
    black()
    gfx.drawLine(0, 13, 19, 13)
    for _, r in ipairs({{3, 18}, {9, 16}, {15, 19}}) do
        gfx.drawLine(r[1], 13, r[1] + 1, r[2])
    end
    white()
    gfx.fillRect(6, 14, 2, 2)
    black()
end

-- carved stone blocks, two courses, the joints staggered
local function stone(glyph)
    white()
    gfx.fillRect(0, 0, 20, 20)
    black()
    ditherBlack(0.3, gfx.image.kDitherTypeBayer8x8)
    gfx.fillRect(0, 0, 20, 20)
    black()
    gfx.drawLine(0, 9, 19, 9)
    gfx.drawLine(0, 19, 19, 19)
    gfx.drawLine(0, 0, 0, 9)
    gfx.drawLine(10, 10, 10, 19)
    gfx.drawLine(14, 3, 16, 6)               -- a crack
    if glyph then
        -- a carved spiral face
        white()
        gfx.fillRect(3, 2, 14, 16)
        black()
        gfx.drawRect(3, 2, 14, 16)
        gfx.drawCircleAtPoint(10, 9, 4)
        gfx.drawCircleAtPoint(10, 9, 1)
        gfx.drawLine(6, 15, 14, 15)
    end
end

local function stoneTop()
    stone(false)
    -- moss on the cap, hanging over the edge
    white()
    gfx.fillRect(0, 0, 20, 4)
    gfx.fillRect(3, 4, 3, 3)
    gfx.fillRect(13, 4, 2, 4)
    black()
    for x = 0, 19, 3 do gfx.drawPixel(x, 1) end
    gfx.drawLine(0, 4, 2, 4)
    gfx.drawLine(6, 4, 12, 4)
    gfx.drawLine(15, 4, 19, 4)
    gfx.drawLine(3, 7, 5, 7)
    gfx.drawLine(13, 8, 14, 8)
end

local DRAW = {}

DRAW[MOSS] = function() mossTop(false, false) end
DRAW[MOSS_L] = function() mossTop(true, false) end
DRAW[MOSS_R] = function() mossTop(false, true) end
DRAW[MOSS_LR] = function() mossTop(true, true) end
DRAW[EARTH] = function() earth(0) end
DRAW[EARTH_STONE] = function() earth(0, "stone") end
DRAW[EARTH_ROOT] = function() earth(0, "root") end
DRAW[EARTH_L] = function() earthSide(-1) end
DRAW[EARTH_R] = function() earthSide(1) end
DRAW[EARTH_UNDER] = earthUnder
DRAW[STONE_TOP] = stoneTop
DRAW[STONE] = function() stone(false) end
DRAW[STONE_GLYPH] = function() stone(true) end

-- planks lashed across the bridge, open air below
DRAW[DECK] = function()
    white()
    gfx.fillRect(0, 1, 20, 8)
    black()
    gfx.drawLine(0, 0, 19, 0)
    gfx.drawLine(0, 9, 19, 9)
    for x = 4, 19, 5 do gfx.drawLine(x, 1, x, 8) end   -- the planks' ends
    gfx.drawPixel(2, 4)                                  -- grain
    gfx.drawLine(7, 5, 8, 5)
    gfx.drawLine(16, 3, 17, 3)
    white()
    gfx.fillRect(0, 10, 20, 3)
    black()
    ditherBlack(0.6)
    gfx.fillRect(0, 10, 20, 3)                           -- the beam underneath
    black()
    gfx.drawLine(0, 12, 19, 12)
    gfx.drawLine(10, 9, 12, 12)                          -- rope lashing
    gfx.drawLine(12, 9, 10, 12)
end

-- a post and two sagging ropes along the bridge
DRAW[RAIL] = function()
    white()
    gfx.fillRect(1, 3, 4, 17)
    black()
    gfx.drawRect(1, 3, 4, 17)
    gfx.drawLine(2, 2, 3, 2)
    for _, base in ipairs({5, 12}) do
        local py = base
        for x = 5, 20, 3 do
            local f = (x - 5) / 15
            local y = base + floor(sin(f * pi) * 3 + 0.5)
            gfx.drawLine(x - 3, py, x, y)
            gfx.drawPixel(x - 1, y - 1)                    -- the twist
            py = y
        end
    end
end

-- a fallen tree trunk, bark and all
DRAW[LOG] = function()
    white()
    gfx.fillRect(0, 2, 20, 16)
    black()
    ditherBlack(0.45)
    gfx.fillRect(0, 9, 20, 9)
    black()
    gfx.drawLine(0, 2, 19, 2)
    gfx.drawLine(0, 17, 19, 17)
    gfx.drawLine(2, 6, 9, 6)                    -- bark
    gfx.drawLine(11, 5, 17, 5)
    gfx.drawLine(4, 12, 12, 12)
    gfx.drawEllipseInRect(13, 10, 4, 3)         -- a knot
    white()
    gfx.fillRect(6, 0, 5, 3)                    -- moss on top
    black()
    gfx.drawLine(6, 0, 10, 0)
end

DRAW[SANDBAGS] = function()
    for _, b in ipairs({{-5, 1}, {5, 1}, {15, 1}, {0, 10}, {10, 10}, {20, 10}}) do
        white()
        gfx.fillRoundRect(b[1] - 5, b[2], 11, 9, 4)
        black()
        ditherBlack(0.2)
        gfx.fillRoundRect(b[1] - 5, b[2] + 4, 11, 5, 3)
        black()
        gfx.drawRoundRect(b[1] - 5, b[2], 11, 9, 4)
        gfx.drawPixel(b[1], b[2] + 3)            -- the tie
    end
end

DRAW[PLANKS] = function()
    white()
    gfx.fillRect(0, 0, 20, 8)
    black()
    gfx.drawRect(0, 0, 20, 8)
    gfx.drawLine(9, 0, 9, 7)
    gfx.drawPixel(3, 3)                          -- nails
    gfx.drawPixel(15, 3)
    white()
    gfx.fillRect(0, 8, 20, 4)
    black()
    ditherBlack(0.5)
    gfx.fillRect(0, 8, 20, 4)                    -- the joist under it
    black()
    gfx.drawLine(0, 11, 19, 11)
end

-- a watchtower leg with its cross brace
DRAW[STRUT] = function()
    white()
    gfx.fillRect(8, 0, 4, 20)
    black()
    gfx.drawLine(8, 0, 8, 19)
    gfx.drawLine(11, 0, 11, 19)
    gfx.drawLine(0, 2, 8, 12)
    gfx.drawLine(12, 12, 19, 2)
end

-- fronds arching out from the bottom, with leaflets
DRAW[FERN] = function()
    for _, f in ipairs({{-8, -10}, {-5, -15}, {0, -17}, {5, -15}, {8, -10}}) do
        local px, py = 10, 19
        for k = 1, 5 do
            local t = k / 5
            local x = 10 + f[1] * t + f[1] * 0.4 * t * t
            local y = 19 + f[2] * t + 9 * t * t
            black()
            gfx.drawLine(px, py, x, y)
            gfx.drawLine(x, y, x - 1, y + 2)
            gfx.drawLine(x, y, x + 1, y + 2)
            px, py = x, y
        end
    end
end

DRAW[GRASS] = function()
    for i, b in ipairs({{2, 9, 2}, {5, 14, -1}, {8, 11, 3}, {11, 16, -2}, {14, 10, 1}, {17, 13, -3}}) do
        local x, h, lean = b[1], b[2], b[3]
        gfx.drawLine(x, 19, x + lean // 2, 19 - h // 2)
        gfx.drawLine(x + lean // 2, 19 - h // 2, x + lean, 19 - h)
        if i % 2 == 0 then gfx.drawPixel(x + lean, 19 - h - 1) end
    end
end

DRAW[BUSH] = function()
    for _, c in ipairs({{5, 14, 5}, {14, 13, 6}, {10, 10, 6}}) do
        white()
        gfx.fillCircleAtPoint(c[1], c[2], c[3])
        black()
        ditherBlack(0.25)
        gfx.fillCircleAtPoint(c[1] + 1, c[2] + 1, c[3] - 2)
        black()
        gfx.drawCircleAtPoint(c[1], c[2], c[3])
    end
    white()
    gfx.fillRect(1, 16, 18, 4)
    black()
    gfx.drawLine(6, 12, 8, 10)                   -- leaf veins
    gfx.drawLine(13, 9, 15, 11)
end

-- a heliconia: a stalk of zigzag flowers and a broad leaf
DRAW[FLOWER] = function()
    black()
    gfx.drawLine(10, 19, 10, 3)
    for i = 0, 3 do
        local y = 4 + i * 4
        local side = i % 2 == 0 and 1 or -1
        gfx.fillTriangle(10, y, 10 + side * 6, y + 1, 10, y + 3)
    end
    white()
    gfx.fillEllipseInRect(2, 11, 8, 4)           -- the leaf
    black()
    gfx.drawEllipseInRect(2, 11, 8, 4)
    gfx.drawLine(3, 13, 9, 13)
end

DRAW[MUSHROOMS] = function()
    for _, m in ipairs({{5, 13, 5}, {12, 10, 7}, {16, 15, 4}}) do
        local x, y, r = m[1], m[2], m[3]
        white()
        gfx.fillRect(x - 1, y, 3, 19 - y)
        black()
        gfx.drawRect(x - 1, y, 3, 20 - y)
        white()
        gfx.fillEllipseInRect(x - r, y - r // 2 - 1, r * 2, r + 1)
        black()
        gfx.drawEllipseInRect(x - r, y - r // 2 - 1, r * 2, r + 1)
        gfx.fillRect(x - r, y, r * 2, 1)
        gfx.drawPixel(x - 1, y - r // 2 + 1)        -- spots
        gfx.drawPixel(x + 2, y - 1)
    end
end

DRAW[ROCK] = function()
    white()
    gfx.fillEllipseInRect(1, 8, 18, 12)
    black()
    ditherBlack(0.5)
    gfx.fillEllipseInRect(1, 8, 18, 12)
    black()
    gfx.drawEllipseInRect(1, 8, 18, 12)
    white()
    gfx.fillEllipseInRect(4, 7, 10, 5)           -- moss on top
    black()
    gfx.drawArc(9, 11, 5, 280, 80)
end

-- a monstera leaf: broad, heart shaped, split from the edge
local function monsteraLeaf(cx, cy, w, h, slant)
    white()
    gfx.fillEllipseInRect(cx - w // 2, cy - h // 2, w, h)
    black()
    gfx.drawEllipseInRect(cx - w // 2, cy - h // 2, w, h)
    gfx.drawLine(cx - w // 2 + 1, cy + slant, cx + w // 2 - 1, cy - slant)    -- the midrib
    for i = -1, 1 do
        local x = cx + i * (w // 4)
        gfx.setColor(gfx.kColorClear)
        gfx.drawLine(x, cy - h // 2, x + 1, cy - h // 2 + 3)                  -- splits
        gfx.drawLine(x, cy + h // 2, x - 1, cy + h // 2 - 3)
        black()
    end
end

DRAW[MONSTERA_TOP] = function()
    black()
    gfx.drawLine(7, 19, 6, 12)
    gfx.drawLine(13, 19, 14, 10)
    monsteraLeaf(6, 11, 12, 9, 1)
    monsteraLeaf(14, 8, 11, 9, -1)
end

DRAW[MONSTERA] = function()
    black()
    gfx.drawLine(10, 19, 7, 0)
    gfx.drawLine(10, 19, 13, 0)
    gfx.drawLine(10, 19, 16, 8)
    monsteraLeaf(15, 9, 10, 8, 1)
    monsteraLeaf(5, 14, 9, 7, -1)
end

-- a banana plant: long ragged leaves flopping over a stout stem
local function bananaLeaf(x0, y0, dir, len)
    local px, py = x0, y0
    for k = 1, 6 do
        local t = k / 6
        local x = x0 + dir * len * t
        local y = y0 - 6 * t + 9 * t * t
        white()
        gfx.fillTriangle(px, py, x, y, (px + x) / 2, py + 4)
        black()
        gfx.drawLine(px, py, x, y)
        gfx.drawLine(px, py + 3, x, y + 2)
        gfx.drawLine(x, y, x - dir, y + 3)                   -- tears in the leaf
        px, py = x, y
    end
end

DRAW[BANANA_TOP] = function()
    white()
    gfx.fillRect(8, 8, 4, 12)
    black()
    ditherBlack(0.5)
    gfx.fillRect(8, 8, 4, 12)
    black()
    gfx.drawRect(8, 8, 4, 12)
    bananaLeaf(10, 8, -1, 11)
    bananaLeaf(10, 6, 1, 11)
    bananaLeaf(10, 4, -1, 6)
end

DRAW[BANANA] = function()
    white()
    gfx.fillRect(8, 0, 4, 20)
    black()
    ditherBlack(0.5)
    gfx.fillRect(8, 0, 4, 20)
    black()
    gfx.drawRect(8, 0, 4, 20)
    gfx.drawLine(8, 7, 11, 9)                     -- old leaf scars
    gfx.drawLine(8, 14, 11, 16)
    bananaLeaf(11, 10, 1, 9)
end

DRAW[PILLAR] = function()
    white()
    gfx.fillRect(4, 0, 12, 20)
    black()
    ditherBlack(0.2, gfx.image.kDitherTypeBayer8x8)
    gfx.fillRect(12, 0, 4, 20)
    black()
    gfx.drawRect(4, 0, 12, 20)
    gfx.drawLine(8, 0, 8, 19)                    -- flutes
    gfx.drawLine(12, 0, 12, 19)
    gfx.drawLine(3, 18, 16, 18)                  -- the base
    white()
    gfx.fillRect(4, 6, 3, 5)                     -- a vine creeping up it
    black()
    gfx.drawLine(5, 4, 6, 12)
end

DRAW[PILLAR_TOP] = function()
    -- broken off: a jagged top
    local top = {4, 9, 7, 12, 10, 7, 13, 11, 16, 8}
    white()
    gfx.fillPolygon(4, 20, 4, 9, 7, 12, 10, 7, 13, 11, 16, 8, 16, 20)
    black()
    ditherBlack(0.2, gfx.image.kDitherTypeBayer8x8)
    gfx.fillRect(12, 11, 4, 9)
    black()
    for i = 1, #top - 3, 2 do gfx.drawLine(top[i], top[i + 1], top[i + 2], top[i + 3]) end
    gfx.drawLine(4, 9, 4, 19)
    gfx.drawLine(16, 8, 16, 19)
    gfx.drawLine(8, 12, 8, 19)
    gfx.drawLine(12, 11, 12, 19)
end

DRAW[VINES] = function()
    for _, v in ipairs({{3, 16}, {9, 11}, {15, 19}}) do
        local px, py = v[1], 0
        for y = 3, v[2], 3 do
            local x = v[1] + floor(sin(y / 4 + v[1]) * 1.5 + 0.5)
            gfx.drawLine(px, py, x, y)
            if y % 6 == 0 then
                white()
                gfx.fillEllipseInRect(x - 3, y - 1, 4, 3)
                black()
                gfx.drawEllipseInRect(x - 3, y - 1, 4, 3)
            end
            px, py = x, y
        end
    end
end

-- the outpost's flag on a pole
DRAW[FLAG] = function()
    black()
    gfx.drawLine(3, 0, 3, 19)
    gfx.fillRect(4, 1, 13, 8)
    white()
    gfx.fillCircleAtPoint(10, 5, 2)
    black()
end

local function tileset()
    local drawers = {}
    for id = 1, #DRAW do drawers[id] = DRAW[id] end
    return Levels.drawTiles(drawers)
end

-- -------------------------------------------------------------- the map

local SOLID <const> = {["#"] = true, S = true, ["="] = true, L = true, B = true, W = true}
local PROPS <const> = {
    ["="] = DECK, ["-"] = RAIL, L = LOG, B = SANDBAGS, W = PLANKS, x = STRUT,
    f = FERN, g = GRASS, b = BUSH, y = FLOWER, o = MUSHROOMS, r = ROCK,
    M = MONSTERA_TOP, m = MONSTERA, N = BANANA_TOP, n = BANANA, C = PILLAR_TOP, c = PILLAR,
    v = VINES, F = FLAG,
}

local function at(col, row)
    if row < 1 then return "." end
    if col < 1 or col > COLUMNS or row > #MAP then return "#" end   -- (the edges count as solid)
    return MAP[row]:sub(col, col)
end

-- the tile for the grid cell: earth and stone pick their look from their
-- neighbours (mossy on top, edged where the side's open, roots underneath)
local function tileFor(col, row)
    local ch = at(col, row)
    if ch == "#" then
        local up, down = SOLID[at(col, row - 1)], SOLID[at(col, row + 1)]
        local left, right = not SOLID[at(col - 1, row)], not SOLID[at(col + 1, row)]
        if not up then
            if left and right then return MOSS_LR end
            return left and MOSS_L or right and MOSS_R or MOSS
        end
        if not down then return EARTH_UNDER end
        if left then return EARTH_L end
        if right then return EARTH_R end
        local h = (col * 7 + row * 13 + col * row) % 11
        return h == 0 and EARTH_STONE or h == 5 and EARTH_ROOT or EARTH
    elseif ch == "S" then
        if not SOLID[at(col, row - 1)] then return STONE_TOP end
        return (col * 5 + row * 3) % 17 == 0 and STONE_GLYPH or STONE
    end
    return PROPS[ch] or 0
end

-- (worked out once; each load gets its own copy, since blasts change it)
local built = nil
local function tiles()
    if not built then
        built = {}
        for row = 1, #MAP do
            for col = 1, COLUMNS do
                built[(row - 1) * COLUMNS + col] = tileFor(col, row)
            end
        end
    end
    return table.move(built, 1, #built, 1, {})
end

local DECOR <const> = {RAIL, STRUT, FERN, GRASS, BUSH, FLOWER, MUSHROOMS, ROCK, MONSTERA_TOP, MONSTERA,
    BANANA_TOP, BANANA, PILLAR_TOP, PILLAR, VINES, FLAG}

-- where things are, in px
local POOL <const> = {1920, 2120, 206}       -- the waterfall pool: x1, x2, surface
local FALLS <const> = {2122, 80, 206}        -- the waterfall: x, top, bottom

Levels.jungle = {
    name = "jungle",
    title = "JUNGLE",
    columns = COLUMNS,
    tileset = tileset,
    tiles = tiles,
    passable = DECOR,
    destructible = Levels.set(DECOR),         -- big blasts flatten the plants and the bridge's rails
    pits = {{270, 430}, {2480, 2600}},        -- no ground under the bridge and the log
    bridge = {290, 440},                      -- crates sometimes land up here
    background = "jungle",
    songs = {"tico tico", "sumer", "day o", "hidden past", "elephant", "agincourt"},
    tileIds = {RAIL = RAIL, DECK = DECK, MOSS = MOSS, FERN = FERN},
    setup = function(map)
        map:spawnToucans()
        map:addPalms({{150, 120, 14}, {610, 136, -16}, {960, 112, 10}, {1340, 128, -12}, {1830, 118, 12},
            {2330, 132, -10}, {2860, 120, 14}, {3080, 110, -8}})
        map:addPool(POOL[1], POOL[2], POOL[3])
        map:addCascade(FALLS[1], FALLS[2], FALLS[3])
    end,
}
