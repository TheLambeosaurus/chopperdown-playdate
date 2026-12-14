-- Ember Crags, the dragons' land: from a burnt village, over black volcanic
-- rock split by lava pits, across the drawbridge over a castle's lava moat,
-- through its ruined courtyard and up a broken tower, then over the last
-- pit and up the crags toward the dragons' mountain. Heat vents puff hot
-- air you can ride up; ravens sit in the dead trees and salamanders potter
-- on the rocks. A volcano smokes in the background, and the dragons' band
-- gathers in the mountain (map/dragonband), bones piled outside.

import 'levels/levels'

local gfx <const> = playdate.graphics
local floor <const> = math.floor

-- tile ids
local CRUST <const>, BASALT <const>, LAVA <const>, STONE <const>, PLANK <const> = 1, 2, 3, 4, 5
local TREE_TOP <const>, TREE_TRUNK <const>, STUMP <const>, BRAMBLE <const>, LILY <const> = 6, 7, 8, 9, 10
local HUT <const>, SIGN <const>, BONES <const> = 11, 12, 13

-- black rock, dithered dark, with white cracks
local function rock(y0)
    ditherBlack(0.8)
    gfx.fillRect(0, y0, 20, 20 - y0)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawLine(3, y0 + 6, 7, y0 + 9)
    gfx.drawLine(7, y0 + 9, 6, y0 + 13)
    gfx.drawLine(14, y0 + 4, 17, y0 + 8)
    gfx.setColor(gfx.kColorBlack)
end

local DRAW = {}

-- the surface: hard black crust, glowing seams down through it
DRAW[CRUST] = function()
    rock(2)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawLine(0, 1, 19, 1)
    gfx.drawLine(4, 2, 5, 6)                 -- seams of glowing rock
    gfx.drawLine(5, 6, 9, 8)
    gfx.drawLine(13, 2, 12, 5)
    gfx.drawLine(12, 5, 16, 7)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(0, 0, 19, 0)
end

DRAW[BASALT] = function() rock(0) end

-- lava: a white-hot pool, its crust swirling, bubbles bursting
DRAW[LAVA] = function()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(0, 4, 20, 16)
    gfx.setColor(gfx.kColorBlack)
    for x = 0, 19 do
        local y = 4 + floor(math.sin(x * math.pi / 5) + 0.5)
        gfx.drawPixel(x, y)
    end
    ditherBlack(0.25)
    gfx.fillRect(0, 12, 20, 8)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(2, 9, 7, 8)                 -- swirls in the crust
    gfx.drawLine(11, 11, 17, 10)
    gfx.drawCircleAtPoint(14, 6, 2)          -- a bubble
    gfx.drawCircleAtPoint(5, 15, 1)
end

-- castle stone: pale blocks and mortar
DRAW[STONE] = function()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(0, 0, 20, 20)
    ditherBlack(0.15)
    gfx.fillRect(0, 0, 20, 20)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(0, 0, 19, 0)
    gfx.drawLine(0, 10, 19, 10)
    gfx.drawLine(6, 0, 6, 10)
    gfx.drawLine(15, 10, 15, 19)
    gfx.drawPixel(10, 4)                     -- chips
    gfx.drawPixel(4, 15)
end

-- the drawbridge: a heavy beam of planks, iron bolts
DRAW[PLANK] = function()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(0, 0, 20, 10)
    ditherBlack(0.5)
    gfx.fillRect(0, 2, 20, 8)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(0, 0, 20, 10)
    gfx.drawLine(0, 0, 19, 0)
    for x = 4, 19, 5 do gfx.drawLine(x, 0, x, 9) end
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(2, 4, 2, 2)                 -- bolts
    gfx.fillRect(12, 4, 2, 2)
    gfx.setColor(gfx.kColorBlack)
end

-- a dead tree, burnt black: forked bare branches...
DRAW[TREE_TOP] = function()
    gfx.setLineWidth(2)
    gfx.drawLine(10, 20, 10, 10)
    gfx.drawLine(10, 13, 3, 6)
    gfx.drawLine(10, 11, 16, 3)
    gfx.setLineWidth(1)
    gfx.drawLine(3, 6, 1, 2)
    gfx.drawLine(5, 8, 7, 3)
    gfx.drawLine(16, 3, 19, 4)
    gfx.drawLine(14, 6, 18, 8)
end

-- ...on a charred trunk
DRAW[TREE_TRUNK] = function()
    ditherBlack(0.85)
    gfx.fillRect(8, 0, 4, 20)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(8, 0, 8, 19)
    gfx.drawLine(11, 0, 11, 19)
    gfx.drawLine(11, 8, 16, 4)               -- a broken-off branch
    gfx.drawLine(6, 17, 13, 17)
end

-- a burnt stump, still glowing in the middle
DRAW[STUMP] = function()
    ditherBlack(0.8)
    gfx.fillRect(5, 11, 10, 9)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(5, 11, 10, 9)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(5, 9, 10, 4)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(5, 9, 10, 4)
    gfx.drawPixel(10, 11)
end

-- thorny brambles that came through the fire
DRAW[BRAMBLE] = function()
    for _, l in ipairs({{1, 19, 6, 9}, {6, 9, 12, 13}, {12, 13, 18, 8}, {4, 19, 10, 12}, {10, 12, 16, 19}}) do
        gfx.drawLine(l[1], l[2], l[3], l[4])
    end
    for _, t in ipairs({{4, 13}, {9, 11}, {14, 11}, {16, 10}, {7, 15}, {13, 16}}) do
        gfx.drawLine(t[1], t[2], t[1] + 1, t[2] - 2)   -- thorns
    end
end

-- fire lilies: flame-shaped white petals
DRAW[LILY] = function()
    for _, f in ipairs({{5, 10}, {13, 7}}) do
        local x, y = f[1], f[2]
        gfx.drawLine(x, y + 4, x + 1, 19)    -- stem
        gfx.setColor(gfx.kColorWhite)
        gfx.fillTriangle(x - 3, y + 4, x + 3, y + 4, x, y - 4)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawLine(x - 3, y + 4, x, y - 4)
        gfx.drawLine(x + 3, y + 4, x, y - 4)
        gfx.drawLine(x - 3, y + 4, x + 3, y + 4)
        gfx.drawLine(x, y + 3, x, y)
    end
    gfx.drawLine(9, 19, 10, 15)              -- a leaf
end

-- what's left of a hut: charred posts and a lintel
DRAW[HUT] = function()
    ditherBlack(0.75)
    gfx.fillRect(2, 4, 3, 16)
    gfx.fillRect(15, 8, 3, 12)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(2, 4, 3, 16)
    gfx.drawRect(15, 8, 3, 12)
    gfx.setLineWidth(2)
    gfx.drawLine(1, 6, 13, 9)                -- the lintel, fallen at one end
    gfx.setLineWidth(1)
    gfx.drawLine(7, 15, 12, 19)              -- rubble
    gfx.drawLine(9, 19, 12, 16)
end

-- a warning sign: a skull on a board, a bite out of its corner
DRAW[SIGN] = function()
    gfx.drawLine(10, 11, 10, 19)             -- post
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(2, 1, 16, 11)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(2, 1, 16, 11)
    gfx.fillEllipseInRect(7, 3, 6, 5)        -- skull
    gfx.fillRect(8, 7, 4, 2)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawPixel(8, 5)
    gfx.drawPixel(11, 5)
    gfx.fillCircleAtPoint(17, 1, 3)          -- the bite
    gfx.setColor(gfx.kColorBlack)
    gfx.drawArc(17, 1, 3, 180, 300)
end

-- bones on the ground
DRAW[BONES] = function()
    for _, b in ipairs({{2, 17, 9, 15}, {8, 18, 17, 18}, {12, 14, 15, 18}}) do
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(3)
        gfx.drawLine(b[1], b[2], b[3], b[4])
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(1)
        gfx.drawLine(b[1], b[2], b[3], b[4])
    end
    gfx.setColor(gfx.kColorBlack)
end

local function tileset()
    local drawers = {}
    for id = 1, #DRAW do drawers[id] = DRAW[id] end
    return Levels.drawTiles(drawers)
end

-- ground heights per column (the lava pits' floors are lava)
local HEIGHTS <const> = Levels.heights({
    {1, 2, 9}, {3, 10, 12}, {11, 11, 11}, {12, 13, 10}, {14, 16, 11}, {17, 22, 10}, {23, 24, 9}, {25, 30, 11},
    {31, 38, 9}, {39, 41, 10}, {42, 44, 11}, {45, 46, 10}, {47, 48, 9}, {49, 55, 8}, {56, 56, 7},
})
local LAVA_COLUMNS <const> = Levels.set({14, 15, 16, 25, 26, 27, 28, 29, 30, 42, 43, 44})
local CASTLE_COLUMNS <const> = Levels.set({23, 24, 31, 32, 33, 34, 35, 36, 37, 38})
local TREES <const> = {6, 19, 40, 52}

local function tiles()
    local place = {}
    local function add(col, row, id) place[#place + 1] = {col, row, id} end
    -- the drawbridge over the moat
    for col = 25, 30 do add(col, 9, PLANK) end
    -- the broken tower: steps up to its top
    add(33, 8, STONE)
    for row = 7, 8 do add(34, row, STONE) end
    for row = 6, 8 do add(35, row, STONE) end
    for row = 7, 8 do add(36, row, STONE) end
    for _, col in ipairs(TREES) do
        add(col, HEIGHTS[col] - 1, TREE_TRUNK)
        add(col, HEIGHTS[col] - 2, TREE_TOP)
    end
    for _, col in ipairs({4, 9}) do add(col, HEIGHTS[col] - 1, HUT) end
    add(13, HEIGHTS[13] - 1, SIGN)
    add(45, HEIGHTS[45] - 1, SIGN)
    for _, col in ipairs({8, 21, 39, 50}) do add(col, HEIGHTS[col] - 1, STUMP) end
    for _, col in ipairs({11, 18, 32, 47, 54}) do add(col, HEIGHTS[col] - 1, BRAMBLE) end
    for _, col in ipairs({7, 20, 38, 53}) do add(col, HEIGHTS[col] - 1, LILY) end
    for _, col in ipairs({17, 49, 55}) do add(col, HEIGHTS[col] - 1, BONES) end
    return Levels.layout(HEIGHTS,
        function(col)
            if LAVA_COLUMNS[col] then return LAVA end
            return CASTLE_COLUMNS[col] and STONE or CRUST
        end,
        function(col) return CASTLE_COLUMNS[col] and STONE or BASALT end,
        place)
end

local PITS <const> = {{260, 320}, {480, 600}, {820, 880}}
local LAVA_Y <const> = 10 * TILE_SIZE   -- the lava's surface (the top of row 11)

local DECOR <const> = {TREE_TOP, TREE_TRUNK, STUMP, BRAMBLE, LILY, HUT, SIGN, BONES}

Levels.embers = {
    name = "embers",
    title = "EMBER CRAGS",
    tileset = tileset,
    tiles = tiles,
    passable = DECOR,
    destructible = Levels.set(DECOR),
    pits = PITS,                          -- the lava pits and the castle's moat
    bridge = {480, 600},                  -- the drawbridge
    background = "embers",
    songs = {"scotland the brave", "bald mountain", "danse macabre"},
    general = "halftrack",                -- the general's flamethrower half-track
    band = "dragon",                      -- the dragons gather in the mountain (map/dragonband)
    skies = {"clear", "ash"},
    setup = function(map)
        local perches = {}
        for _, col in ipairs(TREES) do
            perches[#perches + 1] = {(col - 0.5) * TILE_SIZE + (col % 2 == 0 and -6 or 6), (HEIGHTS[col] - 3) * TILE_SIZE + 6}
        end
        map:addEmbers(PITS, LAVA_Y, {240, 630, 800}, perches, {{360, 440}, {620, 660}, {900, 1080}})
    end,
}
