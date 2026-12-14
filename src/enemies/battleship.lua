import 'enemies/boss'
import 'enemies/generalrides'
import 'effects'

-- The boss on the water: a battleship riding the surface, its big guns
-- above the waves and its weak points below them, where you swim:
--   torpedo tubes   in the bow: fire a pair of torpedoes that find your depth
--   sonar dome      under the bow: pings, then the big guns fire a salvo of
--                   shells that plunge into the water around you
--   screws          at the stern: churn, then roll depth charges off the
--                   stern, fused for the depth you're at
--   magazine        behind an armoured keel plate amidships (the core):
--                   once the rest are wrecked the plate blows off; it dumps
--                   charges as it rams back and forth. Hit it to sink her.
-- A design for Boss (enemies/boss.lua): the same parts, bar and rules.

local gfx <const> = playdate.graphics
local rand <const> = math.random

local W <const>, H <const> = 232, 98
local WATERLINE <const> = 62
local SURFACE_Y <const> = Levels and Levels.REEF_SURFACE_Y or 78
local SHELL_SPREAD <const> = 38
local CHARGE_DAMAGE <const>, CHARGE_RADIUS <const> = 12, 28

-- the big guns' muzzles (facing left), for the salvo's flashes
local MUZZLES <const> = {{20, 39}, {44, 29}, {230, 39}}
local FUNNEL <const> = {152, 14}

local function black() gfx.setColor(gfx.kColorBlack) end
local function white() gfx.setColor(gfx.kColorWhite) end

-- ------------------------------------------------------------------ hull

-- a gun turret: a sloped house and a long barrel, pointing left or right
local function turret(x, y, w, left, barrel)
    black()
    gfx.fillRect(left and x - barrel or x + w, y + 3, barrel, 2)
    ditherBlack(0.3)
    gfx.fillPolygon(x, y + 8, x + 3, y, x + w - 3, y, x + w, y + 8)
    black()
    gfx.drawPolygon(x, y + 8, x + 3, y, x + w - 3, y, x + w, y + 8)
    gfx.drawLine(x + 6, y + 3, x + w - 6, y + 3)
end

local function hullFrame(f)
    local img = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(img)
        -- the main mast with a turning radar, and the aft mast
        black()
        gfx.fillRect(119, 0, 2, 12)
        gfx.fillRect(112, 5, 16, 1)
        local rw = ({8, 5, 1, 5})[f]
        gfx.fillRect(120 - rw, 1, rw * 2, 2)
        gfx.fillRect(176, 18, 2, 28)
        gfx.drawLine(170, 24, 184, 24)
        -- the funnel, raked back
        ditherBlack(0.4)
        gfx.fillPolygon(140, 46, 144, 16, 160, 16, 164, 46)
        black()
        gfx.drawPolygon(140, 46, 144, 16, 160, 16, 164, 46)
        gfx.fillRect(143, 14, 18, 4)
        -- the bridge: stepped blocks with dark windows
        for _, b in ipairs({{100, 32, 32, 14}, {104, 20, 24, 12}, {108, 10, 16, 10}}) do
            ditherBlack(0.25)
            gfx.fillRect(b[1], b[2], b[3], b[4])
            black()
            gfx.drawRect(b[1], b[2], b[3], b[4])
        end
        gfx.fillRect(106, 23, 20, 3)
        gfx.fillRect(110, 13, 12, 2)
        gfx.fillRect(103, 36, 26, 2)
        -- three big turrets: A and B (on its barbette) forward, C aft
        turret(46, 36, 24, true, 26)
        ditherBlack(0.3)
        gfx.fillRect(76, 34, 20, 10)
        black()
        gfx.drawRect(76, 34, 20, 10)
        turret(74, 26, 24, true, 30)
        turret(184, 36, 24, false, 22)
        -- secondary guns
        for _, g in ipairs({{88, 40}, {166, 40}}) do
            gfx.fillRect(g[1], g[2], 8, 4)
            gfx.drawLine(g[1] - 4, g[2] + 1, g[1], g[2] + 1)
        end
        -- the hull: grey above the water, dark bottom paint below
        local hull = playdate.geometry.polygon.new(0, 36, 24, 44, 206, 44, 230, 40, 230, 62, 224, 72, 202, 84,
            40, 84, 16, 76, 6, 62)
        hull:close()
        white()
        gfx.fillPolygon(hull)
        ditherBlack(0.25)
        gfx.fillPolygon(hull)
        ditherBlack(0.65, gfx.image.kDitherTypeBayer8x8)
        gfx.fillPolygon(6, WATERLINE, 230, WATERLINE, 224, 72, 202, 84, 40, 84, 16, 76)
        black()
        gfx.setLineWidth(2)
        gfx.drawPolygon(hull)
        gfx.setLineWidth(1)
        gfx.fillRect(6, WATERLINE - 1, 224, 2)              -- the boot-top
        gfx.drawLine(24, 47, 206, 47)                        -- deck edge
        for x = 30, 200, 12 do gfx.fillRect(x, 52, 2, 2) end   -- portholes
        gfx.fillRect(13, 46, 3, 4)                           -- the anchor
        white()
        gfx.fillRect(30, 49, 11, 7)                          -- hull number
        black()
        gfx.drawRect(30, 49, 11, 7)
        gfx.drawLine(33, 51, 33, 54)
        gfx.drawLine(36, 51, 38, 51)
        gfx.drawLine(38, 51, 36, 54)
        -- the ensign on the stern pole
        gfx.drawLine(222, 24, 222, 40)
        ditherBlack(0.5)
        gfx.fillRect(223, 24, 8, 5)
        black()
        gfx.drawRect(223, 24, 8, 5)
        -- foam: the bow wave and the wake
        white()
        for i = 0, 2 do
            local fx = (f * 3 + i * 5) % 14
            gfx.fillRect(fx + 2, WATERLINE - 2 + (i % 2), 4, 2)
            gfx.fillRect(W - 6 - fx, WATERLINE - 2 + ((i + 1) % 2), 4, 2)
        end
    gfx.popContext()
    return img
end

local frames = nil
local function hullImages()
    if not frames then
        frames = {}
        for f = 1, 4 do frames[f] = hullFrame(f) end
    end
    return frames
end

-- ---------------------------------------------------------------- parts
-- each drawn at its size, facing left; state "ok", "warn" or "dead"

local function drawTubes(w, h, state)
    if state == "dead" then
        black()
        gfx.fillPolygon(0, 0, w, 0, w - 5, h - 3, 12, h - 6, 4, h)
        white()
        gfx.drawLine(6, 4, 12, 8)
        gfx.drawLine(15, 3, 19, 7)
        return
    end
    local warn = state == "warn"
    gfx.setColor(warn and gfx.kColorBlack or gfx.kColorWhite)
    gfx.fillRoundRect(0, 0, w, h, 4)
    black()
    gfx.drawRoundRect(0, 0, w, h, 4)
    gfx.drawLine(12, 2, 12, h - 3)                    -- the doors' seam
    for i = 0, 1 do
        gfx.setColor(warn and gfx.kColorWhite or gfx.kColorBlack)
        gfx.fillCircleAtPoint(6, 4 + i * 6, 2.5)      -- the tubes' mouths
    end
    gfx.setColor(warn and gfx.kColorWhite or gfx.kColorBlack)
    for x = 16, w - 4, 4 do gfx.drawPixel(x, 3) end   -- rivets
end

local function drawSonar(w, h, state)
    if state == "dead" then
        black()
        gfx.fillPolygon(0, 0, w, 0, w - 4, 6, w / 2, h - 4, 4, 5)
        white()
        gfx.drawLine(6, 2, w / 2, 8)
        return
    end
    local warn = state == "warn"
    gfx.setColor(warn and gfx.kColorBlack or gfx.kColorWhite)
    gfx.fillEllipseInRect(0, -h + 1, w, 2 * h - 2)
    black()
    gfx.drawEllipseInRect(0, -h + 1, w, 2 * h - 2)
    gfx.setColor(warn and gfx.kColorWhite or gfx.kColorBlack)
    -- the transducer, and the ping going out
    gfx.fillRect(w / 2 - 2, 2, 4, 3)
    if warn then
        gfx.drawArc(w / 2, 3, 6, 120, 240)
        gfx.drawArc(w / 2, 3, 9, 130, 230)
    else
        gfx.drawLine(4, 3, w - 5, 3)
    end
end

local function drawScrews(w, h, state)
    black()
    local cx, cy = w - 13, 11
    if state == "dead" then
        gfx.setLineWidth(2)
        gfx.drawLine(0, 2, cx - 4, cy + 6)            -- the shaft, bent
        gfx.setLineWidth(1)
        gfx.fillEllipseInRect(cx - 2, cy, 5, 8)       -- one blade left
        gfx.fillRect(w - 6, 0, 5, h - 8)              -- the rudder, hanging
        return
    end
    gfx.setLineWidth(2)
    gfx.drawLine(0, 2, cx, cy)                        -- the shaft
    gfx.setLineWidth(1)
    gfx.fillRect(w - 6, 0, 5, h - 4)                  -- the rudder
    local warn = state == "warn"
    for _, dy in ipairs({-9, 1}) do
        gfx.setColor(warn and gfx.kColorWhite or gfx.kColorBlack)
        gfx.fillEllipseInRect(cx - 2, cy + dy, 5, 8)
        black()
        gfx.drawEllipseInRect(cx - 2, cy + dy, 5, 8)
    end
    gfx.fillCircleAtPoint(cx, cy, 2)
    if warn then                                      -- churning
        white()
        gfx.fillCircleAtPoint(cx - 7, cy - 4, 2)
        gfx.fillCircleAtPoint(cx - 6, cy + 6, 1)
        black()
        gfx.drawCircleAtPoint(cx - 7, cy - 4, 2)
    end
end

-- weak points, facing left: all below the waterline (the last is the core)
local PARTS <const> = {
    {name = "tubes", key = "bs_tubes", draw = drawTubes, x = 14, y = 64, w = 26, h = 14,
        health = 90, attack = "torpedoes", every = 140, first = 60},
    {name = "sonar", key = "bs_sonar", draw = drawSonar, x = 52, y = 84, w = 24, h = 14,
        health = 80, attack = "salvo", every = 150, first = 110},
    {name = "screws", key = "bs_screws", draw = drawScrews, x = 194, y = 66, w = 32, h = 22,
        health = 90, attack = "depthcharges", every = 130, first = 170},
    {name = "core", key = "bs_core", draw = Boss.drawCore, x = 112, y = 84, w = 24, h = 14,
        health = 140, attack = "bombs", every = 50, first = 30, shielded = true},
}

-- ------------------------------------------------------------ depth charge

local function chargeImage()
    local img = gfx.image.new(9, 11, gfx.kColorClear)
    gfx.pushContext(img)
        white()
        gfx.fillRoundRect(0, 0, 9, 11, 2)
        black()
        gfx.drawRoundRect(0, 0, 9, 11, 2)
        gfx.fillRect(0, 3, 9, 1)                      -- hoops round the drum
        gfx.fillRect(0, 7, 9, 1)
        gfx.fillRect(3, 4, 3, 3)                      -- the pistol
    gfx.popContext()
    return img
end
local CHARGE <const> = chargeImage()

-- A depth charge rolled off the stern: sinks, wobbling, and goes off at
-- the depth it was set for (where you were), or on the bottom.
class("DepthCharge").extends(gfx.sprite)

function DepthCharge:init(x, y, fuseY, delay)
    DepthCharge.super.init(self, CHARGE)
    self.fuseY = fuseY
    self.delay = delay or 0
    self.age = 0
    self.baseX = x
    self.clearsOnLevelChange = true
    self:setZIndex(Z.WEATHER + 2)
    self:moveTo(x, y)
    self:setVisible(self.delay <= 0)
    self:add()
end

function DepthCharge:update()
    local scale = enemyTimeScale()
    if scale == 0 then return end
    if self.delay > 0 then
        self.delay -= scale
        if self.delay <= 0 then
            self:setVisible(true)
            Effects.splash(self.x, SURFACE_Y)
        end
        return
    end
    self.age += scale
    local y = self.y + 1.1 * scale
    self:moveTo(self.baseX + math.floor(math.sin(self.age / 6) * 2 + 0.5), y)
    if self.age % 10 < scale then Effects.bubble(self.x, self.y - 6, 1) end
    local floorY = Map.floorBelow(self.x, math.min(self.y, DISPLAY_HEIGHT - 1))
    if y >= self.fuseY or (floorY and y + 6 >= floorY) or y > DISPLAY_HEIGHT then self:burst() end
end

function DepthCharge:burst()
    Effects.blast(self.x, self.y, 22)
    for _ = 1, 4 do Effects.bubble(self.x + rand(-10, 10), self.y + rand(-6, 6)) end
    Effects.shake(5, 3)
    Sfx.smallBlast()
    local r = CHARGE_RADIUS
    for _, s in ipairs(gfx.sprite.querySpritesInRect(self.x - r, self.y - r, r * 2, r * 2)) do
        if s.tag == "player" then (s --[[@as Player]]):hit({ammo = {source = "Depth charge", damage = CHARGE_DAMAGE}}) end
    end
    self:remove()
end

function DepthCharge:destroy()
    self:remove()
end

-- -------------------------------------------------------------- attacks

-- world position of a point on the hull given facing left
local function onHull(boss, x, y)
    return boss.x + (boss.facingLeft and x or W - x), boss.y + y
end

local function fire(boss, part, cx, cy)
    local attack = part.def.attack
    local px, py = boss.playerX, boss.playerY
    if attack == "torpedoes" then
        local dir = px < cx and -1 or 1
        Torpedo(cx + dir * 8, cy - 2, dir)
        Torpedo(cx + dir * 8, cy + 6, dir)
    elseif attack == "salvo" then
        -- the big guns fire; the shells plunge in around you
        for _, m in ipairs(MUZZLES) do
            local mx, my = onHull(boss, m[1], m[2])
            Effects.blast(mx, my, 10)
        end
        Effects.shake(10, 4)
        Sfx.explosion()
        for i = -1, 1 do
            local x = px + i * SHELL_SPREAD + Rngs.tactics:random(-8, 8)
            Effects.splash(x, SURFACE_Y)
            Bomb(x, SURFACE_Y + 2, 0, 1.5)
        end
    elseif attack == "depthcharges" then
        local fuseY = math.max(py - 14, SURFACE_Y + 30)
        local back = boss.facingLeft and 1 or -1     -- off the stern
        for i = 0, 2 do
            DepthCharge(cx + back * (4 + i * 8), SURFACE_Y + 4, fuseY, i * 10)
        end
    end
end

-- funnel smoke
local function update(boss)
    if boss.phase ~= "crash" and boss.frame % 9 == 0 then
        local fx, fy = onHull(boss, FUNNEL[1], FUNNEL[2])
        Effects.smoke(fx + rand(-2, 2), fy, 2, 5)
    end
end

BossDesigns.battleship = {
    w = W, h = H, hull = {8, 20, 216, WATERLINE - 20}, parts = PARTS, images = hullImages,
    hoverY = SURFACE_Y - WATERLINE, rageY = SURFACE_Y - WATERLINE, surface = true,
    crashGravity = 0.03, sinkY = 130, underwater = true, wreck = false,
    exposed = "MAGAZINE EXPOSED!", fire = fire, update = update,
}
