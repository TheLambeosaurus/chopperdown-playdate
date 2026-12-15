-- Parallax backgrounds behind the level (the sky tile is see-through) and
-- the jungle's waterfall. Drawn once into images when the level loads.

import 'rng'
import 'levels/levels'

local gfx <const> = playdate.graphics
local floor <const>, sin <const> = math.floor, math.sin

-- (defined up here: the cave's drawing functions hang off it)
class("Background").extends(gfx.sprite)

local WIDTH <const> = 640      -- the background repeats every 640 px
local PARALLAX <const> = 0.35  -- moves at about a third of the camera's speed

-- The creatures' cave: where it sits in every background (x across the
-- background image, on screen at all camera positions) and its floor.
local CAVE_X <const> = 320
local CAVE_FLOOR <const> = {jungle = 150, snow = 150, reef = 150, embers = 150, swamp = 150, sky = 150, moon = 150}   -- (above most of the foreground)

-- a seeded generator so a background looks the same every time
-- (Rng: 32-bit safe, unlike a multiply-based one on the Playdate)
local function seeded(seed)
    local rng = Rng.new(seed)
    return function(a, b) return rng:random(a, b) end
end

-- A band of tree crowns along a ragged line, back to front: each crown is
-- filled white first so the ones in front cover the outlines behind them,
-- then shaded with a light dither and outlined. Kept pale so the level's
-- plants and the action stand out against it.
local function treeline(r, baseY, minR, maxR, shade)
    local x = -20
    while x < WIDTH + 20 do
        local rad = r(minR, maxR)
        local y = baseY - r(0, maxR)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(x, y, rad)
        gfx.fillRect(x - rad, y, rad * 2, DISPLAY_HEIGHT - y)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(shade, gfx.image.kDitherTypeBayer8x8)
        gfx.fillCircleAtPoint(x, y, rad)
        gfx.fillRect(x - rad, y, rad * 2, DISPLAY_HEIGHT - y)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawArc(x, y, rad, 270, 90)                -- the crown's top edge
        x += r(rad // 2, rad)
    end
end

-- A palm tree from its foot at (x, groundY), `h` tall, its trunk curving
-- over by `lean` px (negative: to the left) toward the crown: a ringed
-- trunk, a few coconuts and drooping fronds with leaflets hanging off
-- them. `shade` darkens the trunk (pale far off, darker up close).
function Background.drawPalm(x, groundY, h, lean, shade)
    local n = 8
    local pts = {}
    for i = 0, n do
        local f = i / n
        pts[i] = {x + lean * f * f, groundY - h * f}
    end
    local crownX, crownY = pts[n][1], pts[n][2]
    -- the trunk: white, tapering, shaded, outlined, with rings
    for i = 0, n - 1 do
        local a, b = pts[i], pts[i + 1]
        local w = 5 - i * 2 // n
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(w + 2)
        gfx.drawLine(a[1], a[2], b[1], b[2])
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(shade, gfx.image.kDitherTypeBayer4x4)
        gfx.setLineWidth(w)
        gfx.drawLine(a[1], a[2], b[1], b[2])
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(1)
        gfx.drawLine(a[1] - w // 2, a[2] - 1, a[1] + w // 2, a[2] - 2)   -- a ring
    end
    -- fronds: out from the crown and drooping, leaflets hanging below
    local fronds = {{-1, -0.55}, {-1, -0.05}, {-0.45, -0.95}, {0.45, -0.95}, {1, -0.55}, {1, -0.05}}
    local reach = h * 0.42
    for _, d in ipairs(fronds) do
        local px, py = crownX, crownY
        for k = 1, 6 do
            local t = k / 6
            local fx = crownX + d[1] * reach * t
            local fy = crownY + d[2] * reach * t + reach * 0.55 * t * t
            gfx.setColor(gfx.kColorWhite)
            gfx.setLineWidth(4)
            gfx.drawLine(px, py, fx, fy)
            gfx.setColor(gfx.kColorBlack)
            gfx.setLineWidth(2)
            gfx.drawLine(px, py, fx, fy)
            gfx.setLineWidth(1)
            local leaf = 4 + (1 - t) * 3
            gfx.drawLine(fx, fy, fx - d[1] * 2, fy + leaf)      -- leaflets
            gfx.drawLine(fx, fy, fx + d[1] * 3, fy + leaf - 1)
            px, py = fx, fy
        end
    end
    gfx.setLineWidth(1)
    -- coconuts
    for _, c in ipairs({{-2, 3}, {2, 4}, {0, 6}}) do
        gfx.setColor(gfx.kColorBlack)
        gfx.fillCircleAtPoint(crownX + c[1], crownY + c[2], 2)
    end
end

-- palms along the jungle: (x, height, lean)
local BACK_PALMS <const> = {{24, 46, 8}, {88, 60, -10}, {136, 40, 6}, {436, 54, 9}, {508, 64, -12}, {590, 44, 7}}

-- the cave mouth: a dark arch with a rocky rim
local function caveMouth(floorY)
    local x = CAVE_X
    gfx.setColor(gfx.kColorBlack)
    gfx.fillEllipseInRect(x - 13, floorY - 30, 26, 24)
    gfx.fillRect(x - 13, floorY - 18, 26, 18)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawLine(x - 15, floorY - 14, x - 14, floorY - 22)    -- light on the rim
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(x - 30, floorY, x + 30, floorY)               -- the path in
end

-- The cave mountain's outline (x from the cave mouth, y up from its floor
-- is negative), from its left foot over both peaks to its right foot. The
-- band climbs it (map/band): a rope goes over a peak, they climb up, then
-- down a crack under the peak into the cave.
local CAVE_OUTLINE <const> = {{-81, 0}, {-75, -30}, {-45, -60}, {-18, -88}, {6, -76}, {26, -84}, {55, -52},
    {85, -26}, {89, 0}}
local CAVE_HOOKS <const> = {4, 6}   -- the peaks a rope is thrown over, coming from the left and from the right
local CAVE_SHADE <const> = {jungle = 0.3, snow = 0.18, reef = 0.35, embers = 0.5, swamp = 0.4, sky = 0.22, moon = 0.3}
-- boulders on the reef's sea mount (x, y, r), where the others have crags
local BOULDERS <const> = {{-44, -18, 16}, {-8, -30, 20}, {30, -22, 18}, {14, -58, 11}, {-30, -52, 12}, {58, -10, 14}}

-- The craggy mountain with the cave in its side, its cave mouth's floor at
-- (x, floorY), down to `bottom`. Also drawn into the band's cutaway, so
-- the two match.
function Background.drawCaveRock(kind, x, floorY, bottom)
    local pts = {x - 100, bottom}
    for i = 2, #CAVE_OUTLINE - 1 do
        pts[#pts + 1], pts[#pts + 2] = x + CAVE_OUTLINE[i][1], floorY + CAVE_OUTLINE[i][2]
    end
    pts[#pts + 1], pts[#pts + 2] = x + 105, bottom
    local p = playdate.geometry.polygon.new(table.unpack(pts))
    p:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(p)
    gfx.setColor(gfx.kColorBlack)   -- (dithers draw in the current color)
    ditherBlack(CAVE_SHADE[kind] or CAVE_SHADE.jungle, gfx.image.kDitherTypeBayer8x8)
    gfx.fillPolygon(p)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(p)
    if kind == "reef" then
        for _, b in ipairs(BOULDERS) do gfx.drawArc(x + b[1], floorY + b[2], b[3], 280, 80) end
    else
        -- crags
        gfx.drawLine(x - 18, floorY - 88, x - 28, floorY - 58)
        gfx.drawLine(x + 26, floorY - 84, x + 33, floorY - 56)
        gfx.drawLine(x - 45, floorY - 60, x - 40, floorY - 40)
        gfx.drawLine(x + 55, floorY - 52, x + 48, floorY - 34)
    end
end

-- the outline the band climbs, the peaks they throw a rope over (indexes
-- into it, from the left and from the right), relative to the cave mouth
function Background.caveOutline()
    return CAVE_OUTLINE, CAVE_HOOKS
end

local function caveMountain(kind, floorY)
    Background.drawCaveRock(kind, CAVE_X, floorY, DISPLAY_HEIGHT)
    caveMouth(floorY)
end

-- A jagged mountain ridge across the whole background, joined up at the
-- ends so it repeats seamlessly: sharp peaks and saddles, filled pale,
-- the side away from the light shaded darker, and a black ridgeline.
local function ridge(r, baseY, minTop, maxTop, shade)
    local pts = {}
    local x = 0
    while x < WIDTH - 30 do
        local top = r(minTop, maxTop)
        pts[#pts + 1] = {x, top}                                        -- a peak
        local saddle = math.min(top + r(18, 40), baseY - 6)
        pts[#pts + 1] = {x + r(14, 26), saddle}                         -- the saddle after it
        x += r(34, 60)
    end
    pts[#pts + 1] = {WIDTH, pts[1][2]}   -- (the same peak as at x = 0: it repeats)
    for _, offset in ipairs({-WIDTH, 0}) do
        local flat = {offset, DISPLAY_HEIGHT}
        for _, p in ipairs(pts) do flat[#flat + 1], flat[#flat + 2] = p[1] + offset, p[2] end
        flat[#flat + 1], flat[#flat + 2] = WIDTH + offset, DISPLAY_HEIGHT
        local poly = playdate.geometry.polygon.new(table.unpack(flat))
        poly:close()
        gfx.setColor(gfx.kColorWhite)
        gfx.fillPolygon(poly)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(shade, gfx.image.kDitherTypeBayer8x8)
        gfx.fillPolygon(poly)
        -- the shady side of each peak (light from the left)
        for i = 1, #pts - 1, 2 do
            local peak, saddle = pts[i], pts[i + 1]
            local px, py = peak[1] + offset, peak[2]
            ditherBlack(shade + 0.12, gfx.image.kDitherTypeBayer8x8)
            gfx.fillTriangle(px, py, saddle[1] + offset, saddle[2], px + 2, baseY)
        end
        gfx.setColor(gfx.kColorBlack)
        for i = 1, #pts - 1 do
            gfx.drawLine(pts[i][1] + offset, pts[i][2], pts[i + 1][1] + offset, pts[i + 1][2])
        end
    end
end

-- The waterfall: off a cliff just left of the cave mountain, into a pool
-- at its foot. The cliff and the pool are in the background image; the
-- falling water is a little sprite of its own so it can move (Waterfall).
local FALL_X <const>, FALL_TOP <const>, FALL_BOTTOM <const> = 188, 78, 156
local FALL_W <const> = 12
local function waterfallCliff()
    local cliff = playdate.geometry.polygon.new(150, DISPLAY_HEIGHT, 152, 120, 158, 96, 166, 84, 174, 80,
        FALL_X - 2, FALL_TOP - 2, FALL_X + FALL_W + 2, FALL_TOP - 2, 210, 74, 220, 82, 228, 104, 234, DISPLAY_HEIGHT)
    cliff:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(cliff)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.32, gfx.image.kDitherTypeBayer8x8)
    gfx.fillPolygon(cliff)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(cliff)
    -- a crag or two on the rock face
    gfx.drawLine(166, 88, 164, 124)
    gfx.drawLine(214, 80, 218, 116)
    -- the water's channel, worn into the lip
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(FALL_X, FALL_TOP - 3, FALL_W, FALL_BOTTOM - FALL_TOP + 3)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(FALL_X - 1, FALL_TOP - 3, FALL_X - 1, FALL_BOTTOM)
    gfx.drawLine(FALL_X + FALL_W, FALL_TOP - 3, FALL_X + FALL_W, FALL_BOTTOM)
    -- the pool, and the river leading off from it
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(FALL_X - 20, FALL_BOTTOM - 4, FALL_W + 40, 12)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(FALL_X - 20, FALL_BOTTOM - 4, FALL_W + 40, 12)
    for i = 0, 2 do
        gfx.drawLine(FALL_X - 12 + i * 12, FALL_BOTTOM + 2 + i % 2 * 2, FALL_X - 6 + i * 12, FALL_BOTTOM + 2 + i % 2 * 2)
    end
end

local function jungleImage()
    local img = gfx.image.new(WIDTH, DISPLAY_HEIGHT, gfx.kColorWhite)
    local r = seeded(7)
    gfx.pushContext(img)
        ridge(r, 176, 56, 92, 0.05)      -- mountains, pale with distance
        waterfallCliff()
        treeline(r, 190, 5, 9, 0.2)      -- the jungle at their feet
        for _, p in ipairs(BACK_PALMS) do Background.drawPalm(p[1], 192, p[2], p[3], 0.25) end
        caveMountain("jungle", CAVE_FLOOR.jungle)
    gfx.popContext()
    return img
end

-- a mountain range: outlined peaks with snowcaps, shaded below
local function mountains(r, baseY, minH, maxH, shade)
    local x = -40
    while x < WIDTH + 40 do
        local h, w = r(minH, maxH), r(50, 90)
        local peakX, peakY = x + w // 2, baseY - h
        gfx.setColor(gfx.kColorWhite)
        gfx.fillTriangle(x, baseY, x + w, baseY, peakX, peakY)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(shade, gfx.image.kDitherTypeBayer8x8)
        gfx.fillTriangle(x + w // 6, baseY, x + w, baseY, peakX, peakY + h // 3)   -- the shady side
        gfx.fillRect(x, baseY, w, DISPLAY_HEIGHT - baseY)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawLine(x, baseY, peakX, peakY)
        gfx.drawLine(peakX, peakY, x + w, baseY)
        -- a jagged snowline
        local sx = h // 3
        gfx.drawLine(peakX - sx * w // (2 * h), peakY + sx, peakX - 3, peakY + sx - 4)
        gfx.drawLine(peakX - 3, peakY + sx - 4, peakX + 2, peakY + sx + 2)
        gfx.drawLine(peakX + 2, peakY + sx + 2, peakX + sx * w // (2 * h), peakY + sx)
        x += r(w // 2, w)
    end
end

-- a row of little pines along a line
local function pines(r, baseY, shade)
    ditherBlack(shade, gfx.image.kDitherTypeBayer8x8)
    local x = 0
    while x < WIDTH do
        local h = r(10, 22)
        gfx.fillTriangle(x - h // 3, baseY, x + h // 3, baseY, x, baseY - h)
        x += r(6, 16)
    end
    gfx.fillRect(0, baseY, WIDTH, DISPLAY_HEIGHT - baseY)
end

local function snowImage()
    local img = gfx.image.new(WIDTH, DISPLAY_HEIGHT, gfx.kColorWhite)
    local r = seeded(11)
    gfx.pushContext(img)
        mountains(r, 150, 50, 100, 0.12)
        mountains(r, 175, 30, 60, 0.2)
        caveMountain("snow", CAVE_FLOOR.snow)
        pines(r, 196, 0.25)
    gfx.popContext()
    return img
end

-- the reef's water surface: a rippling line and a dark band under it, for
-- background x from x1 to x2, drawn with background x = 0 at `left`
function Background.drawSurface(left, x1, x2)
    local surface = Levels.REEF_SURFACE_Y
    gfx.setColor(gfx.kColorBlack)
    local py = nil
    for sx = x1 - x1 % 4, x2 + 4, 4 do
        local y = surface + math.floor(sin(sx / 9) * 2 + 0.5)
        if py then gfx.drawLine(left + sx - 4, py, left + sx, y) end
        py = y
    end
    ditherBlack(0.4)
    gfx.fillRect(left + x1, surface + 3, x2 - x1, 2)
end

local function reefImage()
    local img = gfx.image.new(WIDTH, DISPLAY_HEIGHT, gfx.kColorWhite)
    local r = seeded(23)
    local surface = Levels.REEF_SURFACE_Y
    gfx.pushContext(img)
        -- the water: light dither, darker with depth
        for y = surface, DISPLAY_HEIGHT, 20 do
            ditherBlack(0.08 + (y - surface) / DISPLAY_HEIGHT * 0.22, gfx.image.kDitherTypeBayer8x8)
            gfx.fillRect(0, y, WIDTH, 20)
        end
        -- shafts of light slanting down from the surface
        gfx.setColor(gfx.kColorWhite)
        for _ = 1, 7 do
            local x = r(0, WIDTH)
            local w = r(8, 20)
            gfx.fillPolygon(x, surface, x + w, surface, x + w + 50, DISPLAY_HEIGHT, x + 50, DISPLAY_HEIGHT)
        end
        -- distant reef: lumpy outcrops along the bottom
        local x = -10
        while x < WIDTH + 10 do
            local rad = r(10, 26)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillCircleAtPoint(x, 200 - r(0, 20), rad)
            ditherBlack(0.28, gfx.image.kDitherTypeBayer8x8)
            gfx.fillCircleAtPoint(x, 200 - r(0, 20), rad)
            x += r(14, 30)
        end
        ditherBlack(0.28, gfx.image.kDitherTypeBayer8x8)
        gfx.fillRect(0, 200, WIDTH, DISPLAY_HEIGHT - 200)
        -- the surface: open sky above
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(0, 0, WIDTH, surface)
        -- a sea mount with the cave in it, its top out of the water
        caveMountain("reef", CAVE_FLOOR.reef)
        -- the surface: a rippling line (across the sea mount too)
        Background.drawSurface(0, 0, WIDTH)
    gfx.popContext()
    return img
end

-- ---------------------------------------------------------------- embers

-- The volcano, smoking, lava running down its side, centred on x
local function volcano(x, baseY, h, halfW)
    local rimW = halfW // 4
    local cone = playdate.geometry.polygon.new(x - halfW, baseY, x - rimW, baseY - h, x - rimW // 3, baseY - h + 4,
        x + rimW // 3, baseY - h + 4, x + rimW, baseY - h, x + halfW, baseY)
    cone:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(cone)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.4, gfx.image.kDitherTypeBayer8x8)
    gfx.fillPolygon(cone)
    ditherBlack(0.55, gfx.image.kDitherTypeBayer8x8)   -- the shady side
    gfx.fillTriangle(x + rimW, baseY - h, x + halfW, baseY, x + 6, baseY)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(cone)
    -- lava streaming from the crater: white rivulets, outlined
    for _, s in ipairs({{-4, -30, 0.55}, {3, 20, 0.8}, {-1, -8, 0.95}}) do
        local x1, y1 = x + s[1], baseY - h + 3
        local x2, y2 = x + s[2], baseY - h + floor(h * s[3])
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(4)
        gfx.drawLine(x1, y1, x2, y2)
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(2)
        gfx.drawLine(x1, y1, x2, y2)
        gfx.setLineWidth(1)
    end
    -- the plume: puffs piling up and drifting right
    for i = 0, 6 do
        local px, py, pr = x + i * 9 - 4, baseY - h - 8 - i * 9, 7 + i * 2
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(px, py, pr)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.5 - i * 0.05, gfx.image.kDitherTypeBayer8x8)
        gfx.fillCircleAtPoint(px, py, pr)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawArc(px, py, pr, 260, 100)
    end
end

-- the ruined castle on its hill: a broken keep and a tower
local function castle(x, baseY)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(x - 50, baseY - 22, 110, 44)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.35, gfx.image.kDitherTypeBayer8x8)
    gfx.fillEllipseInRect(x - 50, baseY - 22, 110, 44)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawArc(x + 5, baseY, 55, 290, 70)
    local function block(bx, by, w, h)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(bx, by, w, h)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.18, gfx.image.kDitherTypeBayer8x8)
        gfx.fillRect(bx, by, w, h)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawRect(bx, by, w, h)
    end
    -- the tower, crenellated, a slit of a window
    block(x + 10, baseY - 74, 18, 60)
    for i = 0, 2 do block(x + 9 + i * 7, baseY - 79, 5, 6) end
    gfx.fillRect(x + 17, baseY - 60, 3, 8)
    -- the keep, its top broken off in a jagged line
    local keep = playdate.geometry.polygon.new(x - 26, baseY - 14, x - 26, baseY - 44, x - 18, baseY - 50,
        x - 12, baseY - 40, x - 6, baseY - 47, x + 2, baseY - 36, x + 10, baseY - 38, x + 10, baseY - 14)
    keep:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(keep)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.25, gfx.image.kDitherTypeBayer8x8)
    gfx.fillPolygon(keep)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(keep)
    gfx.fillRect(x - 18, baseY - 32, 4, 7)
    gfx.fillRect(x - 6, baseY - 30, 4, 7)
end

-- bones and a skull, piled on a mound of scorched earth outside the
-- dragons' cave: (x, floorY) is the middle of the mound's foot
local function bonePile(x, floorY)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.7, gfx.image.kDitherTypeBayer8x8)
    gfx.fillEllipseInRect(x - 22, floorY - 8, 44, 16)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawArc(x, floorY, 22, 290, 70)
    local function bone(x1, y1, x2, y2)
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(5)
        gfx.drawLine(x1, y1, x2, y2)
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(3)
        gfx.drawLine(x1, y1, x2, y2)
        gfx.setLineWidth(1)
        for _, e in ipairs({{x1, y1}, {x2, y2}}) do
            gfx.setColor(gfx.kColorWhite)
            gfx.fillCircleAtPoint(e[1], e[2], 3)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawCircleAtPoint(e[1], e[2], 3)
        end
    end
    bone(x - 18, floorY - 4, x + 4, floorY - 12)
    bone(x - 4, floorY - 3, x + 18, floorY - 7)
    -- a ribcage
    for i = 0, 2 do
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(3)
        gfx.drawArc(x + 8, floorY - 6, 8 - i * 2, 270, 90)
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(1)
        gfx.drawArc(x + 8, floorY - 6, 9 - i * 2, 270, 90)
    end
    -- the skull, on top
    local sx, sy = x - 12, floorY - 24
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(sx, sy, 16, 13)
    gfx.fillRect(sx + 3, sy + 10, 10, 5)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(sx, sy, 16, 13)
    gfx.drawRect(sx + 3, sy + 10, 10, 5)
    gfx.fillEllipseInRect(sx + 3, sy + 4, 4, 4)       -- eye sockets
    gfx.fillEllipseInRect(sx + 9, sy + 4, 4, 4)
    gfx.drawLine(sx + 7, sy + 10, sx + 8, sy + 9)      -- nose
    for tx = sx + 5, sx + 11, 2 do gfx.drawLine(tx, sy + 11, tx, sy + 14) end   -- teeth
end

-- jagged black rocks along the foot of the background
local function crags(r, baseY, shade)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(shade, gfx.image.kDitherTypeBayer8x8)
    local x = 0
    while x < WIDTH do
        local h, w = r(8, 20), r(8, 18)
        gfx.fillTriangle(x - w // 2, baseY, x + w // 2, baseY, x + r(-3, 3), baseY - h)
        x += r(6, 14)
    end
    gfx.fillRect(0, baseY, WIDTH, DISPLAY_HEIGHT - baseY)
end

local function embersImage()
    local img = gfx.image.new(WIDTH, DISPLAY_HEIGHT, gfx.kColorWhite)
    local r = seeded(31)
    gfx.pushContext(img)
        ridge(r, 176, 60, 100, 0.12)     -- jagged peaks, far off
        volcano(110, 178, 120, 95)
        castle(520, 178)
        caveMountain("embers", CAVE_FLOOR.embers)
        bonePile(CAVE_X - 114, CAVE_FLOOR.embers + 8)
        crags(r, 198, 0.6)
    gfx.popContext()
    return img
end

-- ---------------------------------------------------------------- swamp

-- a bald cypress at x on the waterline: a flared trunk, flat sprays of
-- needles, moss hanging in strands
local function cypress(r, x, baseY, h, shade)
    -- the trunk, buttressed at the foot
    local trunk = playdate.geometry.polygon.new(x - 3, baseY - h + 8, x + 3, baseY - h + 8, x + 4, baseY - 14,
        x + 10, baseY, x - 10, baseY, x - 4, baseY - 14)
    trunk:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(trunk)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(shade + 0.25, gfx.image.kDitherTypeBayer8x8)
    gfx.fillPolygon(trunk)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(trunk)
    -- flat sprays of needles in tiers, wider going down, moss hanging off them
    for i = 0, 3 do
        local sy = baseY - h + i * 9
        local sw = 18 + i * 8
        local sx = x - sw // 2 + (i % 2 == 0 and -3 or 3)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(sx, sy - 4, sw, 9)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(shade + 0.15, gfx.image.kDitherTypeBayer8x8)
        gfx.fillEllipseInRect(sx, sy - 4, sw, 9)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawEllipseInRect(sx, sy - 4, sw, 9)
        for mx = sx + 3, sx + sw - 3, 3 do
            gfx.drawLine(mx, sy + 4, mx + r(-1, 1), sy + 6 + r(2, 10))   -- moss
        end
    end
end

-- the shack on stilts, in the distance
local function stiltShack(x, baseY)
    gfx.setColor(gfx.kColorBlack)
    for _, sx in ipairs({x + 2, x + 12, x + 24}) do gfx.drawLine(sx, baseY - 14, sx, baseY) end
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(x, baseY - 30, 28, 16)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.3, gfx.image.kDitherTypeBayer8x8)
    gfx.fillRect(x, baseY - 30, 28, 16)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawRect(x, baseY - 30, 28, 16)
    gfx.drawLine(x - 4, baseY - 28, x + 14, baseY - 40)          -- a tin roof
    gfx.drawLine(x + 14, baseY - 40, x + 32, baseY - 28)
    gfx.fillRect(x + 18, baseY - 26, 5, 6)                       -- window
    gfx.drawLine(x + 22, baseY - 40, x + 22, baseY - 46)         -- a stovepipe
    gfx.fillRect(x + 21, baseY - 48, 3, 2)
end

-- a tin lean-to over the cave mouth, propped on two poles
local function leanTo(floorY)
    local x = CAVE_X
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(x - 20, floorY, x - 20, floorY - 30)
    gfx.drawLine(x + 22, floorY, x + 22, floorY - 24)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(x - 26, floorY - 30, x + 28, floorY - 22, x + 28, floorY - 26, x - 26, floorY - 36)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(x - 26, floorY - 30, x + 28, floorY - 22, x + 28, floorY - 26, x - 26, floorY - 36)
    for lx = x - 22, x + 26, 4 do gfx.drawLine(lx, floorY - 35 + (lx - x + 26) * 9 // 54, lx, floorY - 30 + (lx - x + 26) * 8 // 54) end
end

local function swampImage()
    local img = gfx.image.new(WIDTH, DISPLAY_HEIGHT, gfx.kColorWhite)
    local r = seeded(41)
    gfx.pushContext(img)
        treeline(r, 172, 6, 12, 0.12)        -- the far woods, faded
        for x = 20, WIDTH, 80 do cypress(r, x + r(-15, 15), 182, r(55, 85), 0.25) end
        stiltShack(500, 182)
        caveMountain("swamp", CAVE_FLOOR.swamp)
        leanTo(CAVE_FLOOR.swamp)
        -- the fog bank lying over the water
        gfx.setColor(gfx.kColorWhite)
        ditherBlack(0.5, gfx.image.kDitherTypeBayer8x8)
        gfx.fillRect(0, 168, WIDTH, 16)
        -- the still water at the back, reeds along it
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.35, gfx.image.kDitherTypeBayer8x8)
        gfx.fillRect(0, 184, WIDTH, DISPLAY_HEIGHT - 184)
        gfx.setColor(gfx.kColorBlack)
        for x = 0, WIDTH, 5 do gfx.drawLine(x, 184, x + r(-1, 1), 184 - r(3, 9)) end
        gfx.setColor(gfx.kColorWhite)
        for _ = 1, 30 do
            local x, y = r(0, WIDTH), r(188, 220)
            gfx.drawLine(x, y, x + r(4, 10), y)                  -- ripples
        end
    gfx.popContext()
    return img
end

-- ---------------------------------------------------------------- sky

-- a bank of cloud along y: puffs, white, outlined along their tops
local function cloudBank(r, y, minR, maxR, shade)
    local x = -20
    while x < WIDTH + 20 do
        local rad = r(minR, maxR)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(x, y, rad)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawArc(x, y, rad, 290, 70)
        x += r(rad, rad * 2)
    end
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(0, y, WIDTH, DISPLAY_HEIGHT - y)
    if shade > 0 then
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(shade, gfx.image.kDitherTypeBayer8x8)
        gfx.fillRect(0, y + 6, WIDTH, DISPLAY_HEIGHT - y - 6)
    end
end

-- a little floating island far off, a waterfall pouring off it into nothing
local function farIsle(x, y, w)
    local p = playdate.geometry.polygon.new(x - w // 2, y, x + w // 2, y, x + w // 6, y + w // 2, x - w // 8, y + w * 2 // 3)
    p:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(p)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.3, gfx.image.kDitherTypeBayer8x8)
    gfx.fillPolygon(p)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(p)
    for tx = x - w // 2 + 3, x + w // 2 - 3, 5 do gfx.drawLine(tx, y, tx + 1, y - 3) end   -- grass
    -- the waterfall, thinning to spray as it falls
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(x + w // 2 - 6, y, 3, 60)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(x + w // 2 - 7, y, x + w // 2 - 7, y + 40)
    gfx.drawLine(x + w // 2 - 3, y, x + w // 2 - 3, y + 30)
end

-- the sky whale, drifting by far off
local function skyWhale(x, y)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(x, y, 60, 22)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.35, gfx.image.kDitherTypeBayer8x8)
    gfx.fillEllipseInRect(x, y, 60, 22)
    gfx.fillTriangle(x + 2, y + 10, x - 14, y, x - 12, y + 20)   -- tail flukes
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(x, y, 60, 22)
    gfx.drawLine(x + 30, y + 16, x + 38, y + 26)                -- fin
    gfx.fillRect(x + 48, y + 8, 2, 2)                           -- eye
    gfx.drawLine(x + 40, y + 15, x + 58, y + 13)                -- mouth
end

-- a kite on a long string, from somewhere below
local function kite(x, y)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(x, y - 8, x + 6, y, x, y + 10, x - 6, y)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(x, y - 8, x + 6, y, x, y + 10, x - 6, y)
    gfx.drawLine(x, y + 10, x - 4, y + 18)
    gfx.drawLine(x - 4, y + 18, x + 1, y + 24)
    gfx.drawLine(x, y + 10, x + 30, DISPLAY_HEIGHT)             -- the string
end

local function skyImage()
    local img = gfx.image.new(WIDTH, DISPLAY_HEIGHT, gfx.kColorWhite)
    local r = seeded(53)
    gfx.pushContext(img)
        farIsle(70, 70, 46)
        farIsle(540, 96, 36)
        skyWhale(420, 40)
        kite(180, 60)
        cloudBank(r, 186, 10, 18, 0.12)           -- far clouds, below everything
        caveMountain("sky", CAVE_FLOOR.sky)
        -- the floating mountain's underside, roots trailing into the clouds
        gfx.setColor(gfx.kColorBlack)
        for x = CAVE_X - 70, CAVE_X + 80, 12 do
            gfx.drawLine(x, 160, x + r(-4, 4), 176 + r(0, 14))
        end
        cloudBank(r, 200, 12, 20, 0)              -- nearer clouds over its foot
    gfx.popContext()
    return img
end

-- ---------------------------------------------------------------- moon

-- the Earth hanging in the black sky: half lit, clouds and continents
local function earth(x, y, r)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillCircleAtPoint(x, y, r)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.35, gfx.image.kDitherTypeBayer8x8)
    gfx.fillEllipseInRect(x - r + 4, y - r + 6, r, r - 4)       -- a continent
    gfx.fillEllipseInRect(x + 2, y + 2, r - 6, r - 8)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawArc(x, y, r - 4, 200, 260)                          -- a swirl of cloud
    -- the night side
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.8, gfx.image.kDitherTypeBayer8x8)
    gfx.fillEllipseInRect(x - r // 3, y - r, r * 2 - r // 3, r * 2)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawCircleAtPoint(x, y, r)
end

local function moonImage()
    local img = gfx.image.new(WIDTH, DISPLAY_HEIGHT, gfx.kColorBlack)
    local r = seeded(61)
    gfx.pushContext(img)
        -- stars
        gfx.setColor(gfx.kColorWhite)
        for _ = 1, 160 do
            local x, y = r(0, WIDTH - 1), r(0, 170)
            gfx.drawPixel(x, y)
            if r(1, 12) == 1 then                           -- a bright one
                gfx.drawPixel(x - 1, y)
                gfx.drawPixel(x + 1, y)
                gfx.drawPixel(x, y - 1)
                gfx.drawPixel(x, y + 1)
            end
        end
        earth(470, 54, 26)
        ridge(r, 176, 110, 150, 0.45)                       -- crater rims far off, grey
        caveMountain("moon", CAVE_FLOOR.moon)
        -- the grey plain in front, pocked with craters
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(0, 190, WIDTH, DISPLAY_HEIGHT - 190)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.35, gfx.image.kDitherTypeBayer8x8)
        gfx.fillRect(0, 190, WIDTH, DISPLAY_HEIGHT - 190)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawLine(0, 190, WIDTH, 190)
        for _ = 1, 14 do
            local x, y, w = r(0, WIDTH), r(196, 226), r(10, 26)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillEllipseInRect(x, y, w, w // 3)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawEllipseInRect(x, y, w, w // 3)
        end
    gfx.popContext()
    return img
end

local BUILDERS <const> = {jungle = jungleImage, snow = snowImage, reef = reefImage, embers = embersImage, swamp = swampImage,
    sky = skyImage, moon = moonImage}
local cache = {}

-- How far the background has scrolled, and where the cave is: creatures
-- walking to it are drawn in background space. A longer level scrolls it
-- proportionally slower, so the cave's in view from end to end.
function Background.scroll()
    local camX = -gfx.getDrawOffset()
    local parallax = PARALLAX * math.min(1, STANDARD_WORLD_WIDTH / WORLD_MAX_X)
    return floor(camX * parallax) % WIDTH
end

-- the cave's x across the background image, and its floor for a level
function Background.cave(kind)
    return CAVE_X, CAVE_FLOOR[kind] or CAVE_FLOOR.jungle
end

-- The background for a level: screen-fixed, scrolled sideways at a slower
-- rate than the camera for depth. It's the whole background image, slid
-- left (the Playdate draws just the part on screen, with no Lua drawing
-- each time something moves in front of it), and a second copy after it
-- for where it wraps round.
local function screenSprite(image)
    local s = gfx.sprite.new(image)
    s:setIgnoresDrawOffset(true)
    s:setCenter(0, 0)
    s:setZIndex(Z.BACKGROUND)
    return s
end

function Background:init(kind)
    Background.super.init(self, nil)
    -- The seven deterministic panoramas are exported from BUILDERS with
    -- the Simulator. Fall back to the original builder for new levels.
    cache[kind] = cache[kind] or gfx.image.new("scenery/"..kind) or BUILDERS[kind]()
    self.image = cache[kind]
    self.shownX = nil
    self:setImage(self.image)
    self:setIgnoresDrawOffset(true)
    self:setCenter(0, 0)
    self:setZIndex(Z.BACKGROUND)
    self:moveTo(0, 0)
    self:add()
    self.wrap = screenSprite(self.image)
    self.wrap:setVisible(false)
    self.wrap:setUpdatesEnabled(false)
    self.wrap:add()
end

function Background:update()
    local x = Background.scroll()
    if x ~= self.shownX then
        self.shownX = x
        self:moveTo(-x, 0)
        local wraps = WIDTH - x < DISPLAY_WIDTH
        if self.wrapped ~= wraps then
            self.wrapped = wraps
            self.wrap:setVisible(wraps)
        end
        if wraps then self.wrap:moveTo(WIDTH - x, 0) end
    end
end

function Background:remove()
    self.wrap:remove()
    Background.super.remove(self)
end

-- ---------------------------------------------------------- waterfall

-- the falling water in the jungle's background (nil elsewhere): x, top,
-- bottom across the background image
function Background.waterfall(kind)
    if kind ~= "jungle" then return nil end
    return FALL_X, FALL_TOP, FALL_BOTTOM
end

local FALL_FRAMES <const> = 4
local FALL_FRAME_TICKS <const> = 3   -- updates per frame of falling water
local fallImages = nil
local function waterfallImages()
    if fallImages then return fallImages end
    fallImages = {}
    local h = FALL_BOTTOM - FALL_TOP
    for f = 1, FALL_FRAMES do
        local img = gfx.image.new(FALL_W + 8, h + 8, gfx.kColorClear)
        gfx.pushContext(img)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillRect(4, 0, FALL_W, h)
            gfx.setColor(gfx.kColorBlack)
            -- streaks of water, stepping down a little every frame
            for i, lane in ipairs({1, 4, 7, 10}) do
                local phase = (f * 4 + i * 7) % 12
                for y = phase - 12, h, 12 do
                    gfx.drawLine(4 + lane, math.max(y, 0), 4 + lane, math.min(y + 5, h - 1))
                end
            end
            -- spray where it hits the pool, puffing in and out
            gfx.setColor(gfx.kColorWhite)
            local puff = f % 2
            gfx.fillEllipseInRect(0, h - 4 - puff, FALL_W + 8, 8 + puff)
            gfx.setColor(gfx.kColorBlack)
            ditherBlack(0.5)
            gfx.drawEllipseInRect(0, h - 4 - puff, FALL_W + 8, 8 + puff)
        gfx.popContext()
        fallImages[f] = img
    end
    return fallImages
end

-- The falling water, scrolled with the background (ahead of it, behind
-- the creatures walking past).
class("Waterfall").extends(gfx.sprite)

function Waterfall:init()
    Waterfall.super.init(self)
    self.images = waterfallImages()
    self.tick = 0
    self.shownFrame = 1
    self:setIgnoresDrawOffset(true)
    self:setCenter(0, 0)
    self:setImage(self.images[1])
    self:setZIndex(Z.BACKGROUND + 1)
    self:add()
end

function Waterfall:update()
    self.tick += 1
    local frame = floor(self.tick / FALL_FRAME_TICKS) % FALL_FRAMES + 1
    if frame ~= self.shownFrame then
        self.shownFrame = frame
        self:setImage(self.images[frame])
    end
    -- where it is on screen (the background repeats every WIDTH px)
    local x = (FALL_X - 4 - Background.scroll()) % WIDTH
    if x > DISPLAY_WIDTH then x -= WIDTH end
    if self.shownX ~= x then
        self.shownX = x
        self:moveTo(x, FALL_TOP)
    end
end
