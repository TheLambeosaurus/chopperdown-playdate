-- The moon, the Sea of Tranquility: low gravity (big floaty jumps), from
-- the landing site past a crater with a golf ball in it, through a moon
-- base of glass domes and an antenna, past a planted flag, over a second
-- crater, up onto a crashed lander you can climb, and up the crystal
-- slopes. Landers on thrusters come instead of helicopters (no air for a
-- rotor). The moon rabbit hops about, a rover beeps, the cow jumps over
-- the moon (the Earth, from here) and the dish runs away with the spoon.
-- The moon folk gather in a lava tube in the crater wall (map/moonband).

import 'levels/levels'

local gfx <const> = playdate.graphics

-- tile ids
local DUST <const>, BEDROCK <const>, RIM <const>, PRINT <const>, HULL <const>, HULL_TOP <const> = 1, 2, 3, 4, 5, 6
local DOME_L <const>, DOME_R <const>, ANTENNA <const>, FLAG <const>, CRYSTAL <const>, ROCK <const>, GOLF <const> = 7, 8, 9, 10, 11, 12, 13

local function bedrock(y0)
    ditherBlack(0.45)
    gfx.fillRect(0, y0, 20, 20 - y0)
    gfx.setColor(gfx.kColorBlack)
end

local DRAW = {}

-- grey dust, pocked with tiny craters
DRAW[DUST] = function()
    bedrock(3)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(0, 1, 20, 3)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(0, 0, 19, 0)
    gfx.drawEllipseInRect(3, 6, 5, 3)
    gfx.drawEllipseInRect(12, 12, 4, 2)
    gfx.drawPixel(16, 5)
end

DRAW[BEDROCK] = function()
    bedrock(0)
    gfx.drawEllipseInRect(5, 4, 6, 3)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawPixel(14, 13)
    gfx.setColor(gfx.kColorBlack)
end

-- a crater's raised lip
DRAW[RIM] = function()
    bedrock(6)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(-2, 0, 24, 10)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawArc(10, 6, 11, 290, 70)
    for x = 2, 18, 5 do gfx.drawPixel(x, 4) end
end

-- dust with the very first bootprint in it
DRAW[PRINT] = function()
    DRAW[DUST]()
    gfx.fillRoundRect(6, 1, 9, 3, 1)
    gfx.setColor(gfx.kColorWhite)
    for x = 7, 13, 2 do gfx.drawPixel(x, 2) end   -- the tread
    gfx.setColor(gfx.kColorBlack)
end

-- the crashed lander's hull: gold foil, crumpled
DRAW[HULL] = function()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(0, 0, 20, 20)
    ditherBlack(0.35, gfx.image.kDitherTypeBayer4x4)
    gfx.fillRect(0, 0, 20, 20)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(0, 0, 20, 20)
    gfx.drawLine(0, 7, 8, 11)                  -- crumples
    gfx.drawLine(8, 11, 19, 6)
    gfx.drawLine(4, 15, 15, 17)
end

-- ...its top, a bent leg sticking up and a hatch
DRAW[HULL_TOP] = function()
    DRAW[HULL]()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(5, 3, 9, 6)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(5, 3, 9, 6)          -- the hatch
end

-- a glass dome of the moon base (left and right halves)
local function dome(cx)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(cx - 18, 2, 36, 36)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.1, gfx.image.kDitherTypeBayer4x4)
    gfx.fillEllipseInRect(cx - 18, 2, 36, 36)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(cx - 18, 2, 36, 36)
    for _, a in ipairs({-9, 0, 9}) do gfx.drawLine(cx + a, 2 + math.abs(a) // 3, cx + a * 2, 20) end   -- struts
    gfx.drawLine(cx - 17, 14, cx + 17, 14)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawArc(cx - 6, 12, 7, 290, 350)       -- glint
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(cx - 4, 12, 8, 8)             -- the door
end
DRAW[DOME_L] = function() dome(20) end
DRAW[DOME_R] = function() dome(0) end

-- an antenna mast with a dish
DRAW[ANTENNA] = function()
    gfx.drawLine(10, 6, 10, 19)
    gfx.drawLine(6, 19, 10, 12)
    gfx.drawLine(14, 19, 10, 12)
    gfx.drawArc(10, 9, 7, 210, 330)
    gfx.drawLine(10, 9, 13, 3)
    gfx.fillRect(12, 2, 3, 2)
end

-- a planted flag, stiff (no wind), its stripes
DRAW[FLAG] = function()
    gfx.drawLine(4, 1, 4, 19)
    gfx.drawLine(4, 1, 17, 1)                  -- the rod that holds it out
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(5, 2, 12, 8)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(5, 2, 12, 8)
    gfx.fillRect(5, 2, 5, 4)
    gfx.drawLine(10, 6, 16, 6)
    gfx.drawLine(5, 8, 16, 8)
end

-- crystals sticking out of the dust
DRAW[CRYSTAL] = function()
    for _, c in ipairs({{5, 8, -2}, {10, 3, 0}, {15, 9, 2}}) do
        local x, top, lean = c[1], c[2], c[3]
        gfx.setColor(gfx.kColorWhite)
        gfx.fillPolygon(x - 2, 19, x + 2, 19, x + 2 + lean, top + 3, x + lean, top, x - 2 + lean, top + 3)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawPolygon(x - 2, 19, x + 2, 19, x + 2 + lean, top + 3, x + lean, top, x - 2 + lean, top + 3)
        gfx.drawLine(x + lean, top, x, 19)
    end
end

DRAW[ROCK] = function()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(3, 10, 14, 10)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.4)
    gfx.fillEllipseInRect(3, 10, 14, 10)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(3, 10, 14, 10)
    gfx.drawEllipseInRect(7, 13, 3, 2)
end

-- a golf ball, left behind
DRAW[GOLF] = function()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillCircleAtPoint(10, 17, 3)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawCircleAtPoint(10, 17, 3)
    gfx.drawPixel(9, 16)
    gfx.drawPixel(11, 18)
end

local function tileset()
    local drawers = {}
    for id = 1, #DRAW do drawers[id] = DRAW[id] end
    return Levels.drawTiles(drawers)
end

local HEIGHTS <const> = Levels.heights({
    {1, 2, 9}, {3, 12, 12}, {13, 14, 11}, {15, 18, 12}, {19, 26, 10}, {27, 29, 11}, {30, 34, 12},
    {35, 36, 11}, {37, 44, 10}, {45, 47, 9}, {48, 50, 9}, {51, 55, 8}, {56, 56, 7},
})
local RIMS <const> = Levels.set({14, 19, 29, 35})

local function tiles()
    local place = {}
    local function add(col, row, id) place[#place + 1] = {col, row, id} end
    -- the moon base: two domes and an antenna
    add(20, 9, DOME_L)
    add(21, 9, DOME_R)
    add(24, 9, DOME_L)
    add(25, 9, DOME_R)
    add(22, 9, ANTENNA)
    add(26, 9, FLAG)
    -- the crashed lander, on its side: climb on it
    for col = 40, 42 do add(col, 9, HULL) end
    for col = 40, 42 do add(col, 8, col == 41 and HULL_TOP or HULL) end
    for _, col in ipairs({46, 49, 53}) do add(col, HEIGHTS[col] - 1, CRYSTAL) end
    for _, col in ipairs({6, 28, 37, 54}) do add(col, HEIGHTS[col] - 1, ROCK) end
    add(32, 11, GOLF)
    return Levels.layout(HEIGHTS,
        function(col)
            if col == 9 then return PRINT end
            return RIMS[col] and RIM or DUST
        end,
        function() return BEDROCK end,
        place)
end

local DECOR <const> = {DOME_L, DOME_R, ANTENNA, FLAG, CRYSTAL, ROCK, GOLF}

Levels.moon = {
    name = "moon",
    landingX = 630,
    title = "SEA OF TRANQUILITY",
    tileset = tileset,
    tiles = tiles,
    passable = DECOR,
    destructible = Levels.set({ANTENNA, FLAG, CRYSTAL, ROCK, GOLF}),
    bridge = {780, 860},                  -- crates land on the crashed lander sometimes
    background = "moon",
    songs = {"clair de lune", "zarathustra", "hey diddle diddle"},
    general = "buggy",                    -- the general's moon buggy
    band = "moon",                        -- the moon folk (map/moonband)
    landers = true,                       -- landers instead of helicopters
    skies = {"clear"},
    physics = {lowGravity = true},
    setup = function(map)
        map:addMoon({rabbits = {{60, 230}, {760, 1060}}, rovers = {{380, 500}}})
    end,
}
