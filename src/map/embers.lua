-- Ember Crags' hazards and critters: lava pits that burn you and bounce you
-- out, heat vents whose hot air lifts you, ravens on the dead trees that
-- take off when you come near, and salamanders on the rocks.

import 'effects'

local gfx <const> = playdate.graphics
local rand <const>, floor <const>, abs <const> = math.random, math.floor, math.abs

-- ---------------------------------------------------------------- lava

local LAVA_DAMAGE <const> = 10
local LAVA_BOUNCE <const> = 420        -- px/s up, out of the lava
local LAVA_COOLDOWN <const> = 20       -- frames between burns

-- A lava pit from x1 to x2, its surface at y: spits sparks, and burns
-- whoever lands in it, bouncing them back up.
class("LavaPit").extends(gfx.sprite)

function LavaPit:init(x1, x2, y)
    LavaPit.super.init(self)
    self.x1, self.x2, self.surface = x1, x2, y
    self.cooldown = 0
    self.sparkLeft = rand(5, 20)
    self:moveTo((x1 + x2) / 2, y)
    self:setSize(1, 1)
    self:setVisible(false)
    self:add()
end

function LavaPit:contains(x)
    return x > self.x1 and x < self.x2
end

function LavaPit:update()
    self.sparkLeft -= 1
    if self.sparkLeft <= 0 then
        self.sparkLeft = rand(20, 50)   -- (each spark is a smoke sprite: kept few)
        Effects.smoke(rand(self.x1 + 4, self.x2 - 4), self.surface - 2, 2, 4)
    end
    if self.cooldown > 0 then
        self.cooldown -= 1
        return
    end
    local p = Player.current
    if p and not p.vehicle and self:contains(p.position.x) and p.position.y >= self.surface - 4 and p.vy >= 0 then
        p:hit({ammo = {source = "Lava", damage = LAVA_DAMAGE}})
        p.vy = -LAVA_BOUNCE
        p.onGround = false
        self.cooldown = LAVA_COOLDOWN
        Effects.smoke(p.position.x, self.surface - 4, 4, 6)
        Popup(p.position.x, p.position.y - 82, {"LAVA!"})
    end
end

-- ---------------------------------------------------------------- vent

local VENT_REST <const>, VENT_BLOW <const> = 75, 40   -- frames resting, then blowing
local VENT_REACH <const> = 110          -- px above the vent the hot air lifts you
local VENT_HALF_W <const> = 14
local VENT_LIFT <const> = 140           -- px/s per frame upward while in the draught (gravity's 84)
local VENT_MAX_UP <const> = 330         -- ...to at most this

local function ventImage()
    local img = gfx.image.new(20, 6, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillEllipseInRect(0, 0, 20, 6)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(5, 2, 10, 2)   -- the glow down the crack
    gfx.popContext()
    return img
end
local VENT_IMAGE <const> = ventImage()

-- A crack in the rock that puffs hot air: stand over it while it blows and
-- it carries you up, like an updraft you can ride.
class("HeatVent").extends(gfx.sprite)

function HeatVent:init(x, groundY)
    HeatVent.super.init(self, VENT_IMAGE)
    self:setCenter(0.5, 1)
    self:moveTo(x, groundY + 2)
    self:setZIndex(Z.MAP + 1)
    self.t = Rngs.hazards:random(0, VENT_REST)
    self:add()
end

function HeatVent:blowing()
    return self.t >= VENT_REST
end

function HeatVent:update()
    local rider = Player.current
    if rider and rider.liftX == self.x and (rider.steamUntil or -1) >= RunClock.frame then
        if self.t % 4 == 0 then
            for i=1,4 do Effects.smoke(self.x + i%2*8-4,self.y-i*22,3,4) end
        end
        if not rider.vehicle and abs(rider.x-self.x) < 30 and rider.y > self.y-135
            and playdate.buttonIsPressed(playdate.kButtonA) then
            rider.tookSteam = true
            rider.vy, rider.onGround, rider.steamUntil = -420, false, nil
            Music.cue(880)
        end
    end
    self.t += 1
    if self.t >= VENT_REST + VENT_BLOW then self.t = 0 end
    if not self:blowing() then
        if self.t > VENT_REST - 20 and self.t % 4 == 0 then
            Effects.impact(self.x + rand(-5, 5), self.y - 5 - (self.t - VENT_REST + 20))
        elseif self.t % 40 == 0 then Effects.smoke(self.x + rand(-3, 3), self.y - 4, 2, 2) end   -- a wisp
        return
    end
    if self.t % 6 == 0 then Effects.smoke(self.x + rand(-6, 6), self.y - 6 - rand(0, 30), 4, 6) end   -- (fewer, bigger puffs)
    local p = Player.current
    if p and not p.vehicle and abs(p.position.x - self.x) < VENT_HALF_W
        and p.position.y <= self.y + 2 and p.position.y > self.y - VENT_REACH then
        p.liftUntil, p.liftX = RunClock.frame + 6, self.x
        p.vy = math.max(p.vy - VENT_LIFT, -VENT_MAX_UP)
        p.onGround = false
    end
end

-- ---------------------------------------------------------------- raven

local function ravenImages()
    local imgs = {}
    for frame = 1, 3 do   -- 1 sitting, 2-3 flapping
        local img = gfx.image.new(16, 12, gfx.kColorClear)
        gfx.pushContext(img)
            gfx.setColor(gfx.kColorBlack)
            if frame == 1 then
                gfx.fillEllipseInRect(3, 4, 9, 6)             -- body
                gfx.fillCircleAtPoint(12, 4, 3)               -- head
                gfx.fillTriangle(14, 3, 16, 5, 14, 5)         -- beak
                gfx.fillTriangle(3, 6, 0, 9, 4, 9)            -- tail
                gfx.drawLine(7, 10, 7, 11)                    -- legs
                gfx.drawLine(9, 10, 9, 11)
            else
                gfx.fillEllipseInRect(4, 5, 9, 4)
                gfx.fillCircleAtPoint(13, 6, 2)
                gfx.fillTriangle(15, 5, 16, 7, 14, 7)
                if frame == 2 then
                    gfx.fillTriangle(6, 6, 11, 6, 4, 0)        -- wings up
                else
                    gfx.fillTriangle(6, 7, 11, 7, 5, 12)       -- wings down
                end
            end
            gfx.setColor(gfx.kColorWhite)
            gfx.drawPixel(frame == 1 and 12 or 13, frame == 1 and 3 or 5)   -- eye
        gfx.popContext()
        imgs[frame] = img
    end
    return imgs
end
local RAVEN_IMAGES <const> = ravenImages()
local SCARE_DIST <const> = 70

-- A raven on a perch: it takes off, cawing, when you come near, and comes
-- back to a perch a while later.
class("Raven").extends(gfx.sprite)

function Raven:init(perches)
    Raven.super.init(self, RAVEN_IMAGES[1])
    self.perches = perches
    self:setCenter(0.5, 1)
    self:setZIndex(Z.MAP + 1)
    self:perch()
    self:add()
end

function Raven:perch()
    local p = self.perches[rand(#self.perches)]
    self.state, self.frame = "sitting", 0
    self:setImage(RAVEN_IMAGES[1], rand(2) == 1 and gfx.kImageFlippedX or gfx.kImageUnflipped)
    self:moveTo(p[1], p[2])
end

function Raven:update()
    self.frame += 1
    if self.state == "sitting" then
        local p = Player.current
        if p and abs(p.position.x - self.x) < SCARE_DIST and abs(p.position.y - self.y) < SCARE_DIST * 1.5 then
            self.state, self.frame = "flying", 0
            self.dir = p.position.x < self.x and 1 or -1
            if rand(3) == 1 then Popup(self.x, self.y - 14, {"CAW!"}) end
        end
    elseif self.state == "flying" then
        self:setImage(RAVEN_IMAGES[2 + floor(self.frame / 4) % 2], self.dir < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
        self:moveBy(self.dir * 2.5, -1.4)
        if self.y < -20 then self.state, self.frame = "gone", 0 end
    elseif self.frame > 30 * 8 then
        self:perch()   -- back again, somewhere else
    end
end

-- ---------------------------------------------------------------- salamander

local function salamanderImages()
    local imgs = {}
    for frame = 1, 2 do
        local img = gfx.image.new(16, 6, gfx.kColorClear)
        gfx.pushContext(img)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillEllipseInRect(3, 1, 9, 4)
            gfx.fillEllipseInRect(11, 0, 5, 4)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawEllipseInRect(3, 1, 9, 4)
            gfx.drawEllipseInRect(11, 0, 5, 4)
            gfx.drawLine(0, 3 + frame % 2, 3, 3)               -- tail, swishing
            local s = frame == 1 and 1 or -1
            gfx.drawLine(5 + s, 5, 4, 5)                       -- legs
            gfx.drawLine(10 - s, 5, 11, 5)
            gfx.drawPixel(6, 2)                                -- spots
            gfx.drawPixel(9, 3)
            gfx.drawPixel(14, 1)
        gfx.popContext()
        imgs[frame] = img
    end
    return imgs
end
local SALAMANDER_IMAGES <const> = salamanderImages()

-- A salamander pottering along the rocks between x1 and x2.
class("Salamander").extends(gfx.sprite)

function Salamander:init(x1, x2, map)
    Salamander.super.init(self, SALAMANDER_IMAGES[1])
    self.x1, self.x2, self.map = x1, x2, map
    self.dir = rand(2) == 1 and 1 or -1
    self.frame = 0
    self.pause = 0
    self:setCenter(0.5, 1)
    self:setZIndex(Z.MAP + 1)
    local x = rand(x1, x2)
    self:moveTo(x, map:groundY(x))
    self:add()
end

function Salamander:update()
    self.frame += 1
    if self.pause > 0 then
        self.pause -= 1
        return
    end
    local x = self.x + self.dir * 0.5
    if x < self.x1 or x > self.x2 or rand(200) == 1 then
        self.dir = -self.dir
        self.pause = rand(20, 60)
        return
    end
    self:moveTo(x, self.map:groundY(x))
    local pose = floor(self.frame / 8) % 2 + 1
    if self.shownPose ~= pose or self.shownDir ~= self.dir then
        self.shownPose, self.shownDir = pose, self.dir
        self:setImage(SALAMANDER_IMAGES[pose], self.dir < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
    end
end
