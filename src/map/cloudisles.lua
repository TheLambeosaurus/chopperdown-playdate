-- Cloud Isles' clouds, wind and birds: clouds you jump up through and
-- stand on (some drift, carrying you along), gusts of wind that shove you
-- sideways (a windsock shows which way, streaks blow across the screen),
-- a cloud that catches you when you fall off the bottom of the world, and
-- geese flying over in a V.

import 'effects'

local gfx <const> = playdate.graphics
local rand <const>, floor <const>, abs <const>, sin <const> = math.random, math.floor, math.abs, math.sin

-- ---------------------------------------------------------------- cloud

local function cloudImage(w)
    local h = 16
    local img = gfx.image.new(w, h, gfx.kColorClear)
    gfx.pushContext(img)
        local puffs = {}
        for x = 0, w - 12, 10 do puffs[#puffs + 1] = {x, (x // 10) % 2 == 0 and 2 or 0, 14, 12} end
        gfx.setColor(gfx.kColorBlack)
        for _, p in ipairs(puffs) do gfx.fillEllipseInRect(p[1], p[2], p[3], p[4]) end
        gfx.fillRoundRect(0, 6, w, 9, 4)
        gfx.setColor(gfx.kColorWhite)
        for _, p in ipairs(puffs) do gfx.fillEllipseInRect(p[1] + 1, p[2] + 1, p[3] - 2, p[4] - 2) end
        gfx.fillRoundRect(1, 7, w - 2, 7, 3)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.25, gfx.image.kDitherTypeBayer4x4)
        gfx.fillRect(2, 11, w - 4, 3)                      -- shade underneath
    gfx.popContext()
    return img
end

-- A cloud at (x, y), its top at y: stand on it from above, jump up through
-- it. drift: px it drifts either way of x (carrying whoever's on it).
class("Cloud").extends(gfx.sprite)

function Cloud:init(x, y, w, drift)
    Cloud.super.init(self, cloudImage(w or 60))
    self.tag = "cloud"
    self.homeX, self.drift = x, drift or 0
    if self.drift == 0 then self:setUpdatesEnabled(false) end
    self.t = Rngs.hazards:random(0, 600)
    self:setCenter(0.5, 0)
    self:moveTo(x, y)
    self:setCollideRect(0, 2, self.width, 6)
    self:setZIndex(Z.MAP + 2)
    self:add()
end

function Cloud:carrying(p)
    return p.onGround and abs(p.position.x - self.x) < self.width / 2 + 4 and abs(p.position.y - self.y - 2) < 4
end

function Cloud:update()
    if self.drift == 0 then return end
    self.t += 1
    local x = self.homeX + floor(sin(self.t / 90) * self.drift + 0.5)
    local dx = x - self.x
    if dx ~= 0 then
        local p = Player.current
        if p and not p.vehicle and self:carrying(p) then
            p.position.x += dx
            p:moveTo(p.position.x, p.position.y)
        end
        self:moveTo(x, self.y)
    end
end

-- ---------------------------------------------------------------- wind

local CALM_MIN <const>, CALM_MAX <const> = 30 * 4, 30 * 7
local GUST_FRAMES <const> = 30 * 2
local GUST_PUSH <const> = 22             -- px/s added to the player's speed each frame
local GUST_MAX <const> = 150             -- ...up to this fast, sideways

-- Streaks of wind blowing across the screen while it gusts.
class("WindStreaks").extends(gfx.sprite)

function WindStreaks:init()
    WindStreaks.super.init(self)
    self.lines = {}
    for i = 1, 14 do
        self.lines[i] = {x = rand(0, DISPLAY_WIDTH), y = rand(10, DISPLAY_HEIGHT - 40), len = rand(14, 34)}
    end
    self.dir = 1
    self:setIgnoresDrawOffset(true)
    self:setCenter(0, 0)
    self:setSize(DISPLAY_WIDTH, DISPLAY_HEIGHT - 20)
    self:moveTo(0, 0)
    self:setZIndex(Z.WEATHER)
    self:setVisible(false)
    self:add()
end

function WindStreaks:update()
    if not self:isVisible() then return end
    for _, l in ipairs(self.lines) do
        l.x += self.dir * 9
        if l.x > DISPLAY_WIDTH + 40 then l.x, l.y = -40, rand(10, DISPLAY_HEIGHT - 40) end
        if l.x < -40 then l.x, l.y = DISPLAY_WIDTH + 40, rand(10, DISPLAY_HEIGHT - 40) end
    end
    self:markDirty()
end

function WindStreaks:draw()
    gfx.setColor(gfx.kColorXOR)
    for _, l in ipairs(self.lines) do
        gfx.drawLine(l.x, l.y, l.x + l.len, l.y)
        gfx.drawLine(l.x + l.len // 3, l.y + 3, l.x + l.len, l.y + 3)
    end
    gfx.setColor(gfx.kColorBlack)
end

-- A windsock on a pole at x: droops when it's calm, streams out in a gust.
class("Windsock").extends(gfx.sprite)

function Windsock:init(x, groundY, wind)
    Windsock.super.init(self)
    self.wind = wind
    self:setSize(40, 34)
    self:setCenter(0.5, 1)
    self:moveTo(x, groundY)
    self:setZIndex(Z.MAP + 1)
    self:add()
end

function Windsock:update()
    self:markDirty()
end

function Windsock:draw()
    local cx = 20
    gfx.setColor(gfx.kColorBlack)
    gfx.drawLine(cx, 4, cx, 34)                            -- the pole
    local wind = self.wind
    local dir = wind.dir
    if wind:gusting() then
        -- streaming out, flapping
        local flap = floor(wind.t / 3) % 2
        for i = 0, 3 do
            local x1 = cx + dir * i * 4
            local fill = i % 2 == 0
            gfx.setColor(fill and gfx.kColorBlack or gfx.kColorWhite)
            gfx.fillRect(math.min(x1, x1 + dir * 4), 4 + flap * (i % 2), 4, 6 - i)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawRect(math.min(x1, x1 + dir * 4), 4 + flap * (i % 2), 4, 6 - i)
        end
    else
        -- drooping
        gfx.fillRect(cx, 4, 3, 5)
        gfx.drawLine(cx + 2, 9, cx + 3, 18)
        gfx.drawLine(cx, 9, cx + 1, 18)
        gfx.drawLine(cx + 1, 18, cx + 3, 18)
    end
end

-- The wind over the isles: calm a while, then a gust one way or the other
-- that shoves you sideways (on the ground or in the air).
class("Wind").extends(gfx.sprite)

function Wind:init()
    Wind.super.init(self)
    self.dir = 1
    self.t = 0
    self.calmLeft = Rngs.hazards:random(CALM_MIN, CALM_MAX)
    self.gustLeft = 0
    self.streaks = WindStreaks()
    self:setSize(1, 1)
    self:setVisible(false)
    self:add()
end

function Wind:gusting()
    return self.gustLeft > 0
end

function Wind:gust(dir)
    self.dir = dir or (Rngs.hazards:random(2) == 1 and 1 or -1)
    self.gustLeft = GUST_FRAMES
    self.streaks.dir = self.dir
    self.streaks:setVisible(true)
end

function Wind:update()
    self.t += 1
    if self.gustLeft > 0 then
        self.gustLeft -= 1
        local p = Player.current
        if p and not p.vehicle then
            if self.dir * p.vx < GUST_MAX then p.vx += self.dir * GUST_PUSH end
        end
        if self.gustLeft == 0 then
            self.streaks:setVisible(false)
            self.calmLeft = Rngs.hazards:random(CALM_MIN, CALM_MAX)
        end
    else
        self.calmLeft -= 1
        if self.calmLeft <= 0 then self:gust() end
    end
end

function Wind:remove()
    self.streaks:remove()
    Wind.super.remove(self)
end

-- ---------------------------------------------------------------- rescue

local FALL_DAMAGE <const> = 10

-- Falling off the bottom of the isles: a cloud catches you and puts you
-- back where you last stood, a little the worse for it.
class("SkyRescue").extends(gfx.sprite)

function SkyRescue:init()
    SkyRescue.super.init(self)
    self.safeX, self.safeY = PLAYER_START_X, PLAYER_START_Y
    self:setSize(1, 1)
    self:setVisible(false)
    self:add()
end

function SkyRescue:update()
    local p = Player.current
    if not p or p.vehicle then return end
    if p.onGround then
        self.safeX, self.safeY = p.position.x, p.position.y
    elseif p.position.y > DISPLAY_HEIGHT + 40 then
        p.position.x, p.position.y = self.safeX, self.safeY - 30
        p.vx, p.vy = 0, 0
        p:moveTo(p.position.x, p.position.y)
        p:hit({ammo = {source = "Fall", damage = FALL_DAMAGE}})
        for _ = 1, 5 do Effects.smoke(p.position.x + rand(-16, 16), p.position.y, 4, 3) end
        Popup(p.position.x, p.position.y - 50, {"CAUGHT BY", "A CLOUD!"})
    end
end

-- ---------------------------------------------------------------- geese

local function gooseImages()
    local imgs = {}
    for frame = 1, 2 do
        local img = gfx.image.new(14, 8, gfx.kColorClear)
        gfx.pushContext(img)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawLine(0, 4, 10, 4)                      -- body and neck
            gfx.drawLine(10, 4, 13, 3)
            gfx.fillRect(3, 3, 5, 3)
            if frame == 1 then gfx.drawLine(5, 3, 3, 0) else gfx.drawLine(5, 5, 3, 8) end
        gfx.popContext()
        imgs[frame] = img
    end
    return imgs
end
local GOOSE_IMAGES <const> = gooseImages()

-- A V of geese flying across now and then, high up.
class("Geese").extends(gfx.sprite)

function Geese:init()
    Geese.super.init(self)
    self.waitLeft = rand(30 * 3, 30 * 8)
    self.flying = false
    self:setSize(80, 40)
    self:setZIndex(Z.MAP - 1)
    self:setVisible(false)
    self:add()
end

function Geese:update()
    if not self.flying then
        self.waitLeft -= 1
        if self.waitLeft <= 0 then
            self.flying = true
            self.dir = rand(2) == 1 and 1 or -1
            local camX = -gfx.getDrawOffset()
            self:moveTo(self.dir > 0 and camX - 50 or camX + DISPLAY_WIDTH + 50, rand(30, 70))
            self:setVisible(true)
        end
        return
    end
    self:moveBy(self.dir * 1.6, 0)
    self:markDirty()
    local camX = -gfx.getDrawOffset()
    if self.x < camX - 120 or self.x > camX + DISPLAY_WIDTH + 120 then
        self.flying = false
        self.waitLeft = rand(30 * 8, 30 * 16)
        self:setVisible(false)
    end
end

function Geese:draw()
    local frame = floor(playdate.getCurrentTimeMilliseconds() / 200) % 2 + 1
    local flip = self.dir < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped
    -- a V: the leader out front, the rest trailing back either side
    for i = 0, 4 do
        local back = math.ceil(i / 2) * 12
        local side = (i % 2 == 0 and 1 or -1) * math.ceil(i / 2) * 7
        local x = self.dir > 0 and 60 - back or 6 + back
        GOOSE_IMAGES[(frame + i) % 2 + 1]:draw(x, 16 + side, flip)
    end
end
