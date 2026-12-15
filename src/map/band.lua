-- The creatures' band. Every so often a mythical creature walks across the
-- background, playing its instrument, to the mountain with the cave in it.
-- It throws a grapple over the peak, climbs the rope hand over hand up to
-- it, unhooks it, and crosses the ridge to the fixed rope on the left
-- peak (bigfoot, first in, ties it there). Everyone slides down that one
-- rope into the cave, steps off onto their ledge and stays where you can
-- see them, playing along with the rest. Bigfoot lights a fire; the next
-- one only shows up once the one before is inside (Settings "bandGap"
-- later). Each adds a part of the song (see music/music), until all eleven
-- play the whole thing together. Settings "bandSpeed" speeds them up.
--
-- Each map can have its own band, with its own cave (map/bands): the band
-- switches with the level, and each band's count is saved on its own.
--
-- The cave is drawn as a cutaway of the mountain (the same outline as the
-- background's, see Background.drawCaveRock), from the moment bigfoot
-- climbs in. Which song they play is Settings "bandSong" (a fixed song, or
-- switching every few waves).
--
-- How many are in the cave is saved, so the band keeps gathering across
-- runs. Lives across level changes (the cave is in every background).

import 'music/music'
import 'map/creatures'
import 'map/bands'
import 'map/background'
import 'settings'
import 'effects'

local gfx <const> = playdate.graphics
local floor <const>, rand <const>, sqrt <const> = math.floor, math.random, math.sqrt

-- (speeds at "bandSpeed" 1x; the setting multiplies them)
local SPEED <const> = 0.5                                     -- px per frame, walking (background space)
local CLIMB_SPEED <const> = 0.6                               -- ...climbing the rope
local SLIDE_SPEED <const> = 1.2                               -- ...sliding down the fixed rope
local BIGFOOT_MIN <const>, BIGFOOT_MAX <const> = 1 * 30, 2 * 30 -- frames before bigfoot, who starts the music
local STEP_FRAMES <const> = 9                                 -- walk animation speed
local CLIMB_STEP_FRAMES <const> = 7
local LEAN <const> = 20              -- degrees a climber leans into the rock
local FOOT_GAP <const> = 8           -- stands this far out from the mountain's foot to throw
local WINDUP_FRAMES <const> = 12     -- swinging the grapple round
local THROW_FRAMES <const> = 28      -- the grapple flying up over the peak
local THROW_ARC <const> = 34         -- px it flies above the peak on the way
local SET_FRAMES <const> = 10        -- a tug to check it holds
local TOP_FRAMES <const> = 24        -- on the peak, hauling the rope up
local TIE_FRAMES <const> = 30        -- bigfoot ties the fixed rope and lets it down
local HAND_Y <const> = -20           -- where the rope's held, up from the feet
local ROPE_BOTTOM <const> = 0        -- the fixed rope hangs down to here (cave mouth's floor = 0)
local MEMBERS <const> = #Song.PARTS

local function speed() return Settings.get("bandSpeed") end

-- frames before the next creature: Settings "bandGap" seconds, give or take
local function gapFrames()
    local s = Settings.get("bandGap") * 30
    return rand(floor(s * 0.8), floor(s * 1.2))
end

-- ---------------------------------------------------------------- cutaway

-- The cutaway image covers the mountain from x -104 to +111 and y -94 to
-- +10 around the cave mouth's floor. (Its corner sits on a multiple of 8
-- in the background, so its dithers line up with the background's.)
local CUT_LEFT <const>, CUT_TOP <const> = 104, 94
local CUT_W <const>, CUT_H <const> = 216, 104
local CHAMBER_FLOOR <const> = 8      -- the cave's floor, below the mouth's
local FIRE_X <const>, FIRE_Y <const> = 0, -2
local LIGHT_Y <const> = -16          -- the middle of the firelight
local DARK <const> = 0.85            -- the unlit cave: nearly black

-- Where each member stands in the cave, {x, feet y}, relative to the cave
-- mouth: bigfoot up behind the fire, the rest on two ledges and the floor.
local SPOTS <const> = {
    {0, -30},                                                   -- bigfoot
    {-24, -30}, {24, -30},                                      -- the top ledge
    {-46, -14}, {46, -14}, {-20, -14}, {20, -14},               -- the middle ledge
    {-62, 2}, {62, 2}, {-36, 2}, {36, 2},                       -- the floor, either side of the fire
}
local LEDGES <const> = {{-36, 36, -30}, {-58, 58, -14}}   -- {x1, x2, y}

-- the cave's inside: the outline pulled in toward the floor, a rim of rock
-- left all round
local function chamberPoints()
    local outline = Background.caveOutline()
    local pts = {}
    for _, p in ipairs(outline) do
        pts[#pts + 1] = {p[1] * 0.9, CHAMBER_FLOOR + (p[2] - CHAMBER_FLOOR) * 0.86}
    end
    return pts
end

-- in cutaway image coordinates
local function cx(x) return CUT_LEFT + x end
local function cy(y) return CUT_TOP + y end

local function polygonOf(pts)
    local flat = {}
    for _, p in ipairs(pts) do
        flat[#flat + 1], flat[#flat + 2] = cx(p[1]), cy(p[2])
    end
    local poly = playdate.geometry.polygon.new(table.unpack(flat))
    poly:close()
    return poly
end

-- The mountain cut open, for a level: the rock (like the background's),
-- the chamber, and the cracks under the peaks that lead down into it.
-- `lit`: firelight in the chamber (dark until bigfoot lights the fire).
local baseCache = {}
-- (defined further down: the rope everyone climbs)
local anchor, drawRope, drawKnot

local function baseImage(kind, lit, band)
    local key = kind .. tostring(lit) .. band
    if baseCache[key] then return baseCache[key] end
    local img = gfx.image.new(CUT_W, CUT_H, gfx.kColorClear)
    local chamber = chamberPoints()
    local chamberPoly = polygonOf(chamber)
    local outline, hooks = Background.caveOutline()
    gfx.pushContext(img)
        Background.drawCaveRock(kind, CUT_LEFT, CUT_TOP, CUT_H)
        if kind == "reef" then
            -- the waterline across the sea mount: only where the rock is
            local mask = gfx.image.new(CUT_W, CUT_H, gfx.kColorBlack)
            gfx.pushContext(mask)
                gfx.setColor(gfx.kColorWhite)
                Background.drawCaveRock(kind, CUT_LEFT, CUT_TOP, CUT_H)
            gfx.popContext()
            gfx.setStencilImage(mask)
            local bgLeft = Background.cave(kind) - CUT_LEFT   -- background x of the image's left edge
            Background.drawSurface(-bgLeft, bgLeft, bgLeft + CUT_W)
            gfx.clearStencil()
        end
        -- the crack under the left peak, where the fixed rope goes down
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(3)
        local peak, inner = outline[hooks[1]], chamber[hooks[1]]
        gfx.drawLine(cx(peak[1]), cy(peak[2] + 3), cx(peak[1]), cy(inner[2] + 4))
        gfx.setLineWidth(1)
        -- the chamber: dark rock, lit up around the fire
        ditherBlack(DARK, gfx.image.kDitherTypeBayer8x8)
        gfx.fillPolygon(chamberPoly)
        gfx.setColor(gfx.kColorBlack)
        if lit then
            local mask = gfx.image.new(CUT_W, CUT_H, gfx.kColorBlack)
            gfx.pushContext(mask)
                gfx.setColor(gfx.kColorWhite)
                gfx.fillPolygon(chamberPoly)
            gfx.popContext()
            gfx.setStencilImage(mask)
            gfx.setColor(gfx.kColorWhite)
            ditherBlack(0.5, gfx.image.kDitherTypeBayer8x8)
            gfx.fillEllipseInRect(cx(FIRE_X - 84), cy(LIGHT_Y - 58), 168, 116)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillEllipseInRect(cx(FIRE_X - 70), cy(LIGHT_Y - 48), 140, 96)
            gfx.clearStencil()
            -- ledges for the back rows to stand on
            for _, l in ipairs(LEDGES) do
                gfx.setColor(gfx.kColorBlack)
                ditherBlack(0.4, gfx.image.kDitherTypeBayer4x4)
                gfx.fillRect(cx(l[1]), cy(l[3]), l[2] - l[1], 4)
                gfx.setColor(gfx.kColorBlack)
                gfx.drawLine(cx(l[1]), cy(l[3]), cx(l[2]), cy(l[3]))
            end
            gfx.drawLine(cx(-70), cy(CHAMBER_FLOOR - 4), cx(74), cy(CHAMBER_FLOOR - 4))   -- the floor
        end
        -- the band's own furnishings, inside the chamber
        local def = Bands.get(band)
        local furnish = lit and def.cave or def.caveDark
        if furnish then
            local mask = gfx.image.new(CUT_W, CUT_H, gfx.kColorBlack)
            gfx.pushContext(mask)
                gfx.setColor(gfx.kColorWhite)
                gfx.fillPolygon(chamberPoly)
            gfx.popContext()
            gfx.setStencilImage(mask)
            furnish(cx, cy)
            gfx.clearStencil()
            gfx.setColor(gfx.kColorBlack)
        end
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(2)
        gfx.drawPolygon(chamberPoly)
        gfx.setLineWidth(1)
        -- the fixed rope everyone comes down, once the first one's in
        -- (drawn here, once: its twists cost milliseconds to redraw)
        if lit then
            local ax, ay = anchor()
            drawRope({cx(ax), cy(ay + 2), cx(ax), cy(ROPE_BOTTOM)})
            drawKnot(cx(ax), cy(ay + 1))
        end
    gfx.popContext()
    baseCache[key] = img
    return img
end

-- the fire: crossed logs and outlined, flickering flames
local function drawCampfire(x, y, flicker)
    local lean = flicker == 0 and -2 or 2
    local p = playdate.geometry.polygon.new(x - 12, y - 4, x - 9 + lean, y - 18, x - 4, y - 12, x + lean, y - 30,
        x + 4, y - 14, x + 8 + lean, y - 22, x + 12, y - 4)
    p:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(p)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.25, gfx.image.kDitherTypeBayer4x4)
    gfx.fillPolygon(p)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(p)
    local core = playdate.geometry.polygon.new(x - 5, y - 4, x - lean // 2, y - 16, x + 5, y - 4)
    core:close()
    gfx.setColor(gfx.kColorWhite)
    gfx.fillPolygon(core)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawPolygon(core)
    gfx.setLineWidth(3)
    gfx.drawLine(x - 14, y + 2, x + 14, y - 4)   -- logs
    gfx.drawLine(x - 14, y - 4, x + 14, y + 2)
    gfx.setLineWidth(1)
end

-- a sung note: an eighth note, black with a white rim
local function drawNote(x, y)
    for pass = 1, 2 do
        gfx.setColor(pass == 1 and gfx.kColorWhite or gfx.kColorBlack)
        local o = pass == 1 and 1 or 0
        gfx.fillEllipseInRect(x - o, y + 4 - o, 4 + 2 * o, 3 + 2 * o)
        gfx.fillRect(x + 3 - o, y - o, 1 + 2 * o, 6 + 2 * o)
        gfx.fillRect(x + 4 - o, y - o, 2 + 2 * o, 1 + 2 * o)
    end
end

local NOTE_CYCLE <const> = 30      -- frames for a note to rise and go
local NOTE_RISE <const> = 10       -- px it rises

-- one note, drawn once, for the little note sprites rising in the cave
local NOTE_IMAGE <const> = (function()
    local img = gfx.image.new(9, 11, gfx.kColorClear)
    gfx.pushContext(img)
        drawNote(1, 1)
    gfx.popContext()
    return img
end)()

-- the fixed rope everyone comes down: from the left peak, through the
-- crack, down to the floor. Its top, relative to the cave mouth.
anchor = function()
    local outline, hooks = Background.caveOutline()
    return outline[hooks[1]][1], outline[hooks[1]][2]
end

-- Draws a rope through points (a flat list): white rimmed so it shows on
-- rock, with twists across it every few px so it reads as rope, not as the
-- mountain's outline (as the harpoon's line does).
local TWIST_EVERY <const> = 3
drawRope = function(p)
    gfx.setColor(gfx.kColorWhite)
    gfx.setLineWidth(5)
    for i = 1, #p - 3, 2 do gfx.drawLine(p[i], p[i + 1], p[i + 2], p[i + 3]) end
    gfx.setColor(gfx.kColorBlack)
    gfx.setLineWidth(1)
    local walked = 0
    for i = 1, #p - 3, 2 do
        local x1, y1, x2, y2 = p[i], p[i + 1], p[i + 2], p[i + 3]
        gfx.drawLine(x1, y1, x2, y2)
        local sx, sy = x2 - x1, y2 - y1
        local seg = sqrt(sx * sx + sy * sy)
        if seg > 0 then
            local ux, uy = sx / seg, sy / seg
            local d = TWIST_EVERY - walked % TWIST_EVERY
            while d <= seg do
                local tx, ty = x1 + ux * d, y1 + uy * d
                gfx.drawLine(tx - ux - uy * 1.5, ty - uy + ux * 1.5, tx + ux + uy * 1.5, ty + uy - ux * 1.5)
                d += TWIST_EVERY
            end
            walked += seg
        end
    end
end

-- the knot round the peak
drawKnot = function(x, y)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillEllipseInRect(x - 3, y - 2, 6, 5)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(x - 3, y - 2, 6, 5)
end

-- The grapple hook on the rope's end at (x, y): a ring, a shank pointing
-- along (ux, uy) and three prongs curling back from its tip, white rimmed
-- like the rope.
local GRAPPLE_LENGTH <const> = 9
local function grappleLines(x, y, ux, uy)
    local nx, ny = -uy, ux
    local tx, ty = x + ux * GRAPPLE_LENGTH, y + uy * GRAPPLE_LENGTH
    return {
        {x, y, tx, ty},                                                      -- shank
        {tx, ty, tx + nx * 4, ty + ny * 4},                                  -- prongs out...
        {tx + nx * 4, ty + ny * 4, tx + nx * 5 - ux * 4, ty + ny * 5 - uy * 4},   -- ...and back
        {tx, ty, tx - nx * 4, ty - ny * 4},
        {tx - nx * 4, ty - ny * 4, tx - nx * 5 - ux * 4, ty - ny * 5 - uy * 4},
        {tx, ty, tx + ux * 2, ty + uy * 2},                                  -- the middle prong, end on
    }
end
local function drawGrapple(x, y, ux, uy)
    local len = sqrt(ux * ux + uy * uy)
    if len == 0 then ux, uy, len = 0, -1, 1 end
    ux, uy = ux / len, uy / len
    local lines = grappleLines(x, y, ux, uy)
    gfx.setColor(gfx.kColorWhite)
    gfx.setLineWidth(3)
    for _, l in ipairs(lines) do gfx.drawLine(l[1], l[2], l[3], l[4]) end
    gfx.fillCircleAtPoint(x, y, 3)
    gfx.setColor(gfx.kColorBlack)
    gfx.setLineWidth(1)
    for _, l in ipairs(lines) do gfx.drawLine(l[1], l[2], l[3], l[4]) end
    gfx.drawCircleAtPoint(x, y, 2)   -- the ring the rope's tied to
end

-- The cave with `members` in it, around the fire, in one pose of their
-- playing and one flicker of the fire: drawn once and kept (a few of them,
-- for the band in the cave now), since redrawing the rock, the rope, the
-- fire and eleven creatures every few frames cost the Playdate 6-14 ms.
local sceneCache, sceneFor = {}, nil
-- (the fire's drawn on top, from its own little images: it sits in front
-- of the back rows and clear of the floor row, so it can)
local FIRE_W <const>, FIRE_H <const> = 56, 48
local fireCache = {}
local function fireImage(band, flicker)
    local key = band .. flicker
    if fireCache[key] then return fireCache[key] end
    local img = gfx.image.new(FIRE_W, FIRE_H, gfx.kColorClear)
    gfx.pushContext(img)
        local fire = Bands.get(band).fire or drawCampfire
        fire(FIRE_W // 2, FIRE_H - 8, flicker)
    gfx.popContext()
    fireCache[key] = img
    return img
end

local function sceneImage(kind, band, members, playing, pose)
    local owner = kind .. band .. members
    if sceneFor ~= owner then sceneCache, sceneFor = {}, owner end
    local key = (playing and "p" or "r") .. pose
    if sceneCache[key] then return sceneCache[key] end
    local def = Bands.get(band)
    local img = gfx.image.new(CUT_W, CUT_H, gfx.kColorClear)
    gfx.pushContext(img)
        baseImage(kind, members > 0, band):draw(0, 0)
        if members > 0 then
            -- (the fixed rope's in the base image) back row first, the floor row last
            for _, row in ipairs({-30, -14, 2}) do
                for i = 1, members do
                    local spot = SPOTS[i]
                    if spot[2] == row then
                        local creature = Creatures.image(def.members[i], (playing and i % 2 == 0) and (7 - pose) or pose)
                        local w, h = creature:getSize()
                        creature:draw(cx(spot[1]) - w // 2, cy(spot[2]) - h,
                            spot[1] > FIRE_X and gfx.kImageFlippedX or gfx.kImageUnflipped)
                    end
                end
            end
        end
    gfx.popContext()
    sceneCache[key] = img
    return img
end

-- The cave with `members` in it, around the fire if it's lit. `playing`:
-- they play (and sing: notes rise over them, drawn on the kept scene).
local function drawCutaway(img, kind, band, members, playing, tick)
    local def = Bands.get(band)
    local pose = playing and (3 + floor(tick / 6) % 2) or 3
    img:clear(gfx.kColorClear)
    gfx.pushContext(img)
        sceneImage(kind, band, members, playing, pose):draw(0, 0)
        if members > 0 then
            fireImage(band, floor(tick / 5) % 2):draw(cx(FIRE_X) - FIRE_W // 2, cy(FIRE_Y) - (FIRE_H - 8))
        end
        if playing then
            for i = 1, members do
                local t = (tick + i * 11) % NOTE_CYCLE
                if t < NOTE_CYCLE * 2 // 3 then
                    local spot = SPOTS[i]
                    local _, h = Creatures.size(def.members[i])
                    local side = spot[1] > FIRE_X and -1 or 1
                    drawNote(cx(spot[1]) + side * 6 + (i % 3) - 2, cy(spot[2]) - h - 6 - t * NOTE_RISE // NOTE_CYCLE)
                end
            end
        end
    gfx.popContext()
end

-- ---------------------------------------------------------------- rope

-- The rope, as a line through points on screen: white rimmed so it shows
-- on the rock. Bounds kept to the points.
class("BandRope").extends(gfx.sprite)

function BandRope:init(z)
    BandRope.super.init(self)
    self:setIgnoresDrawOffset(true)
    self:setCenter(0, 0)
    self:setZIndex(z)
    self:setVisible(false)
    self:add()
end

-- pts: a flat list of screen x, y; grapple: {ux, uy}, draw the hook at the
-- last point, pointing that way. hands: a flat list of points to draw fists
-- at (gripping the rope); knot: a point to draw the knot round the peak at.
function BandRope:show(pts, grapple, hands, knot)
    local timing = Debug.perfDeep
    local t = timing and Perf.clock()
    self:place(pts, grapple, hands, knot)
    if timing then Perf.since("BandRope.show", t) end
end

-- copies list shifted by (-left, -top) into dst (reused, so no garbage);
-- returns dst (nil for no list) and whether anything differs from before
local function shiftInto(dst, list, left, top)
    if not list then
        local had = #dst > 0
        for i = #dst, 1, -1 do dst[i] = nil end
        return nil, had
    end
    local changed = #dst ~= #list
    for i = 1, #list, 2 do
        local x, y = list[i] - left, list[i + 1] - top
        if dst[i] ~= x or dst[i + 1] ~= y then
            changed = true
            dst[i], dst[i + 1] = x, y
        end
    end
    for i = #dst, #list + 1, -1 do dst[i] = nil end
    return dst, changed
end

local function grow(left, top, right, bottom, list)
    if not list then return left, top, right, bottom end
    for i = 1, #list, 2 do
        local x, y = list[i], list[i + 1]
        if x < left then left = x end
        if x > right then right = x end
        if y < top then top = y end
        if y > bottom then bottom = y end
    end
    return left, top, right, bottom
end

function BandRope:place(pts, grapple, hands, knot)
    local left, top, right, bottom = grow(math.huge, math.huge, -math.huge, -math.huge, pts)
    left, top, right, bottom = grow(left, top, right, bottom, hands)
    left, top, right, bottom = grow(left, top, right, bottom, knot)
    local pad = grapple and GRAPPLE_LENGTH + 6 or 4
    left, top, right, bottom = floor(left) - pad, floor(top) - pad, right + pad - 4, bottom + pad - 4
    -- shifted copies in tables of its own, refilled each time
    self.pointsBuf = self.pointsBuf or {}
    self.handsBuf = self.handsBuf or {}
    self.knotBuf = self.knotBuf or {}
    local c1, c2, c3
    self.points, c1 = shiftInto(self.pointsBuf, pts, left, top)
    self.hands, c2 = shiftInto(self.handsBuf, hands, left, top)
    self.knot, c3 = shiftInto(self.knotBuf, knot, left, top)
    local gx, gy = grapple and grapple[1], grapple and grapple[2]
    local changed = c1 or c2 or c3 or gx ~= self.gx or gy ~= self.gy or not self.image
    self.gx, self.gy = gx, gy
    self.grapple = grapple and self.grappleBuf or nil
    if grapple then
        self.grappleBuf = self.grappleBuf or {}
        self.grappleBuf[1], self.grappleBuf[2] = gx, gy
        self.grapple = self.grappleBuf
    end
    -- drawn into an image only when its shape changes, and into the same
    -- image while the size stays the same (its bounds are the rope's)
    if changed then
        local w, h = math.ceil(right) - left + 5, math.ceil(bottom) - top + 5
        local img = self.image
        if not img or self.imageW ~= w or self.imageH ~= h then
            self.imageW, self.imageH = w, h
            img = gfx.image.new(w, h, gfx.kColorClear)
            self.image = img
        else
            img:clear(gfx.kColorClear)
        end
        gfx.pushContext(img)
            self:render()
        gfx.popContext()
        self:setImage(img)
        self:markDirty()
    end
    self:setCenter(0, 0)
    self:moveTo(left, top)
    self:setVisible(true)
end

function BandRope:hide()
    self:setVisible(false)
end

function BandRope:render()
    local p = self.points or {}
    drawRope(p)
    if self.knot then drawKnot(self.knot[1], self.knot[2]) end
    local h = self.hands
    if h then
        for i = 1, #h, 2 do
            gfx.setColor(gfx.kColorWhite)
            gfx.fillRect(h[i] - 2, h[i + 1] - 2, 5, 5)
            gfx.setColor(gfx.kColorBlack)
            gfx.fillRect(h[i] - 1, h[i + 1] - 1, 3, 3)
        end
    end
    if self.grapple and #p >= 2 then
        drawGrapple(p[#p - 1], p[#p], self.grapple[1], self.grapple[2])
    end
end

-- ---------------------------------------------------------------- band

class("Band").extends()

-- a background-space sprite: positioned on screen from the scroll
local function bgSprite(z)
    local s = gfx.sprite.new()
    s:setIgnoresDrawOffset(true)
    s:setCenter(0.5, 1)
    s:setZIndex(z)
    s:setVisible(false)
    s:setUpdatesEnabled(false)
    s:add()
    return s
end

-- the song for a wave (Settings "bandSong": the map's songs taking turns,
-- every song taking turns, or one song)
function Band.songFor(wave)
    local choice = Settings.get("bandSong")
    local turn = (math.max(wave or 1, 1) - 1) // Settings.get("songWaves")
    if choice == "by map" then
        local list = Level.current and Level.current.songs
        if list and #list > 0 then
            local circuit = #Director.LEVELS * Director.WAVES_PER_LEVEL
            local visit = (math.max(wave or 1, 1) - 1) // circuit
            local g = Debug.game
            if visit == 0 and g and g.mode == "normal" and not g.training and not g.session then
                local fav = (Save.get("openers") or {})[g.levelName]
                if fav and Bands.count(Bands.key()) == MEMBERS then
                    for _, key in ipairs(list) do if fav == key then return key end end
                end
            end
            if Settings.get("songWaves") == 2 and #Director.LEVELS % #list == 0 then turn += visit end
            return list[turn % #list + 1]
        end
        choice = "by wave"
    end
    if choice ~= "by wave" then return choice end
    return Music.SONGS[turn % #Music.SONGS + 1].key
end

-- wave: the run's wave (picks the song)
function Band:init(wave)
    Band.super.init(self)
    self.visits = {}
    self.key = Bands.key()                                    -- which band (map/bands)
    self.members = math.min(Bands.count(self.key), MEMBERS)   -- in the cave
    self.walker = nil
    self.waitLeft = self.members == 0 and rand(BIGFOOT_MIN, BIGFOOT_MAX) or gapFrames()
    self.tick = 0
    self.wave = wave or 1
    self.walkerSprite = bgSprite(Z.BIGFOOT)
    self.ropeSprite = BandRope(Z.BIGFOOT + 1)   -- (in front: the creature holds it)
    self.cutawaySprite = bgSprite(Z.BIGFOOT - 2)
    self.cutawaySprite:setCenter(0, 0)
    self.cutawayShown = nil
    -- the fire and the rising notes: little sprites over the cave (so the
    -- cave picture itself only changes when the band's pose does)
    self.fireSprite = bgSprite(Z.BIGFOOT - 1)
    self.fireSprite:setCenter(0, 0)
    self.notes = bgSprite(Z.BIGFOOT - 1)
    self.notes:setCenter(0, 0)
    self.accent = bgSprite(Z.BIGFOOT - 1)
    self.accent:setCenter(0, 0)
    self.accent:setImage(NOTE_IMAGE)
    self.caveHidden = true
    if Debug.game and Debug.game.show and Debug.game.show.running then return end
    Music.setSong(Band.songFor(self.wave))
    self:playCave()
end

-- The music never stops once bigfoot is in: the band in the cave plays the
-- song over and over with the parts it has so far (all of it when complete).
function Band:playCave()
    if self.members == 0 then
        Music.stop()
    else
        Music.play(self.members, self.solo)
    end
end

function Band:isComplete()
    return self.members >= MEMBERS
end

-- the creature on its way in right now, if any (its part: Song.PARTS[index])
function Band:current()
    return self.walker
end

-- debug and tests: set how many are in the cave
function Band:setMembers(n)
    self.members = math.max(0, math.min(n, MEMBERS))
    Save.set(Bands.saveKey(self.key), self.members)
    self.walker = nil
    self.waitLeft = self.members == 0 and rand(BIGFOOT_MIN, BIGFOOT_MAX) or gapFrames()
    self:playCave()
end

-- The level changed to one with another band: this map's band takes over
-- the cave. Keep each visit's walker and wait clock within this run.
function Band:switchTo(key)
    self.visits[self.key] = {walker=self.walker, wait=self.waitLeft, members=self.members}
    self.key = key
    self.members = math.min(Bands.count(key), MEMBERS)
    local prior = self.visits[key]
    if prior and prior.members == self.members then
        self.walker, self.waitLeft = prior.walker, prior.wait
    else
        self.walker = nil
        self.waitLeft = self.members == 0 and rand(BIGFOOT_MIN, BIGFOOT_MAX) or gapFrames()
    end
    self.cutawayShown = nil
    self:playCave()
end

-- the band in the cave now (Bands.LIST)
function Band:band()
    return Bands.get(self.key)
end

-- starts the next creature's walk, from the side farther from the cave
function Band:appear()
    local index = self.members + 1
    local scroll = Background.scroll()
    local caveX = Background.cave(Level.current and Level.current.background)
    local name = self:band().members[index]
    local w = Creatures.size(name)
    local fromLeft = caveX - scroll > DISPLAY_WIDTH / 2
    self.walker = {
        index = index,
        name = name,
        dir = fromLeft and 1 or -1,
        x = fromLeft and (scroll - w) or (scroll + DISPLAY_WIDTH + w),   -- background x, while walking
        frame = 0,
        phase = "walk",   -- walk, throw, set, climb, top, ridge, tie, descend, ledge
        t = 0,            -- frames (or px, climbing and descending) into the phase
    }
    Music.play(index, index)
end

-- ------------------------------------------------- the way in (geometry)

-- The climb: from where the creature stands, along the outline to the
-- peak its rope's over. Points relative to the cave mouth.
local function climbPath(walker)
    -- (worked out once per walker: it was rebuilt several times a frame)
    if walker.path then return walker.path, walker.peak end
    local outline, hooks = Background.caveOutline()
    local foot = walker.dir > 0 and 1 or #outline
    local hook = walker.dir > 0 and hooks[1] or hooks[2]
    local path = {{outline[foot][1] - walker.dir * FOOT_GAP, 0}}
    for i = foot, hook, walker.dir do path[#path + 1] = outline[i] end
    walker.path, walker.peak = path, outline[hook]
    return path, outline[hook]
end

-- Along the ridge from the peak it climbed to the fixed rope's (nil if
-- it climbed that one).
local function ridgePath(walker)
    if walker.dir > 0 then return nil end
    local outline, hooks = Background.caveOutline()
    local path = {}
    for i = hooks[2], hooks[1], -1 do path[#path + 1] = outline[i] end
    return path
end

-- the point `dist` px along a path, and the direction it's heading there
local function along(path, dist)
    for i = 1, #path - 1 do
        local a, b = path[i], path[i + 1]
        local dx, dy = b[1] - a[1], b[2] - a[2]
        local len = sqrt(dx * dx + dy * dy)
        if dist <= len or i == #path - 1 then
            local f = len > 0 and math.min(dist / len, 1) or 1
            return a[1] + dx * f, a[2] + dy * f, dx
        end
        dist -= len
    end
    return path[1][1], path[1][2], 0
end

local function pathLength(path)
    local total = 0
    for i = 1, #path - 1 do
        local dx, dy = path[i + 1][1] - path[i][1], path[i + 1][2] - path[i][2]
        total += sqrt(dx * dx + dy * dy)
    end
    return total
end

-- where the slide down the fixed rope stops: the height of the creature's
-- row in the cave (it steps off onto its ledge there)
local function slideEnd(walker)
    return SPOTS[walker.index][2]
end

-- the hooked grapple's lie: down the far side of the peak it's over
local function hookDir(walker)
    local outline, hooks = Background.caveOutline()
    local i = walker.dir > 0 and hooks[1] or hooks[2]
    local far = outline[i + walker.dir]
    return far[1] - outline[i][1], far[2] - outline[i][2]
end

-- the grapple's flight from the hand to the peak: a point at 0..1
local function grappleAt(walker, f)
    local _, peak = climbPath(walker)
    local hx, hy = walker.standX + walker.dir * 6, HAND_Y
    local x = hx + (peak[1] - hx) * f
    local y = hy + (peak[2] - 3 - hy) * f - THROW_ARC * 4 * f * (1 - f)
    return x, y
end

-- ------------------------------------------------------------ update

-- the phase after `phase` for this walker (skipping the ridge if it climbed
-- the fixed rope's peak, and the tying once the rope's there)
function Band:nextPhase(walker, phase)
    local order = {"walk", "throw", "set", "climb", "top", "ridge", "tie", "descend", "ledge"}
    local i = 1
    while order[i] ~= phase do i += 1 end
    repeat
        i += 1
        local skip = (order[i] == "ridge" and ridgePath(walker) == nil)
            or (order[i] == "tie" and self.members > 0)
    until not skip
    return order[i]
end

-- Moves the creature on its way in along one frame. Returns true once it's
-- at its spot in the cave.
function Band:stepWalker(walker, caveX)
    walker.frame += 1
    local phase, pace = walker.phase, speed()
    local done = false
    if phase == "walk" then
        walker.x += walker.dir * SPEED * pace
        local path = climbPath(walker)
        local standX = path[1][1]
        if (walker.x - caveX - standX) * walker.dir >= 0 then
            walker.standX = standX
            done = true
        end
    elseif phase == "throw" then
        walker.t += 1
        done = walker.t >= WINDUP_FRAMES + THROW_FRAMES
    elseif phase == "set" then
        walker.t += 1
        done = walker.t >= SET_FRAMES
    elseif phase == "climb" then
        walker.t += CLIMB_SPEED * pace
        walker.climbLength = walker.climbLength or pathLength((climbPath(walker)))
        done = walker.t >= walker.climbLength
    elseif phase == "top" then
        walker.t += 1
        done = walker.t >= TOP_FRAMES
    elseif phase == "ridge" then
        walker.t += SPEED * pace
        walker.ridgeLength = walker.ridgeLength or pathLength(ridgePath(walker))
        done = walker.t >= walker.ridgeLength
    elseif phase == "tie" then
        walker.t += 1
        done = walker.t >= TIE_FRAMES
    elseif phase == "descend" then
        walker.t += SLIDE_SPEED * pace
        local _, ay = anchor()
        done = walker.t >= slideEnd(walker) - ay
    elseif phase == "ledge" then
        walker.t += SPEED * pace
        local ax = anchor()
        if walker.t >= math.abs(SPOTS[walker.index][1] - ax) then return true end
    end
    if done then walker.phase, walker.t = self:nextPhase(walker, phase), 0 end
    return false
end

-- tests: jumps the creature on its way in to the start of a phase
function Band:skipTo(phase)
    local w = assert(self.walker, "nobody on the way in")
    local caveX = Background.cave(Level.current and Level.current.background)
    w.standX = w.standX or climbPath(w)[1][1]
    w.x = caveX + w.standX
    w.phase, w.t = phase, 0
end

function Band:enterCave()
    self.walker = nil
    self.members += 1
    Save.set(Bands.saveKey(self.key), self.members)
    self:playCave()   -- (keeps playing; the newcomer joins the others)
    if not self:isComplete() then
        self.waitLeft = gapFrames()
    end
end

-- wave: the run's wave now (the song can change with it)
function Band:respond(id)
    local i = Mastery.part(id)
    self.answer, self.answerUntil = math.min(i, math.max(1,self.members)), self.tick + 30
    if self:isComplete() and not self.nextSolo then self.nextSolo = i end
end

function Band:update(wave)
    self.tick += 1
    if wave and wave ~= self.wave then self.wave = wave end
    -- The score only changes at a wave, map, lineup or settings change.
    local g = assert(Debug.game)
    if self.songWave ~= self.wave or self.songLevel ~= Level.current or self.songMembers ~= self.members
        or self.songRevision ~= Settings.revision or self.songMode ~= g.mode or self.songSession ~= g.session then
        local key = Bands.key()
        if key ~= self.key then self:switchTo(key) end
        self.songWave, self.songLevel, self.songMembers = self.wave, Level.current, self.members
        self.songRevision, self.songMode, self.songSession = Settings.revision, g.mode, g.session
        self.song = Band.songFor(self.wave)
    end
    local song = self.song
    if song ~= Music.state.song and not (Debug.game.show and Debug.game.show.running) then
        self.solo, self.nextSolo = self.nextSolo, nil
        Music.setSong(song)
        self:playCave()
        self:announce()
        if self.solo and self.members >= self.solo then
            Debug.game.guide.bandNews = "SOLO  "..Bands.get(self.key).members[self.solo]:upper()
        end
    end
    if Debug.game.session then
        if Debug.game.session == "remix" and Debug.game.arrangement then
            self.members = MEMBERS
            local solo = Debug.game.arrangement == 1 and 2 or 7
            if Music.state.featured ~= solo then Music.play(MEMBERS,solo) end
        end
        self:show()
        return
    end
    local walker = self.walker
    local timing = Debug.perfDeep
    local t = timing and Perf.clock()
    if self.members >= MEMBERS then
        -- nothing left to do but play
    elseif walker then
        local caveX = Background.cave(Level.current and Level.current.background)
        if self:stepWalker(walker, caveX) then self:enterCave() end
    else
        self.waitLeft -= 1
        if self.waitLeft <= 0 then self:appear() end
    end
    if timing then Perf.since("Band.step", t) end
    if timing then t = Perf.clock() end
    -- Even while the camera pans, the cave only moves on whole
    -- background pixels. Avoid updating all three layers between them.
    local scroll = Background.scroll()
    if not g.busy or self.tick % 3 == 0 or scroll ~= self.lastScroll or self.walker or self.walkerShown
        or self.shownMembers ~= self.members or self.shownBand ~= self.key or self.shownKind ~= Level.current.background then
        self.lastScroll = scroll
        self:show(scroll)
    end
    if timing then Perf.since("Band.show", t) end
end

-- a new song: says so over the cave, if anyone's there to play it
function Band:announce()
    if self.members == 0 or not Music.isEnabled() then return end
    local caveX, floorY = Background.cave(Level.current and Level.current.background)
    local camX = -gfx.getDrawOffset()
    local x = caveX - Background.scroll()
    if x > -40 and x < DISPLAY_WIDTH + 40 then
        local lines = {"THE BAND PLAYS", Music.title():upper()}
        local credit = Music.credit()
        if credit then lines[3] = "BY " .. credit:upper() end
        Popup(camX + clamp(x, 70, DISPLAY_WIDTH - 70), floorY - 100, lines)
    end
end

-- the phases with the cave opened up (someone's on top or going in)
local INSIDE <const> = {top = true, ridge = true, tie = true, descend = true, ledge = true}
local leanCache = {}   -- climbing creatures, tipped toward the rock

-- places and draws the walker, its rope and the cutaway for this frame
function Band:show(scroll)
    if not self.walker and not self.walkerShown and self.members == 0 and self.caveHidden then return end
    scroll = scroll or Background.scroll()
    local kind = Level.current and Level.current.background or "jungle"
    local caveX, floorY = Background.cave(kind)
    local ox, oy = caveX - scroll, floorY   -- the cave mouth's floor on screen

    local walker, ws, rope = self.walker, self.walkerSprite, self.ropeSprite
    local inside = walker and INSIDE[walker.phase]
    if walker then
        local x, y, facing, pose = walker.x - caveX, 0, walker.dir, floor(walker.frame / STEP_FRAMES) % 2 + 1
        local phase = walker.phase
        local lean = false
        local ax, ay = anchor()
        if phase == "throw" or phase == "set" then
            x = walker.standX
            pose = 3 + floor(walker.t / 4) % 2   -- swinging, tugging
            local hx, hy = ox + x + walker.dir * 6, oy + HAND_Y
            if phase == "set" then
                -- caught: the grapple hooked over the peak, the rope taut down to the hand
                local _, peak = climbPath(walker)
                rope:show({hx, hy, ox + peak[1], oy + peak[2]}, {hookDir(walker)})
            elseif walker.t >= WINDUP_FRAMES then
                -- flying: the grapple out in front, the rope paying out behind it
                local f = (walker.t - WINDUP_FRAMES) / THROW_FRAMES
                local pts = {hx, hy}
                for k = 1, 8 do
                    local gx, gy = grappleAt(walker, f * k / 8)
                    pts[#pts + 1], pts[#pts + 2] = ox + gx, oy + gy
                end
                local n = #pts
                rope:show(pts, {pts[n - 1] - pts[n - 3], pts[n] - pts[n - 2]})
            else
                -- whirling the grapple overhead
                local a = walker.t * 0.9
                local ux, uy = math.cos(a), math.sin(a) * 0.5
                rope:show({hx, hy, hx + ux * 9, hy - 6 + uy * 8}, {ux, uy})
            end
        elseif phase == "climb" then
            -- up the rope hand over hand, leaning into the rock: the rope
            -- runs from its fists up to the grapple on the peak (what's
            -- below it is out of sight, behind it)
            local path, peak = climbPath(walker)
            local px, py = along(path, walker.t)
            x, y, lean = px, py, true
            pose = floor(walker.frame / CLIMB_STEP_FRAMES) % 2 + 1
            local d = walker.dir
            local chestX, chestY = ox + px + d * 9, oy + py - 18
            local topX, topY = ox + peak[1], oy + peak[2]
            -- one fist at the chest, the other reaching up the rope, taking turns
            local dx, dy = topX - chestX, topY - chestY
            local len = math.max(sqrt(dx * dx + dy * dy), 1)
            local reach = (pose == 1) and 7 or 3
            local lowX, lowY = chestX + dx / len * reach, chestY + dy / len * reach
            local highX, highY = chestX + dx / len * (10 - reach), chestY + dy / len * (10 - reach)
            local fromX, fromY = lowX, lowY
            if len < 10 then fromX, fromY = topX, topY end   -- (there: hands on the grapple)
            rope:show({fromX, fromY, topX, topY}, {hookDir(walker)}, {lowX, lowY, highX, highY})
        elseif phase == "top" then
            -- on the peak: pulls the grapple free and reels it in to its hand
            local _, peak = climbPath(walker)
            x, y = peak[1], peak[2]
            pose = 3 + floor(walker.t / 4) % 2
            local hx, hy = ox + x + walker.dir * 6, oy + y + HAND_Y
            local f = math.min(walker.t / (TOP_FRAMES * 0.6), 1)
            local hookX, hookY = ox + peak[1], oy + peak[2]
            local gx, gy = hookX + (hx - hookX) * f, hookY + (hy + 8 - hookY) * f
            local fx, fy = hookDir(walker)
            -- turning from lying on the rock to hanging from the hand
            rope:show({hx, hy, gx, gy}, {fx * (1 - f), fy * (1 - f) + f}, {hx, hy})
        elseif phase == "ridge" then
            -- along the ridge to the fixed rope, with the coil
            local px, py, dx = along(ridgePath(walker), walker.t)
            x, y = px, py
            if dx ~= 0 then facing = dx > 0 and 1 or -1 end
            rope:hide()
        elseif phase == "tie" then
            -- bigfoot ties the rope round the peak and lets it down the crack
            x, y, facing = ax, ay, 1
            pose = 3 + floor(walker.t / 5) % 2
            local f = math.min(walker.t / TIE_FRAMES, 1)
            rope:show({ox + ax, oy + ay + 2, ox + ax, oy + ay + 2 + (ROPE_BOTTOM - ay - 2) * f}, false, nil,
                {ox + ax, oy + ay + 1})
        elseif phase == "descend" then
            -- sliding down the fixed rope, holding on overhead
            x, y, facing, pose = ax + 1, ay + walker.t, 1, 3
            rope:show({ox + ax, oy + ay + 2, ox + ax, oy + ROPE_BOTTOM}, false,
                {ox + ax, oy + y - 30, ox + ax, oy + y - 25}, {ox + ax, oy + ay + 1})
        elseif phase == "ledge" then
            -- stepping off along its ledge to its spot
            local spot = SPOTS[walker.index]
            local d = spot[1] >= ax and 1 or -1
            x, y, facing = ax + d * walker.t, spot[2], d
            rope:show({ox + ax, oy + ay + 2, ox + ax, oy + ROPE_BOTTOM}, false, nil, {ox + ax, oy + ay + 1})
        else
            rope:hide()
        end
        local img = Creatures.image(walker.name, pose)
        if lean then
            -- tipped toward the rock; placed so the feet stay on the path
            local key = walker.name .. pose
            leanCache[key] = leanCache[key] or img:rotatedImage(LEAN)
            local h = select(2, img:getSize())
            local r = math.rad(LEAN)
            local centerX = ox + x + facing * (h / 2) * math.sin(r)
            local centerY = oy + y - (h / 2) * math.cos(r)
            img = leanCache[key]
            ws:setImage(img, facing < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
            ws:moveTo(floor(centerX), floor(centerY + select(2, img:getSize()) / 2))
        else
            ws:setImage(img, facing < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
            ws:moveTo(floor(ox + x), floor(oy + y))
        end
        if not self.walkerShown then
            self.walkerShown = true
            ws:setVisible(true)
        end
    elseif self.walkerShown then
        self.walkerShown = false
        ws:setVisible(false)
        rope:hide()
    end

    -- the cave, open once someone's going in
    local cut = self.cutawaySprite
    local open = self.members > 0 or inside
    -- The walker can travel outside the cutaway. Cull only the cave layers.
    if not open or ox < CUT_LEFT - CUT_W - 10 or ox > DISPLAY_WIDTH + CUT_LEFT + 10 then
        if not self.caveHidden then
            cut:setVisible(false)
            self.fireSprite:setVisible(false)
            self.notes:setVisible(false)
            self.accent:setVisible(false)
            self.caveHidden = true
        end
        return
    end
    local entered = self.caveHidden
    self.caveHidden = false
    local playing = self.members > 0 and Music.isPlaying()
    local changed = entered or self.shownMembers ~= self.members or self.shownBand ~= self.key
        or self.shownKind ~= kind or self.shownPlaying ~= playing
    local cutX, cutY = floor(ox) - CUT_LEFT, oy - CUT_TOP
    local moved = changed or self.lastX ~= cutX or self.lastY ~= cutY
    local fs, notes = self.fireSprite, self.notes
    if changed then
        self.shownMembers, self.shownBand, self.shownKind, self.shownPlaying = self.members, self.key, kind, playing
        cut:setVisible(true)
        fs:setVisible(self.members > 0)
        notes:setVisible(playing)
        self.noteFrames = {}
    end
    if moved then
        self.lastX, self.lastY = cutX, cutY
        cut:moveTo(cutX, cutY)
        fs:moveTo(cutX + cx(FIRE_X) - FIRE_W // 2, cutY + cy(FIRE_Y) - (FIRE_H - 8))
        notes:moveTo(cutX, cutY)
    end
    local tick = self.tick
    local pose = playing and 3 + tick // 6 % 2 or 3
    if changed or pose ~= self.cutawayShown then
        self.cutawayShown = pose
        cut:setImage(sceneImage(kind, self.key, self.members, playing, pose))
    end
    local flicker = tick // 5 % 2
    if self.members > 0 and (changed or flicker ~= self.fireShown) then
        self.fireShown = flicker
        fs:setImage(fireImage(self.key, flicker))
    end

    -- One layer for the ten distinct positions in the rising-note loop.
    -- The current soloist gets a separately timed accent.
    if playing and (changed or tick % 3 == 0) then
        local phase = (tick % NOTE_CYCLE) // 3 * 3
        local image = self.noteFrames[phase]
        if not image then
            image = gfx.image.new(CUT_W, CUT_H, gfx.kColorClear)
            local members = Bands.get(self.key).members
            gfx.pushContext(image)
            for i = 1, self.members do
                local t = (phase + i * 11) % NOTE_CYCLE
                if t < NOTE_CYCLE * 2 // 3 then
                    local spot = SPOTS[i]
                    local _, h = Creatures.size(members[i])
                    local side = spot[1] > FIRE_X and -1 or 1
                    NOTE_IMAGE:draw(cx(spot[1]) + side * 6 + i % 3 - 3, cy(spot[2]) - h - 7 - t * NOTE_RISE // NOTE_CYCLE)
                end
            end
            gfx.popContext()
            self.noteFrames[phase] = image
        end
        notes:setImage(image)
    end
    if self.answer and tick <= self.answerUntil then
        local i = self.answer
        local spot = SPOTS[i]
        local _, h = Creatures.size(Bands.get(self.key).members[i])
        local t = tick * 3 % NOTE_CYCLE
        self.accent:moveTo(cutX + cx(spot[1]) - 3, cutY + cy(spot[2]) - h - 7 - t * NOTE_RISE // NOTE_CYCLE)
        self.accent:setVisible(true)
        self.accentShown = true
    elseif self.accentShown then
        self.accent:setVisible(false)
        self.accentShown = false
    end
end

-- the cave as one picture, as it looks now (tests' screenshots)
function Band:caveSnapshot()
    local img = gfx.image.new(CUT_W, CUT_H, gfx.kColorClear)
    local kind = Level.current and Level.current.background or "jungle"
    drawCutaway(img, kind, self.key, self.members, Music.isPlaying() and self.members > 0, self.tick)
    return img
end

function Band:destroy()
    Music.stop()
    self.walkerSprite:remove()
    self.ropeSprite:remove()
    self.cutawaySprite:remove()
    self.fireSprite:remove()
    self.notes:remove()
    self.accent:remove()
end

Band.MEMBERS = MEMBERS
Band.SPOTS = SPOTS
