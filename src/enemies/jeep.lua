import 'effects'
import 'ammo/bullet'
import 'helicopter/bomb'
import 'player/blood'
import 'enemies/generalrides'

local gfx <const> = playdate.graphics
local abs <const>, rand <const> = math.abs, math.random

local W <const>, H <const> = 48, 30
local SPEED <const> = 3.4           -- fast enough that a full jump clears it
local CHARGE_SPEED <const> = 7.5    -- flat out, during a charge
local BODY_TOP <const> = 16         -- height of the jeep's body (its hitbox)
local GRAVITY <const> = 0.5
local HEALTH <const> = 60
local RAM_DAMAGE <const> = 15
local RAM_COOLDOWN <const> = 45           -- frames between rams
local PASSES <const> = 6                  -- turns around this many times...
local LIFETIME <const> = 30 * 30          -- ...or drives this long, then retreats
local STEP_UP <const> = 22                -- drives straight up a step this tall (one tile)
local HOP_UP <const> = 44                 -- hops up a wall this tall (two tiles)
local HOP_VY <const> = 8.5
local DROP_MAX <const> = 70               -- drives off a ledge if there's ground this close below
-- charging: when the player is ahead on the same level, it revs, then floors it
local CHARGE_RANGE <const> = 180
local REV_FRAMES <const>, CHARGE_FRAMES <const>, CHARGE_COOLDOWN <const> = 18, 40, 150
-- the general lobs grenades (bombs) that land on the player
local GRENADE_MIN <const>, GRENADE_MAX <const> = 90, 150
local GRENADE_RANGE <const> = 230
local GRENADE_VY <const> = -5.5
local SMOKE_EVERY <const> = 7
local SHOUT_EVERY <const> = 150
local SHOUTS <const> = {"CHAAARGE!", "FOR GLORY!", "HA HA HA!", "NO MERCY!", "OUT OF MY WAY!", "FIRE IN THE HOLE!"}
-- where the cigar's lit end is in the art (facing right)
local CIGAR_X <const>, CIGAR_Y <const> = 35, 7

-- The general's jeep, facing right. `frame` 1 or 2 turns the wheel hubs.
-- `empty`: no general, and scorched (the jeep the player can drive).
local function jeepImage(frame, empty)
    local img = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)

      if not empty then
        -- the general: uniform with medals
        gfx.fillRect(18, 12, 10, 7)
        gfx.setColor(gfx.kColorWhite)
        gfx.drawPixel(20, 14)
        gfx.drawPixel(22, 14)
        gfx.drawPixel(21, 15)
        gfx.setColor(gfx.kColorBlack)

        -- head: black outline, white face
        gfx.fillCircleAtPoint(24, 8, 5)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(24, 8, 4)
        gfx.setColor(gfx.kColorBlack)

        -- peaked officer's cap, pulled low over a wild eye
        gfx.fillRect(18, 1, 12, 3)             -- crown
        gfx.fillRect(21, 4, 11, 1)             -- peak sticking forward
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(23, 2, 2, 1)              -- cap badge
        gfx.setColor(gfx.kColorBlack)
        gfx.fillRect(26, 6, 2, 2)              -- wide, staring eye
        gfx.drawLine(25, 5, 28, 5)             -- angry brow under the peak

        -- curled handlebar mustache
        gfx.fillRect(24, 9, 6, 1)
        gfx.drawPixel(23, 8)
        gfx.drawPixel(30, 8)

        -- fat cigar angled up from the mouth, glowing at the end
        gfx.drawLine(28, 11, CIGAR_X - 1, CIGAR_Y + 1)
        gfx.drawLine(28, 12, CIGAR_X - 1, CIGAR_Y + 2)
        gfx.fillRect(CIGAR_X - 1, CIGAR_Y, 3, 3)       -- ember, outlined
        gfx.setColor(gfx.kColorWhite)
        gfx.drawPixel(CIGAR_X, CIGAR_Y + 1)
        gfx.setColor(gfx.kColorBlack)

        -- arm out to the wheel
        gfx.drawLine(26, 15, 32, 16)
      else
        gfx.fillRect(19, 14, 8, 4)             -- the empty seat
      end
        gfx.drawLine(32, 13, 34, 18)           -- steering wheel

        -- the jeep: windshield frame, body, grille, spare tyre
        gfx.drawLine(38, 10, 36, 18)
        gfx.drawLine(39, 10, 37, 18)
        gfx.fillRect(2, 18, 44, 2)
        ditherBlack(0.5, gfx.image.kDitherTypeBayer4x4)
        gfx.fillRect(3, 20, 43, 5)             -- olive drab
        gfx.setColor(gfx.kColorBlack)
        gfx.drawRect(2, 18, 45, 8)
        gfx.fillRect(44, 19, 3, 6)
        gfx.fillCircleAtPoint(3, 19, 4)        -- spare tyre
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(3, 19, 1)
        -- white star on the door
        gfx.fillRect(17, 21, 5, 1)
        gfx.fillRect(18, 22, 3, 1)
        gfx.drawPixel(19, 20)
        gfx.drawPixel(18, 23)
        gfx.drawPixel(20, 23)

        -- wheels with turning hubs
        for _, wx in ipairs({11, 38}) do
            gfx.setColor(gfx.kColorBlack)
            gfx.fillCircleAtPoint(wx, 25, 5)
            gfx.setColor(gfx.kColorWhite)
            gfx.fillCircleAtPoint(wx, 25, 2)
            gfx.setColor(gfx.kColorBlack)
            if frame == 1 then gfx.drawLine(wx - 2, 25, wx + 2, 25) else gfx.drawLine(wx, 23, wx, 27) end
        end
        if empty then
            -- scorch marks and a bent windshield
            gfx.setColor(gfx.kColorBlack)
            ditherBlack(0.8)
            gfx.fillRect(24, 19, 16, 6)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawLine(38, 10, 41, 13)
        end
    gfx.popContext()
    return img
end


local IMAGES <const> = {jeepImage(1), jeepImage(2)}
local EMPTY_IMAGES <const> = {jeepImage(1, true), jeepImage(2, true)}

local TORPEDO_RANGE <const> = 260

-- What the general drives, by level (Level.general): the jeep, a Bv206
-- snow carrier, or an NR-1 sub crawling the sea floor on its wheels.
--   w, h, bodyTop: image size and the hitbox's height (from the ground)
--   gunnerBack, gunnerUp: where the gunner stands, from the ground point
--     (gunner = false: none)
--   weapon: "grenade" (lobbed by the general), "torpedo" or "flame"
--   seat: the player's feet when riding the wreck, from the ground point
local GR <const> = GeneralRides
local MODELS <const> = {
    jeep = {
        w = W, h = H, bodyTop = BODY_TOP, images = IMAGES, empty = EMPTY_IMAGES,
        cigar = {x = CIGAR_X, y = CIGAR_Y}, gunnerBack = 14, gunnerUp = BODY_TOP - 2,
        speed = SPEED, chargeSpeed = CHARGE_SPEED, gravity = GRAVITY, weapon = "grenade",
        shouts = SHOUTS, charge = "CHAAARGE!", seat = {x = -3, y = -5},
    },
    bv206 = {
        w = GR.BV_W, h = GR.BV_H, bodyTop = 26,
        images = {GR.bv206(1), GR.bv206(2)}, empty = {GR.bv206(1, true), GR.bv206(2, true)},
        cigar = GR.BV_CIGAR, gunnerBack = 20, gunnerUp = 24,
        speed = 2.9, chargeSpeed = 6.5, gravity = GRAVITY, weapon = "grenade",
        shouts = {"CHAAARGE!", "FULL TRACKS AHEAD!", "HA HA HA!", "NO MERCY!", "MUSH! MUSH!", "FIRE IN THE HOLE!"},
        charge = "CHAAARGE!", seat = {x = -19, y = -14},
    },
    halftrack = {
        w = GR.HT_W, h = GR.HT_H, bodyTop = 14,
        images = {GR.halftrack(1), GR.halftrack(2)}, empty = {GR.halftrack(1, true), GR.halftrack(2, true)},
        cigar = GR.HT_CIGAR, gunnerBack = 26, gunnerUp = 14,
        speed = 2.7, chargeSpeed = 6, gravity = GRAVITY, weapon = "flame",
        shouts = {"BURN IT ALL!", "LIGHT 'EM UP!", "HA HA HA!", "NO MERCY!", "TOO HOT FOR YOU?", "FIRE IN THE HOLE!"},
        charge = "CHAAARGE!", seat = {x = -12, y = -14},
    },
    airboat = {
        w = GR.AB_W, h = GR.AB_H, bodyTop = 28,
        images = {GR.airboat(1), GR.airboat(2)}, empty = {GR.airboat(1, true), GR.airboat(2, true)},
        cigar = GR.AB_CIGAR, gunnerBack = 30, gunnerUp = 26,
        speed = 3.1, chargeSpeed = 6.8, gravity = GRAVITY, weapon = "grenade",
        shouts = {"CHAAARGE!", "FULL THROTTLE!", "HA HA HA!", "NO MERCY!", "SEE YA, GATOR BAIT!", "FIRE IN THE HOLE!"},
        charge = "CHAAARGE!", seat = {x = 6, y = -14},
    },
    gyro = {
        w = GR.GY_W, h = GR.GY_H, bodyTop = 20,
        images = {GR.gyro(1), GR.gyro(2)}, empty = {GR.gyro(1, true), GR.gyro(2, true)},
        cigar = GR.GY_CIGAR, gunnerBack = 18, gunnerUp = 22,
        speed = 3.0, chargeSpeed = 6.5, gravity = 0.3, weapon = "grenade",
        shouts = {"CHAAARGE!", "UP, UP AND AWAY!", "HA HA HA!", "NO MERCY!", "BOMBS AWAY!", "FIRE IN THE HOLE!"},
        charge = "CHAAARGE!", seat = {x = 6, y = -14},
    },
    buggy = {
        w = GR.MB_W, h = GR.MB_H, bodyTop = 20,
        images = {GR.buggy(1), GR.buggy(2)}, empty = {GR.buggy(1, true), GR.buggy(2, true)},
        cigar = GR.MB_CIGAR, gunnerBack = 24, gunnerUp = 20,
        speed = 2.8, chargeSpeed = 6, gravity = 0.15, weapon = "grenade",
        shouts = {"CHAAARGE!", "ONE SMALL STEP!", "HA HA HA!", "NO MERCY!", "HOUSTON, NO PROBLEM!", "FIRE IN THE HOLE!"},
        charge = "CHAAARGE!", seat = {x = 2, y = -14},
    },
    nr1 = {
        w = GR.SUB_W, h = GR.SUB_H, bodyTop = 21,
        images = {GR.nr1(1), GR.nr1(2)}, empty = {GR.nr1(1, true), GR.nr1(2, true)},
        cigar = GR.SUB_CIGAR, gunner = false, gunnerBack = 0, gunnerUp = 0,
        speed = 2.4, chargeSpeed = 5.5, gravity = 0.25, weapon = "torpedo", underwater = true,
        shouts = {"DIVE! DIVE!", "FIRE ONE!", "UP PERISCOPE!", "HA HA HA!", "NO MERCY!"},
        charge = "RAMMING SPEED!", seat = {x = -10, y = -14},
    },
}

-- ------------------------------------------------------------- gunner

local GUNNER_W <const>, GUNNER_H <const> = 14, 14
local GUNNER_HEALTH <const> = 20
local BURST_EVERY <const>, BURST_SHOTS <const>, BURST_GAP <const> = 90, 3, 6
local GUNNER_AMMO <const> = {source = "Gunner", damage = 4, speed = 3.2, isPlayerShooting = false}

-- a helmeted soldier behind a mounted gun, facing right
local function gunnerImage()
    local img = gfx.image.new(GUNNER_W, GUNNER_H, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillEllipseInRect(1, 0, 8, 5)      -- helmet
        gfx.fillRect(3, 5, 4, 2)               -- face shadow
        gfx.fillRect(2, 7, 6, 7)               -- body
        gfx.fillRect(6, 7, 7, 2)               -- gun barrel, forward
        gfx.fillRect(7, 9, 2, 5)               -- pintle mount
        gfx.setColor(gfx.kColorWhite)
        gfx.drawPixel(5, 5)                    -- eye
    gfx.popContext()
    return img
end
local GUNNER_IMAGE <const> = gunnerImage()

-- The soldier in the back of the jeep. Fires short bursts at the player;
-- can be shot off before the jeep is destroyed (bonus points).
class("JeepGunner").extends(gfx.sprite)

function JeepGunner:init(jeep)
    JeepGunner.super.init(self, GUNNER_IMAGE)
    self:setUpdatesEnabled(false) -- the driver calls follow
    self.jeep = jeep
    self.tag = "gunner"
    self.kind = "gunner"
    self.health = GUNNER_HEALTH
    self.alive = true
    self.burstLeft = BURST_EVERY
    self.shotsLeft = 0
    self:setCenter(0.5, 1)
    self:setCollideRect(0, 0, GUNNER_W, GUNNER_H)
    self:setZIndex(Z.PLAYER - 2)   -- (behind the bodywork)
    self:add()
    if jeep.model.gunner == false then   -- this ride has no gunner
        self.alive = false
        self:clearCollideRect()
        self:setVisible(false)
    end
end

function JeepGunner:isAlive()
    return self.alive
end

function JeepGunner:aimPoint()
    return self.x, self.y - GUNNER_H / 2
end

-- stands in the back of the jeep; fires bursts at (tx, ty)
function JeepGunner:follow(jeep, tx, ty, scale)
    local back = jeep.facingLeft and 1 or -1
    self:moveTo(jeep.x + back * jeep.model.gunnerBack, jeep.y - jeep.model.gunnerUp)
    if self.shownLeft ~= jeep.facingLeft then
        self.shownLeft = jeep.facingLeft
        self:setImage(GUNNER_IMAGE, jeep.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped)
    end
    if not self.alive or not tx then return end
    self.burstLeft -= scale
    if self.burstLeft <= 0 and self.shotsLeft == 0 then
        self.shotsLeft, self.burstLeft = BURST_SHOTS, BURST_EVERY
    end
    if self.shotsLeft > 0 and self.burstLeft % BURST_GAP < scale then
        local mx = self.x + (jeep.facingLeft and -7 or 7)
        local my = self.y - GUNNER_H + 8
        Bullet(mx, my, angleTo(mx, my, tx, ty - 18), GUNNER_AMMO)
        Sfx.enemyGun()
        self.shotsLeft -= 1
    end
end

function JeepGunner:hit(shot)
    if not self.alive then return false end
    self.health -= shot.ammo.damage * (shot.damageScale or 1) * playerDamageScale()
    Effects.impact(self.x, self.y - GUNNER_H / 2)
    if self.health <= 0 then
        self.alive = false
        self:clearCollideRect()
        self:setVisible(false)
        Blood(self.x, self.y - 4)
        if self.jeep.onGunnerKilled then self.jeep.onGunnerKilled(self) end
    end
    return true
end

-- -------------------------------------------------------------- jeep

-- A jeep driven by a cigar-chomping general, with a gunner in the back.
-- It drops in near the player and drives the terrain: straight up one-tile
-- steps, hopping two-tile walls, dropping off ledges, turning only at the
-- pit, tall walls and the map's ends. When the player is ahead on the same
-- level it revs and charges; the general lobs grenades. It rams with its
-- front (jump over it). After a while it retreats. Any of the player's
-- shots can destroy it.
class("Jeep").extends(gfx.sprite)

Jeep.MODELS = MODELS     -- (the rideable wrecks use them too: vehicles/ridejeep.lua)
Jeep.STEP_UP = STEP_UP

-- x: where to drop in; heads toward the player (playerX). modelName: what
-- the general drives (a key of MODELS; "jeep" by default)
function Jeep:init(x, y, playerX, modelName)
    Jeep.super.init(self)
    self.modelName = modelName or "jeep"
    self.model = MODELS[self.modelName]
    assert(self.model, "unknown general's ride: " .. tostring(modelName))
    local m = self.model
    self.tag = "jeep"
    self.kind = "jeep"
    ---@type fun(jeep: Jeep)? set by Game: scores the kill
    self.onKilled = nil
    ---@type fun(gunner: JeepGunner)? set by Game: scores shooting the gunner off
    self.onGunnerKilled = nil
    self.health = HEALTH
    self.facingLeft = playerX < x
    self.vy = 0
    self.frame = 0
    self.passes = 0
    self.ramCooldown = 0
    self.shoutLeft = 30
    self.mode = "cruise"        -- "cruise", "rev" or "charge"
    self.modeLeft, self.chargeCooldown = 0, 60
    self.grenadeLeft = Rngs.rides:random(GRENADE_MIN, GRENADE_MAX)
    self.onGround = false
    self.state = "drive"        -- "drive", "retreat", "dead"
    self:setImage(m.images[1], self.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped)
    self:setCenter(0.5, 1)                   -- position = where the wheels touch the ground
    self:setCollideRect(4, m.h - m.bodyTop, m.w - 8, m.bodyTop)   -- the body; not the general's head
    self:setZIndex(Z.PLAYER - 1)
    self:moveTo(x, y)
    self:add()
    self.gunner = JeepGunner(self)
end

function Jeep:aimPoint()
    return self.x, self.y - 12
end

function Jeep:isAlive()
    return self.state ~= "dead"
end

function Jeep:setTarget(x, y)
    self.targetX, self.targetY = x, y
end

-- smoke, or bubbles underwater
function Jeep:puff(x, y, r, growth)
    if self.model.underwater then
        Effects.bubble(x, y, 1)
    else
        Effects.smoke(x, y, r, growth)
    end
end

-- any wall overlapping the jeep's body if it were standing at (x, y)?
-- (the hitbox's height, but at most a jeep's: a tall cab still fits under
-- what a jeep does)
function Jeep:blockedAt(x, y)
    local m = self.model
    local top = math.min(m.bodyTop, BODY_TOP)
    for _, s in ipairs(gfx.sprite.querySpritesInRect(x - m.w / 2 + 5, y - top, m.w - 10, top - 1)) do
        if s.tag == "wall" then return true end
    end
    return false
end

-- is there solid ground just past the front bumper, or close enough below
-- to drive down onto? ("ground", "drop" or nil for a void like the pit)
function Jeep:groundAhead(dir)
    local x = self.x + dir * (self.model.w / 2 + 2)
    -- The top tile suffices on level ground. Use the collision world
    -- below overhangs and at gaps, drops and changes in elevation.
    if Map.current and Map.current:groundY(x) == self.y then return "ground" end
    for _, s in ipairs(gfx.sprite.querySpritesAtPoint(x, self.y + 3)) do
        if s.tag == "wall" then return "ground" end
    end
    for _, s in ipairs(gfx.sprite.querySpritesInRect(x - 1, self.y, 2, DROP_MAX)) do
        if s.tag == "wall" then return "drop" end
    end
    return nil
end

function Jeep:turnAround()
    self.facingLeft = not self.facingLeft
    self.passes += 1
    self.mode = "cruise"
    if self.passes >= PASSES then self:retreat() end
end

function Jeep:retreat()
    if self.state ~= "drive" then return end
    self.state = "retreat"
    self.retreatLeft = 60
end

-- blocked while driving: step up, hop up, or turn around
function Jeep:handleObstacle(dir)
    if not self:blockedAt(self.x + dir * 6, self.y - STEP_UP) then
        self:moveTo(self.x + dir * 4, self.y - STEP_UP + 1)   -- up the step
    elseif not self:blockedAt(self.x + dir * 6, self.y - HOP_UP) then
        self.vy = -HOP_VY                                    -- hop the wall
        self.onGround = false
    else
        self:turnAround()
    end
end

function Jeep:speedNow()
    if self.mode == "rev" then return 0 end
    if self.mode == "charge" then return self.model.chargeSpeed end
    return self.model.speed
end

-- revs then charges when the player is ahead on the same level
function Jeep:updateCharge(dir, scale)
    self.chargeCooldown = math.max(0, self.chargeCooldown - scale)
    if self.mode ~= "cruise" then
        self.modeLeft -= scale
        if self.mode == "rev" and self.frame % 3 == 0 then
            -- exhaust from the back while it revs
            self:puff(self.x - dir * (self.model.w / 2), self.y - 6, 2, 6)
        end
        if self.modeLeft <= 0 then
            if self.mode == "rev" then
                self.mode, self.modeLeft = "charge", CHARGE_FRAMES
            else
                self.mode, self.chargeCooldown = "cruise", CHARGE_COOLDOWN
            end
        end
        return
    end
    local tx, ty = self.targetX, self.targetY
    if tx and self.onGround and self.chargeCooldown == 0 and abs(ty - self.y) < 16 then
        local ahead = dir * (tx - self.x)
        if ahead > 30 and ahead < CHARGE_RANGE then
            self.mode, self.modeLeft = "rev", REV_FRAMES
            Popup(self.x, self.y - self.model.h - 10, {self.model.charge})
        end
    end
end

-- the sub fires a torpedo at the player when they're ahead of it
function Jeep:fireTorpedo(tx, ty)
    local dir = self.facingLeft and -1 or 1
    local ahead = dir * (tx - self.x)
    if ahead < 30 or ahead > TORPEDO_RANGE or abs(ty - self.y) > 100 then
        self.grenadeLeft = 20   -- not lined up: look again shortly
        return
    end
    self.grenadeLeft = Rngs.rides:random(GRENADE_MIN, GRENADE_MAX)
    Torpedo(self.x + dir * (self.model.w / 2 - 4), self.y - 12, dir)
end

-- the half-track's nozzle, where its flames come out
function Jeep:nozzle()
    local dir = self.facingLeft and -1 or 1
    return self.x + dir * (self.model.w / 2 - 2), self.y - self.model.h + 10
end

-- the half-track hoses the player with flame when they're close ahead
function Jeep:fireFlame(tx, ty)
    local dir = self.facingLeft and -1 or 1
    local ahead = dir * (tx - self.x)
    if ahead < 20 or ahead > GR.FLAME_RANGE or abs(ty - self.y) > 50 then
        self.grenadeLeft = 15   -- not lined up: look again shortly
        return
    end
    self.grenadeLeft = Rngs.rides:random(GRENADE_MIN, GRENADE_MAX)
    local nx, ny = self:nozzle()
    FlameBurst(nx, ny, dir, self)
end

-- the general lobs a grenade that lands on the player (or fires a torpedo)
function Jeep:updateGrenades(scale)
    self.grenadeLeft -= scale
    local tx, ty = self.targetX, self.targetY
    if self.grenadeLeft > 0 or not tx or not self.onGround then return end
    if self.model.weapon == "torpedo" then
        self:fireTorpedo(tx, ty)
        return
    elseif self.model.weapon == "flame" then
        self:fireFlame(tx, ty)
        return
    end
    local dx = tx - self.x
    if abs(dx) > GRENADE_RANGE or abs(ty - self.y) > 60 then
        self.grenadeLeft = 20   -- out of reach: look again shortly
        return
    end
    self.grenadeLeft = Rngs.rides:random(GRENADE_MIN, GRENADE_MAX)
    local hx, hy = self.x, self.y - self.model.h + 8       -- the general's hand
    local drop = ty - hy                                   -- how far below the hand they are
    local g = Bomb.GRAVITY
    local t = (-GRENADE_VY + math.sqrt(GRENADE_VY * GRENADE_VY + 2 * g * math.max(drop, 0))) / g
    Bomb(hx, hy, clamp(dx / t, -6, 6), GRENADE_VY)
end

function Jeep:update()
    local scale = enemyTimeScale()
    self.frame += 1

    if self.state == "retreat" then
        self.retreatLeft -= 1
        self:setVisible(self.retreatLeft % 6 >= 3)
        self.gunner:setVisible(self.gunner.alive and self.retreatLeft % 6 >= 3)
        if self.retreatLeft <= 0 then self:destroy() return end
    elseif self.frame > LIFETIME then
        self:retreat()
    end

    -- drive, with gravity keeping it on the ground
    local dir = self.facingLeft and -1 or 1
    self:updateCharge(dir, scale)
    local speed = self:speedNow() * scale
    self.vy += self.model.gravity * scale
    local x0 = self.x
    local wasOnGround = self.onGround
    self.onGround = false
    local _, _, collisions, count = self:moveWithCollisions(self.x + dir * speed, self.y + self.vy * scale)
    for i = 1, count do
        local c = collisions[i]
        if c.other.tag == "wall" then
            if c.normal.y < 0 then
                self.onGround = true
                self.vy = 0
            elseif c.normal.y > 0 then
                self.vy = 0
            end
        end
    end
    local m = self.model
    if self.y > DISPLAY_HEIGHT + m.h then self:destroy() return end
    -- never leave the world, even mid-hop
    local minX, maxX = m.w / 2, WORLD_MAX_X - m.w / 2
    if self.x < minX or self.x > maxX then
        self:moveTo(clamp(self.x, minX, maxX), self.y)
    end

    if self.onGround and speed > 0 then
        -- at the end of the world, turn back (only if heading that way)
        local atEdge = (self.facingLeft and self.x <= minX + 2) or (not self.facingLeft and self.x >= maxX - 2)
        if atEdge then
            self:turnAround()
        elseif abs(self.x - x0) < speed * 0.5 then
            self:handleObstacle(dir)                 -- something in the way
        elseif not self:groundAhead(dir) then
            self:turnAround()                        -- a void (the pit): don't drive in
        end
    end
    if self.onGround and not wasOnGround and self.mode == "charge" then
        self:puff(self.x, self.y - 2, 2, 6)           -- thump on landing
    end

    -- ramming the player with the front of the jeep: not if they're up in
    -- the air clearing it, or already behind its middle (landing behind
    -- a jeep that's driving away doesn't hurt)
    self.ramCooldown = math.max(0, self.ramCooldown - 1)
    if self.ramCooldown == 0 then
        for _, s in ipairs(self:overlappingSprites()) do
            if s.tag == "player" then
                local player = s --[[@as Player]]
                local inFront = dir * (player.position.x - self.x) > 0
                if inFront and player.position.y > self.y - math.min(m.bodyTop, BODY_TOP + 4) + 4 then
                    player:hit({ammo = {source = "Run over", damage = self.mode == "charge" and RAM_DAMAGE * 2 or RAM_DAMAGE}})
                    self.ramCooldown = RAM_COOLDOWN
                end
            end
        end
    end

    if self.state == "drive" then
        self:updateGrenades(scale)
    end
    self.gunner:follow(self, self.state == "drive" and self.targetX or nil, self.targetY, scale)

    -- wheels turn (faster when charging), the cigar smokes, the general yells
    local flip = self.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped
    local wheelRate = self.mode == "charge" and 1 or 3
    local wheel = m.images[(self.frame // wheelRate) % 2 + 1]
    if wheel ~= self.wheel or flip ~= self.wheelFlip then
        self.wheel, self.wheelFlip = wheel, flip
        self:setImage(wheel, flip)
    end
    if self.frame % (m.underwater and SMOKE_EVERY * 3 or SMOKE_EVERY) == 0 then
        local cx, cy = self:cigarTip()
        self:puff(cx, cy - 1, 1, 4)
    end
    self.shoutLeft -= 1
    if self.shoutLeft <= 0 then
        self.shoutLeft = SHOUT_EVERY
        if rand() < 0.5 then Popup(self.x, self.y - m.h - 10, {m.shouts[rand(#m.shouts)]}) end
    end
end

-- world position of the cigar's lit end
function Jeep:cigarTip()
    local m = self.model
    local left, top = self.x - m.w / 2, self.y - m.h
    local x = self.facingLeft and (m.w - 1 - m.cigar.x) or m.cigar.x
    return left + x, top + m.cigar.y
end

-- Called by the player's shots.
function Jeep:hit(shot)
    if self.state == "dead" then return false end
    self.health -= shot.ammo.damage * (shot.damageScale or 1) * playerDamageScale()
    Effects.impact(self.x, self.y - 12)
    if self.health <= 0 then
        self.state = "dead"
        Effects.blast(self.x, self.y - 12, 24)
        Sfx.explosion()
        if self.onKilled then self.onKilled(self) end
        self:destroy()
    end
    return true
end

function Jeep:destroy()
    self.removed = true
    self.gunner:remove()
    self:remove()
end

function Jeep:collisionResponse(other)
    if other.tag == "wall" then return gfx.sprite.kCollisionTypeSlide end
    return gfx.sprite.kCollisionTypeOverlap
end
