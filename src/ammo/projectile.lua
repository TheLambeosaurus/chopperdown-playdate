import 'library/AnimatedSprite'
import 'effects'
import 'crank'
import 'settings'
import 'ammo/trail'
import 'weapons/damage'

local gfx <const> = playdate.graphics
local cos <const>, sin <const>, rad <const>, deg <const> = math.cos, math.sin, math.rad, math.deg
local atan <const>, min <const>, floor <const> = math.atan, math.min, math.floor

local ROTATION_STEP <const> = 6     -- re-rotate the sprite only when the heading moves this much
local TARGETS <const> = {helicopter = true, soldier = true, jeep = true, gunner = true, bosspart = true}

-- A rocket, grenade or bomb, moved by simple physics (AMMO_TYPE.physics):
--   "rocket"  launches slowly, accelerates hard, wobbles a little, trails smoke
--   "lob"     thrown in an arc under gravity (a-bomb), trails smoke
--   "bounce"  arcs under gravity and bounces off the ground until its fuse
--             runs out (grenade)
-- Each explodes on hitting an enemy. (x, y) is the gun's muzzle.
--
-- The new look (Settings "weaponLook", ammo.newLook): the art comes already
-- turned to every heading (look.headings of them, look.flickers frames
-- each), so it's never rotated in the game; a grenade has look.tumble
-- turned frames instead, then the same lit up. Trails are pooled puffs
-- (ammo/trail.lua).
class("Projectile").extends(AnimatedSprite)

function Projectile:init(x, y, angle, ammo)
    local look = ammoLook(ammo)
    self.look = look
    Projectile.super.init(self, look and look.imgTable or ammo.imgTable)   -- AnimatedSprite adds itself

    self.ammo = ammo
    self.physics = ammo.physics
    self.damageScale = 1   -- set by the gun: charged shots hit harder
    self.charge = 0        -- set by the gun: 0..1, a charged a-bomb blasts wider
    self.frame = 0
    self.bounces = ammo.bounces or 0
    self.heading = angle
    local speed = ammo.startSpeed or ammo.speed
    self.speed = speed
    self.vx, self.vy = speed * cos(rad(angle)), speed * sin(rad(angle))

    if look then
        local size = look.imgTable[1]:getSize()
        self.spin = 0
        self.shownFrame = nil
        self:setZIndex(Z.PROJECTILE)
        self:showLook()
        self:moveTo(x + look.ahead * cos(rad(angle)), y + look.ahead * sin(rad(angle)))
        self:setCollideRect((size - look.collide) / 2, (size - look.collide) / 2, look.collide, look.collide)
        return
    end

    local width, height = ammo.imgTable[1]:getSize()
    self:addState("run", 1, 6, {frames = ammo.frames, loop = true})
    self:setZIndex(Z.PROJECTILE)
    self.shownAngle = nil
    self:faceHeading()
    -- start with the back end at the muzzle
    self:moveTo(x + width / 2 * cos(rad(angle)), y + width / 2 * sin(rad(angle)))
    self:changeState("run", true)
    self:setCollideRect(0, 0, width, height)
end

-- point the sprite the way it's travelling (a grenade just tumbles)
function Projectile:faceHeading()
    if self.physics == "bounce" then return end
    local a = floor(deg(atan(self.vy, self.vx)) / ROTATION_STEP + 0.5) * ROTATION_STEP
    if a ~= self.shownAngle then
        self.shownAngle = a
        self:setRotation(a)
    end
end

-- the new look's frame: turned to the heading (wobbling, for the a-bomb),
-- or tumbling; only set when it changes
function Projectile:showLook()
    local look = self.look
    if not look then return end
    local frame
    if look.tumble then
        local ammo = self.ammo
        local i = floor(self.spin / (360 / look.tumble)) % look.tumble
        -- flashing as the fuse burns down, faster near the end
        local fuse = ammo.fuseFrames
        local lit = fuse and self.frame > fuse * 0.4
            and (self.frame // (self.frame > fuse - 24 and 2 or 5)) % 2 == 0
        frame = i + 1 + (lit and look.tumble or 0)
    else
        local heading = deg(atan(self.vy, self.vx))
        if look.wobble then heading += sin(self.frame * 0.35) * look.wobble end
        local i = floor(heading / (360 / look.headings) + 0.5) % look.headings
        frame = i * look.flickers + (self.frame // (look.flickerEvery or 1)) % look.flickers + 1
    end
    if frame ~= self.shownFrame then
        self.shownFrame = frame
        self:setImage(look.imgTable[frame])
    end
end

function Projectile:update()
    local ammo = self.ammo
    self.frame += 1

    if self.physics == "rocket" then
        self.speed = min(self.speed + ammo.accel, ammo.maxSpeed)
        -- a slight weave, so it doesn't look like it's on rails
        local heading = self.heading + sin(self.frame * 0.45) * ammo.wobble
        self.vx, self.vy = self.speed * cos(rad(heading)), self.speed * sin(rad(heading))
    else
        self.vy += ammo.gravity
    end

    local _, _, collisions, count = self:moveWithCollisions(self.x + self.vx, self.y + self.vy)
    for i = 1, count do
        local c = collisions[i]
        local tag = c.other.tag
        if TARGETS[tag] then
            if c.other:hit(self) then
                self.directHit = c.other
                self:explode()
                return
            end
        elseif tag == "wall" or tag == "boss" then
            if self.physics == "bounce" and self.bounces > 0 and tag == "wall" then
                self:bounceOff(c.normal)
            else
                self:explode()
                return
            end
        end
    end

    if ammo.fuseFrames and self.frame >= ammo.fuseFrames then
        self:explode()
        return
    end
    -- off the sides or bottom of the map (above the top is fine: it may come back down)
    if self.x < 0 or self.x > WORLD_MAX_X or self.y > DISPLAY_HEIGHT then
        self:destroy()
        return
    end

    local look = self.look
    if look then
        if look.trail and self.frame % look.trailEvery == 0 then
            local h = atan(self.vy, self.vx)
            Trail.puff(self.x - look.back * cos(h), self.y - look.back * sin(h), look.trail)
        end
        if look.tumble then
            -- end over end, as fast as it's going (forwards, the way it's heading)
            local speed = math.sqrt(self.vx * self.vx + self.vy * self.vy)
            self.spin += (self.vx < 0 and -speed or speed) * 6
        end
        self:showLook()
        return
    end
    if ammo.trail and self.frame % 2 == 0 then
        -- smoke puffs from the tail
        local back = ammo.imgTable[1]:getSize() / 2
        local h = atan(self.vy, self.vx)
        Effects.smoke(self.x - back * cos(h), self.y - back * sin(h), 1, 5)
    end
    self:faceHeading()
    self:updateAnimation()
end

-- reflect off the ground or a wall, losing energy
function Projectile:bounceOff(normal)
    local ammo = self.ammo
    if normal.y ~= 0 then
        self.vy = -self.vy * ammo.restitution
        self.vx = self.vx * ammo.friction
    end
    if normal.x ~= 0 then
        self.vx = -self.vx * ammo.restitution
    end
    self.bounces -= 1
    if normal.y<0 and self.ammo==AMMO_TYPE.GRENADE then Duets.bank(self.x) end
    self.banked = true
    Sfx.knock()
    BeatMark(self.x, self.y, "ring", 12)
end

-- blows up where it is
function Projectile:explode()
    local size = self.ammo.blastSize
    if size then
        size *= 1 + self.charge * 0.5   -- a charged a-bomb blasts wider
        if self.ammo == AMMO_TYPE.ABOMB then
            BeatMark(self.x, self.y, "double", size)
            Mastery.earn("ABOMB")
        else
            Effects.blast(self.x, self.y, size)
            Sfx.smallBlast()
        end
    end
    -- (the new balance: blasts hurt what's round them, not just what they hit)
    local splash = self.ammo.splash
    local hits, finishes, contact, finish = 0, 0, nil, nil
    if splash then
        hits, finishes, contact, finish = Damage.area(self.x, self.y, splash.radius * (1 + self.charge * 0.5), splash.damage, self.directHit, self.ammo == AMMO_TYPE.RPG)
    end
    if self.directHit and self.directHit.tag ~= "prop" then hits += 1 end
    if self.banked and (finishes > 0 or Damage.finished(self.directHit)) then Mastery.earn("GRENADE",nil,finish or self.directHit) end
    if self.ammo == AMMO_TYPE.RPG then Duets.splash(self.directHit) end
    if self.ammo == AMMO_TYPE.RPG and hits >= 2 then
        BeatMark(self.x, self.y, "double", 30)
        Mastery.earn("RPG",nil,contact or self.directHit)
    end
    if self.ammo.terrainRadius and Map.current then
        Map.current:blast(self.x, self.y, self.ammo.terrainRadius)
    end
    self:destroy()
end

function Projectile:destroy()
    if self.destroyed then return end
    self.destroyed = true
    self:remove()
end

function Projectile:collisionResponse(other)
    if other.tag == "wall" and self.physics == "bounce" then
        return gfx.sprite.kCollisionTypeBounce
    end
    return gfx.sprite.kCollisionTypeOverlap
end
