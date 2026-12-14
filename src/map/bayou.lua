-- The Bayou's water and critters: murky pools that slow you to a wade, lily
-- pads that hold you up only for a moment, swamp gas bubbling up that you
-- can shoot to blow up whatever's near it, alligators that lie still as
-- logs then snap, a heron that flaps off when you come close, dragonflies
-- darting about, and frogs that plop into the water.

import 'effects'

local gfx <const> = playdate.graphics
local rand <const>, floor <const>, abs <const>, sin <const> = math.random, math.floor, math.abs, math.sin

-- ---------------------------------------------------------------- water

-- A murky pool between x1 and x2, its surface at surfaceY, down to floorY:
-- drawn over the legs of whoever wades through it (Player:footing slows
-- them, see Map:wadeAt).
class("MurkyWater").extends(gfx.sprite)

function MurkyWater:init(x1, x2, surfaceY, floorY)
    MurkyWater.super.init(self)
    self.x1, self.x2, self.surface = x1, x2, surfaceY
    local w, h = x2 - x1, floorY - surfaceY + 2
    local img = gfx.image.new(w, h, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.45, gfx.image.kDitherTypeBayer4x4)
        gfx.fillRect(0, 2, w, h - 2)
        gfx.setColor(gfx.kColorBlack)
        for x = 0, w - 1 do gfx.drawPixel(x, 1 + floor(sin(x / 4) + 0.5)) end   -- the surface, rippling
        gfx.setColor(gfx.kColorWhite)
        for x = 6, w - 8, 17 do gfx.drawLine(x, 4, x + 4, 4) end              -- glints
    gfx.popContext()
    self:setImage(img)
    self:setCenter(0, 0)
    self:moveTo(x1, surfaceY - 1)
    self:setUpdatesEnabled(false)
    self:setZIndex(Z.PLAYER + 1)   -- in front of the player's legs
    self:add()
end

function MurkyWater:contains(x)
    return x > self.x1 + 2 and x < self.x2 - 2
end

-- ---------------------------------------------------------------- lily pad

local PAD_W <const> = 24
local PAD_HOLD <const> = 36           -- frames it holds you before it starts to sink
local PAD_SINK <const> = 16           -- px it sinks
local PAD_BACK <const> = 30 * 3       -- frames under before it floats back up

local function padImage()
    local img = gfx.image.new(PAD_W, 6, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(0, 0, PAD_W, 6)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.3, gfx.image.kDitherTypeBayer4x4)
        gfx.fillEllipseInRect(0, 0, PAD_W, 6)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawEllipseInRect(0, 0, PAD_W, 6)
        gfx.fillTriangle(PAD_W // 2, 3, PAD_W // 2 + 5, 0, PAD_W // 2 + 8, 0)   -- the notch
        gfx.drawLine(4, 3, PAD_W // 2, 3)                                      -- a vein
    gfx.popContext()
    return img
end
local PAD_IMAGE <const> = padImage()

-- A lily pad floating at (x, y): you can stand on it, but not for long.
class("LilyPad").extends(gfx.sprite)

function LilyPad:init(x, y)
    LilyPad.super.init(self, PAD_IMAGE)
    self.tag = "wall"
    self.homeY = y
    self.state, self.t = "floating", 0
    self:setCenter(0.5, 0)
    self:moveTo(x, y)
    self:setCollideRect(0, 0, PAD_W, 4)
    self:setZIndex(Z.MAP + 1)
    self:add()
end

-- someone standing on it?
function LilyPad:stoodOn()
    local p = Player.current
    return p and p.onGround and abs(p.position.x - self.x) < PAD_W / 2 + 2 and abs(p.position.y - self.y) < 3
end

function LilyPad:update()
    if self.state == "floating" then
        if self:stoodOn() then
            self.t += 1
            if self.t >= PAD_HOLD then self.state, self.t = "sinking", 0 end
        else
            self.t = math.max(0, self.t - 1)
        end
        -- bobbing under you, more as it gives
        local dip = self.t > 0 and floor(self.t / 12) or 0
        if self.y ~= self.homeY + dip then self:moveTo(self.x, self.homeY + dip) end
    elseif self.state == "sinking" then
        self.t += 1
        self:moveTo(self.x, self.y + 1)
        if self.t % 4 == 0 then Effects.bubble(self.x + rand(-8, 8), self.y + 2, 1) end
        if self.t >= PAD_SINK then
            self.state, self.t = "under", 0
            self:clearCollideRect()
            self:setVisible(false)
        end
    else
        self.t += 1
        if self.t >= PAD_BACK then
            self.state, self.t = "floating", 0
            self:moveTo(self.x, self.homeY)
            self:setCollideRect(0, 0, PAD_W, 4)
            self:setVisible(true)
        end
    end
end

-- ---------------------------------------------------------------- swamp gas

local GAS_REST_MIN <const>, GAS_REST_MAX <const> = 60, 150
local GAS_GROW <const> = 45           -- frames a bubble swells on the surface
local GAS_HOLD <const> = 50           -- ...then sits there, fat, before it bursts on its own
local GAS_R <const> = 9
local GAS_RADIUS <const> = 56         -- shot: blows up everything this close
local GAS_DAMAGE <const> = 40
local GAS_PLAYER_DAMAGE <const> = 6

-- Swamp gas bubbling up out of a pool at x: a bubble swells on the surface
-- and bursts. Shoot a fat one and it goes up in a fireball, hurting any
-- helicopter, soldier or jeep near it (and you, if you're close).
class("SwampGas").extends(gfx.sprite)

function SwampGas:init(x, surfaceY)
    SwampGas.super.init(self)
    self.tag = "prop"
    self.baseX, self.surface = x, surfaceY
    self.state, self.t = "rest", Rngs.hazards:random(GAS_REST_MIN, GAS_REST_MAX)
    self:setSize(GAS_R * 2 + 4, GAS_R * 2 + 4)
    self:setCenter(0.5, 1)
    self:moveTo(x, surfaceY + 3)
    self:setZIndex(Z.PLAYER + 2)
    self:setVisible(false)
    self:add()
end

function SwampGas:update()
    if self.state == "rest" then
        self.t -= 1
        if self.t <= 0 then
            self.state, self.t = "grow", 0
            self:setVisible(true)
            self:setCollideRect(2, 2, GAS_R * 2, GAS_R * 2)
        end
        return
    end
    self.t += 1
    if self.state == "grow" and self.t >= GAS_GROW then
        self.state, self.t = "fat", 0
    elseif self.state == "fat" and self.t >= GAS_HOLD then
        self:pop()
        return
    end
    self:markDirty()
end

function SwampGas:draw()
    local r = self.state == "grow" and floor(2 + self.t / GAS_GROW * (GAS_R - 2)) or GAS_R
    local cx, cy = GAS_R + 2, GAS_R * 2 + 2 - r
    gfx.setColor(gfx.kColorWhite)
    gfx.fillCircleAtPoint(cx, cy, r)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.15, gfx.image.kDitherTypeBayer4x4)
    gfx.fillCircleAtPoint(cx, cy, r)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawCircleAtPoint(cx, cy, r)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(cx - r // 2, cy - r // 2, 2, 2)   -- a glint
end

-- bursts on its own: a harmless plop
function SwampGas:pop()
    Effects.smoke(self.x, self.y - GAS_R, 4, 4)
    self:rest()
end

function SwampGas:rest()
    self.state, self.t = "rest", Rngs.hazards:random(GAS_REST_MIN, GAS_REST_MAX)
    self:setVisible(false)
    self:clearCollideRect()
end

-- shot (Bullet calls this for "prop" sprites): a fat one blows up
function SwampGas:hit()
    if self.state == "rest" then return false end
    local x, y = self.x, self.y - GAS_R
    if self.state == "fat" then
        Effects.blast(x, y, 26)
        Sfx.explosion()
        Effects.shake(6, 3)
        local shot = {ammo = {damage = GAS_DAMAGE, kind = "gas", isPlayerShooting = true}, lit = true}
        for _, s in ipairs(gfx.sprite.getAllSprites()) do
            local tag = s.tag
            local bx, by, bw, bh = s:getBounds()
            if (tag == "helicopter" or tag == "soldier" or tag == "jeep" or tag == "gunner")
                and abs(bx + bw / 2 - x) < GAS_RADIUS + bw / 2 and abs(by + bh / 2 - y) < GAS_RADIUS * 1.5 + bh / 2 then
                local target = s --[[@as any]]
                target:hit(shot)
            end
        end
        local p = Player.current
        if p and abs(p.position.x - x) < 30 and abs(p.position.y - 15 - y) < 30 then
            p:hit({ammo = {source = "Swamp gas", damage = GAS_PLAYER_DAMAGE}})
        end
    else
        Effects.smoke(x, y, 4, 4)
    end
    self:rest()
    return true
end

-- ---------------------------------------------------------------- alligator

local GATOR_W <const>, GATOR_H <const> = 44, 12
local GATOR_REACH <const> = 34
local GATOR_WARN <const> = 18         -- frames from opening up to the snap
local GATOR_DAMAGE <const> = 12
local GATOR_REST <const> = 75

local function gatorImage(open)
    local img = gfx.image.new(GATOR_W, GATOR_H, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.6, gfx.image.kDitherTypeBayer4x4)
        gfx.fillEllipseInRect(0, 6, 34, 6)             -- the back, just showing, like a log
        gfx.setColor(gfx.kColorBlack)
        gfx.drawEllipseInRect(0, 6, 34, 6)
        for x = 6, 26, 5 do gfx.drawLine(x, 6, x + 1, 5) end   -- ridges
        if open then
            -- jaws wide: the top one up, teeth
            gfx.setColor(gfx.kColorWhite)
            gfx.fillPolygon(30, 8, 43, 0, 43, 3, 33, 9)
            gfx.fillPolygon(30, 9, 43, 10, 43, 12, 31, 11)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawPolygon(30, 8, 43, 0, 43, 3, 33, 9)
            gfx.drawPolygon(30, 9, 43, 10, 43, 12, 31, 11)
            for x = 34, 42, 3 do gfx.drawPixel(x, 4 - (x - 34) // 3) end
        else
            gfx.fillRect(30, 8, 13, 3)                  -- the snout, shut
        end
        -- the eyes, up out of the water
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(29, 5, 2)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawCircleAtPoint(29, 5, 2)
        gfx.drawPixel(30, 5)
    gfx.popContext()
    return img
end
local GATOR_IMAGES <const> = {gatorImage(false), gatorImage(true)}

-- An alligator lying in a pool (x1..x2) like a log. Wade close and it
-- opens up, then snaps.
class("Gator").extends(gfx.sprite)

function Gator:init(pool)
    Gator.super.init(self, GATOR_IMAGES[1])
    self.pool = pool
    self.state, self.t = "lurk", 0
    self.dir = 1
    self:setCenter(0.5, 1)
    self:moveTo(Rngs.hazards:random(pool.x1 + 24, pool.x2 - 24), pool.surface + 5)
    self:setZIndex(Z.PLAYER + 2)
    self:add()
end

function Gator:update()
    local p = Player.current
    if self.state == "lurk" then
        -- drifts slowly along the pool
        if Rngs.hazards:random(90) == 1 then self.dir = -self.dir end
        local x = self.x + self.dir * 0.15
        if x < self.pool.x1 + 24 or x > self.pool.x2 - 24 then self.dir = -self.dir else self:moveTo(x, self.y) end
        if p and not p.vehicle and self.pool:contains(p.position.x) and abs(p.position.x - self.x) < GATOR_REACH + 20 then
            self:setZIndex(Z.WEATHER + 1)
            self.state, self.t = "open", 0
            self.dir = p.position.x < self.x and -1 or 1
            self:setImage(GATOR_IMAGES[2], self.dir < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
        end
    elseif self.state == "open" then
        self.t += 1
        if self.t >= GATOR_WARN then
            self:setImage(GATOR_IMAGES[1], self.dir < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
            Effects.splash(self.x + self.dir * 18, self.y)
            if p and abs(p.position.x - (self.x + self.dir * 16)) < GATOR_REACH and abs(p.position.y - self.y) < 24 then
                p:hit({ammo = {source = "Alligator", damage = GATOR_DAMAGE}})
                Popup(p.position.x, p.position.y - 40, {"SNAP!"})
            end
            self:setZIndex(Z.PLAYER + 2)
            self.state, self.t = "rest", 0
        end
    else
        self.t += 1
        if self.t >= GATOR_REST then self.state = "lurk" end
    end
end

-- ---------------------------------------------------------------- heron

local function heronImages()
    local imgs = {}
    for frame = 1, 3 do   -- 1 standing on one leg, 2-3 flapping
        local img = gfx.image.new(26, 30, gfx.kColorClear)
        gfx.pushContext(img)
            local function white(fn, ...)
                gfx.setColor(gfx.kColorWhite)
                fn(...)
            end
            if frame == 1 then
                white(gfx.fillEllipseInRect, 6, 10, 12, 8)          -- body
                gfx.setColor(gfx.kColorBlack)
                gfx.drawEllipseInRect(6, 10, 12, 8)
                gfx.drawLine(16, 11, 18, 3)                          -- s-necked
                gfx.drawLine(18, 3, 16, 1)
                gfx.fillCircleAtPoint(17, 2, 2)                      -- head
                gfx.drawLine(18, 2, 25, 4)                           -- dagger beak
                gfx.drawLine(12, 18, 12, 29)                         -- one leg
                gfx.drawLine(12, 29, 15, 29)
                gfx.drawLine(12, 22, 9, 20)                          -- the other tucked up
            else
                white(gfx.fillEllipseInRect, 4, 12, 14, 6)
                gfx.setColor(gfx.kColorBlack)
                gfx.drawEllipseInRect(4, 12, 14, 6)
                gfx.drawLine(16, 13, 21, 11)                         -- neck folded
                gfx.fillCircleAtPoint(21, 11, 2)
                gfx.drawLine(22, 11, 26, 12)
                gfx.drawLine(4, 15, 0, 17)                           -- legs trailing
                local wy = frame == 2 and 2 or 26
                white(gfx.fillTriangle, 7, 14, 14, 14, 9, wy)        -- wing
                gfx.setColor(gfx.kColorBlack)
                gfx.drawTriangle(7, 14, 14, 14, 9, wy)
            end
        gfx.popContext()
        imgs[frame] = img
    end
    return imgs
end
local HERON_IMAGES <const> = heronImages()

-- A heron standing on one leg at the water's edge: it flaps away when you
-- come near, and is back a while later.
class("Heron").extends(gfx.sprite)

function Heron:init(spots)
    Heron.super.init(self, HERON_IMAGES[1])
    self.spots = spots
    self:setCenter(0.5, 1)
    self:setZIndex(Z.MAP + 1)
    self:land()
    self:add()
end

function Heron:land()
    local s = self.spots[rand(#self.spots)]
    self.state, self.t = "standing", 0
    self:setImage(HERON_IMAGES[1], rand(2) == 1 and gfx.kImageFlippedX or gfx.kImageUnflipped)
    self:moveTo(s[1], s[2])
end

function Heron:update()
    self.t += 1
    if self.state == "standing" then
        local p = Player.current
        if p and abs(p.position.x - self.x) < 80 and abs(p.position.y - self.y) < 100 then
            self.state, self.t = "flying", 0
            self.dir = p.position.x < self.x and 1 or -1
        end
    elseif self.state == "flying" then
        self:setImage(HERON_IMAGES[2 + floor(self.t / 6) % 2], self.dir < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
        self:moveBy(self.dir * 2, -1)
        if self.y < -30 then self.state, self.t = "gone", 0 end
    elseif self.t > 30 * 10 then
        self:land()
    end
end

-- ---------------------------------------------------------------- dragonfly

local function dragonflyImages()
    local imgs = {}
    for frame = 1, 2 do
        local img = gfx.image.new(12, 7, gfx.kColorClear)
        gfx.pushContext(img)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawLine(0, 4, 9, 4)                            -- long body
            gfx.fillRect(9, 3, 3, 3)                            -- head
            if frame == 1 then
                gfx.drawEllipseInRect(3, 0, 4, 4)               -- wings up
                gfx.drawEllipseInRect(6, 0, 4, 4)
            else
                gfx.drawLine(3, 3, 8, 3)                        -- a blur
                gfx.drawLine(2, 5, 9, 5)
            end
        gfx.popContext()
        imgs[frame] = img
    end
    return imgs
end
local DRAGONFLY_IMAGES <const> = dragonflyImages()

-- A dragonfly darting about over a pool: hovers, then zips somewhere new.
class("Dragonfly").extends(gfx.sprite)

function Dragonfly:init(x, y)
    Dragonfly.super.init(self, DRAGONFLY_IMAGES[1])
    self.homeX, self.homeY = x, y
    self.tx, self.ty = x, y
    self.t = 0
    self:moveTo(x, y)
    self:setZIndex(Z.MAP + 1)
    self:add()
end

function Dragonfly:update()
    self.t += 1
    if self.t % 40 == 0 then
        self.tx, self.ty = self.homeX + rand(-50, 50), self.homeY + rand(-25, 15)
    end
    local dx, dy = self.tx - self.x, self.ty - self.y
    self:moveTo(self.x + dx * 0.15, self.y + dy * 0.15 + sin(self.t / 3) * 0.3)
    self:setImage(DRAGONFLY_IMAGES[self.t % 2 + 1], dx < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
end

-- ---------------------------------------------------------------- frog

local function frogImage(jump)
    local img = gfx.image.new(12, 9, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(1, 3, 9, 6)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.4, gfx.image.kDitherTypeBayer4x4)
        gfx.fillEllipseInRect(1, 3, 9, 6)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawEllipseInRect(1, 3, 9, 6)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(8, 3, 2)                           -- eye
        gfx.setColor(gfx.kColorBlack)
        gfx.drawCircleAtPoint(8, 3, 2)
        gfx.drawPixel(8, 3)
        if jump then gfx.drawLine(1, 7, -1, 9) else gfx.drawLine(2, 8, 5, 8) end   -- back legs
    gfx.popContext()
    return img
end
local FROG_IMAGES <const> = {frogImage(false), frogImage(true)}

-- A frog on the bank: plop, into the water when you come near; it climbs
-- back out a while later.
class("Frog").extends(gfx.sprite)

function Frog:init(x, y, waterX)
    Frog.super.init(self, FROG_IMAGES[1])
    self.homeX, self.homeY, self.waterX = x, y, waterX
    self.state, self.t = "sitting", 0
    self:setCenter(0.5, 1)
    self:moveTo(x, y)
    self:setZIndex(Z.MAP + 1)
    self:add()
end

function Frog:update()
    self.t += 1
    local p = Player.current
    if self.state == "sitting" then
        if p and abs(p.position.x - self.x) < 60 and abs(p.position.y - self.y) < 60 then
            self.state, self.t = "jumping", 0
            self:setImage(FROG_IMAGES[2], self.waterX < self.x and gfx.kImageFlippedX or gfx.kImageUnflipped)
        end
    elseif self.state == "jumping" then
        local f = self.t / 14
        self:moveTo(self.homeX + (self.waterX - self.homeX) * f, self.homeY - 18 * 4 * f * (1 - f) + 8 * f)
        if self.t >= 14 then
            Effects.splash(self.x, self.y)
            self.state, self.t = "gone", 0
            self:setVisible(false)
        end
    elseif self.t > 30 * 6 then
        self.state, self.t = "sitting", 0
        self:setImage(FROG_IMAGES[1])
        self:moveTo(self.homeX, self.homeY)
        self:setVisible(true)
    end
end
