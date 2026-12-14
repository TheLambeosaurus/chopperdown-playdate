-- The map weapons' shots and effects (GUN_TYPE entries with mapWeapon;
-- AnimatedGun:spawnShot hands them here). Numbers are in AMMO_TYPE.
--
--   Boomerang     out in an arc to the target, back to you; hits each pass
--   HomingTorpedo steers itself to the nearest enemy; double against boats
--   FlameJet      a cone of fire while you hold it; sets things burning
--   MortarJug     a lobbed jug that bursts into a burning FirePool
--   LightningBolt the storm caller: the target, and two more it jumps to
--   TractorBeam   drags a helicopter down until it hits the ground
-- (The frost cannon's ice ball is an ordinary Bullet with an image: it
-- freezes and chills in Helicopter:hit.)

import 'weapons/damage'
import 'gun/gunart'
import 'effects'

local gfx <const> = playdate.graphics
local querySprites <const> = gfx.sprite.querySpritesInRect
local cos <const>, sin <const>, rad <const>, deg <const> = math.cos, math.sin, math.rad, math.deg
local atan <const>, sqrt <const>, abs <const>, min <const>, max <const> = math.atan, math.sqrt, math.abs, math.min, math.max
local floor <const>, rand <const>, pi <const> = math.floor, math.random, math.pi

MapWeapons = {}

-- A single live trail per map, independent of the bubble particle budget.
class("WakeRing").extends(gfx.sprite)
function WakeRing:init(x, y, trail, floe)
    WakeRing.super.init(self)
    self.trail, self.floe = trail, floe
    self.clearsOnLevelChange = true
    self:setSize(22,22)
    self:moveTo(x,y)
    self:setZIndex(Z.PROJECTILE)
    self:add()
end

function WakeRing:draw()
    gfx.setColor(gfx.kColorBlack)
    gfx.setLineWidth(4)
    gfx.drawCircleAtPoint(11,11,8)
    gfx.setLineWidth(2)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawCircleAtPoint(11,11,8)
    if self.floe then
        gfx.setColor(gfx.kColorBlack)
        gfx.fillCircleAtPoint(11,11,7)
        gfx.setColor(gfx.kColorWhite)
        gfx.drawLine(7,14,11,7)
        gfx.drawLine(11,7,15,14)
        gfx.drawLine(9,12,13,12)
    end
end

function WakeRing:update()
    local trail, p = self.trail, Player.current
    if RunClock.frame > trail.expires or trail ~= Map.current.wake then self:remove() return end
    if self.floe then
        self:moveTo(self.x,max(58,self.y-0.19))
        if p and not p.vehicle and abs(self.x-p.x)<25 and abs(self.y-p.y+13)<30
            and playdate.buttonJustPressed(playdate.kButtonA) then
            p.vy, p.onGround = -350,false
            BeatMark(self.x,self.y,"double",14)
            Mastery.earn("floe")
            self.floe,trail.floe = false,false
            self:moveTo(p.x,p.y-13)
        else return end
    end
    if p and not p.vehicle and abs(self.x-p.x) < 16 and abs(self.y-p.y+13) < 20 then
        trail.count += 1
        self:remove()
        Music.cue(330 + trail.count * 110)
        BeatMark(self.x,self.y,"star",10)
        if trail.count == 3 then Mastery.earn("wake") end
    end
end

function MapWeapons.wake(x, y, floe)
    local map = Map.current
    if not floe and map.wake and map.wake.count < 3 and map.wake.expires >= RunClock.frame then return end
    map.wake = {floe=floe,count=0, expires=RunClock.frame+180}
    local dx = x < Player.current.x and 1 or -1
    x = clamp(x,110,WORLD_MAX_X-110)
    for i=0,2 do
        WakeRing(x+i*46*dx,clamp(y+26+i*15+(floe and i==0 and 35 or 0),65,180),map.wake,floe and i==0)
    end
end

local function neighbor(s)
    local close, range = nil, 310
    for _, gas in ipairs(Map.current.gas or {}) do
        local d = abs(gas.x - s.x)
        if gas ~= s and gas.state == "fat" and d < range then close, range = gas, d end
    end
    if close then close:hit() end
end

function MapWeapons.ember(shot, x, y)
    if shot.spent then return end
    local map = Map.current
    if not shot.ember then
        for pool in pairs(map.firePools or {}) do
            if abs(x-pool.x) <= pool.w/2+6 and abs(y-pool.groundY+16) <= 32 then
                shot.ember = true
                break
            end
        end
    end
    if not shot.ember then return end
    if shot.age % 3 == 0 then BeatMark(x,y,"star",5) end
    for _, gas in ipairs(map.gas) do
        if gas.state == "fat" and abs(x-gas.x) < 21 and abs(y-gas.y+14) < 26 then
            shot.spent = true
            gas:hit()
            neighbor(gas)
            Mastery.earn("skip")
            return
        end
    end
end

local BOOMERANG_SPINS_ALL <const>, TORPEDO_HEADINGS_ALL <const>, JUG_SPINS_ALL <const> = 8, 24, 8

-- copies of an image turned to `n` headings round the circle (rotating is
-- costly on the Playdate: done once, here)
local turnedCache = {}
local function turned(name, n)
    local key = name .. n
    if turnedCache[key] then return turnedCache[key] end
    local base = assert(GunArt.shot(name))
    local list = {}
    for i = 0, n - 1 do list[i + 1] = base:rotatedImage(i * 360 / n) end
    turnedCache[key] = list
    return list
end

-- every turned shot drawn now, at start-up (main.lua), not mid-fight
function MapWeapons.prepare()
    turned("BOOMERANG", BOOMERANG_SPINS_ALL)
    turned("TORPEDO", TORPEDO_HEADINGS_ALL)
    turned("MORTAR", JUG_SPINS_ALL)
    FirePool.prepare()
end

local function headingIndex(angle, n)
    return floor(angle / (360 / n) + 0.5) % n + 1
end

local function playerPoint()
    local p = Player.current
    if not p then return nil end
    return p.position.x, p.position.y - 18
end

-- ---------------------------------------------------------------- boomerang

local BOOMERANG_SPINS <const> = 8
local CATCH_DISTANCE <const> = 16
local BOOMERANG_LIFE <const> = 200   -- frames: then it's back in your hand regardless

class("Boomerang").extends(gfx.sprite)

-- Shared bitmap cues also clip cleanly at both edges of the display.
local function directionImage(returning)
    local img = gfx.image.new(16,10,gfx.kColorClear)
    gfx.pushContext(img)
        local dx = returning and -1 or 1
        for width = 3, 1, -2 do
            gfx.setColor(width == 3 and gfx.kColorWhite or gfx.kColorBlack)
            gfx.setLineWidth(width)
            for i = 0, returning and 1 or 0 do
                local cx = 6 + i * 6
                gfx.drawLine(cx-dx*2,2,cx+dx,5)
                gfx.drawLine(cx+dx,5,cx-dx*2,8)
            end
        end
    gfx.popContext()
    return img
end
local outArrow, backArrow = directionImage(false), directionImage(true)

-- entry: the inventory's gun (its ammo: boomerangs in hand)
function Boomerang:init(entry, x, y, angle, ammo, targetDistance)
    Boomerang.super.init(self)
    self.entry, self.ammo = entry, ammo
    self.images = turned("BOOMERANG", BOOMERANG_SPINS)
    self:setImage(self.images[1])
    self:setZIndex(Z.PROJECTILE)
    self.startX, self.startY = x, y
    self.dirX, self.dirY = cos(rad(angle)), sin(rad(angle))
    self.reach = clamp(targetDistance or ammo.reach[2], ammo.reach[1], ammo.reach[2])
    self.outFrames = math.ceil(self.reach / ammo.speed * 1.3)
    self.age = 0
    self.cx,self.cy = 0,0
    self.thrown = RunClock.frame
    local p = Player.current
    if p then
        p.arcs = p.arcs or {}
        p.arcs[self] = true
    end
    self.returning = false
    self.direction = gfx.sprite.new(outArrow)
    self.direction:setUpdatesEnabled(false)
    self.direction:setZIndex(Z.PROJECTILE + 1)
    if self.returning and self.mark then Duets.tow(self,x,y) end
    self.direction:moveTo(x,y-10)
    self.direction:add()
    self.hitOut, self.hitBack = {}, {}
    self:moveTo(x, y)
    self:add()
end

-- Project onto the unobstructed beam segment. Preview is read-only.
function MapWeapons.crossing(x,y,x2,y2,commit)
    local p = Player.current
    if not p or not p.arcs then return end
    local dx,dy = x2-x,y2-y
    local length2 = dx*dx+dy*dy
    if length2<1 then return end
    for arc in pairs(p.arcs) do
        if arc.returning and not arc.looped then
            local t = ((arc.x-x)*dx+(arc.y-y)*dy)/length2
            local cx,cy = x+t*dx,y+t*dy
            if t>0 and t<=1 and (cx-arc.x)^2+(cy-arc.y)^2<=14^2 then
                if commit then
                    arc.looped,arc.orbit,arc.cx,arc.cy = true,0,cx,cy
                    Mastery.earn("strings")
                end
                return cx,cy
            end
        end
    end
end

function Boomerang:update()
    self.age += 1
    self:setImage(self.images[self.age % BOOMERANG_SPINS + 1])
    local x, y
    if self.orbit then
        self.orbit += 1
        local a = self.orbit*pi/9
        x,y = self.cx+17*sin(a),self.cy-17*cos(a)
        if self.orbit==18 then self.orbit=nil end
    elseif not self.returning then
        -- out along the aim, easing to a stop, bowing out to one side
        local p = self.age / self.outFrames
        local along = self.reach * sin(p * pi / 2)
        local bow = 34 * sin(p * pi)
        x = self.startX + self.dirX * along - self.dirY * bow
        y = self.startY + self.dirY * along + self.dirX * bow
        if p >= 1 then
            self.returning = true
            self.direction:setImage(backArrow)
        end
    else
        -- back to your hand, speeding up
        local px, py = playerPoint()
        if not px then self:catch() return end
        local dx, dy = px - self.x, py - self.y
        local d = sqrt(dx * dx + dy * dy)
        if d < CATCH_DISTANCE or self.age > BOOMERANG_LIFE then
            self:catch()
            return
        end
        local speed = min(self.ammo.speed + (self.age - self.outFrames) * 0.15, 12)
        if Debug.game.slowReturn then speed = speed * 0.75 end
        x, y = self.x + dx / d * speed, self.y + dy / d * speed
    end
    if self.returning and self.age % 2 == 0 and not Save.get("reduceShake") and not playdate.getReduceFlashing() then
        BeatMark(self.x, self.y, "dash", 5, (x-self.x)*0.4, (y-self.y)*0.4)
    end
    if self.returning and Map.current.gas and Map.current.firePools then MapWeapons.ember(self,x,y) end
    if self.returning and self.mark then Duets.tow(self,x,y) end
    self.direction:moveTo(x,y-10)
    self:moveTo(x, y)
    if self.age % 2 == 0 then
        -- hits each enemy once going out and once coming back
        local hit = self.returning and self.hitBack or self.hitOut
        local found = querySprites(x - 9, y - 9, 18, 18)
        for i = 1, #found do
            local s = found[i]
            if Damage.TARGETS[s.tag] and not hit[s] then
                hit[s] = true
                local extra = self.returning and {kind="return", thrown=self.thrown} or nil
                if Damage.hit(s, self.ammo.damage, extra) then
                    Effects.impact(x, y)
                    if s.tag ~= "prop" then
                        if s==Debug.game.replyTarget and Mastery.replyReady(Debug.game) then
                            self.mark=s
                            BeatMark(x,y,"double",11)
                        end
                        if not self.returning then self.first = self.first or s
                        elseif self.first and self.first ~= s and not self.hitOut[s] and not self.crossed then
                            self.crossed = true
                            Mastery.earn("BOOMERANG",nil,s)
                            if Level.current == Levels.snow and (Player.current.skidUntil or -1) >= RunClock.frame then
                                Mastery.earn("skate")
                            end
                        end
                    end
                end
            end
        end
    end
end

function Boomerang:catch()
    local p = Player.current
    if p and p.arcs then p.arcs[self]=nil end
    if p and p.tether and not p.tether.swung and not p.vehicle and p.jumping and not p.onGround
        and abs(p.vy)<65 and (self.x-p.x)^2+(self.y-p.y+15)^2<35^2 then
        local dir = (playdate.buttonIsPressed(playdate.kButtonRight) and 1 or 0)
            - (playdate.buttonIsPressed(playdate.kButtonLeft) and 1 or 0)
        if dir~=0 then
            p.tether.swung,p.vx,p.dashLeft = true,dir*225,5
            Mastery.earn("pendulum")
        end
    end
    self.direction:remove()
    local e = self.entry
    e.ammo = min(e.ammo + 1, e.maxAmmo)
    self:remove()
end

-- ---------------------------------------------------------------- torpedo

local TORPEDO_HEADINGS <const> = 24
local TORPEDO_LIFE <const> = 240

class("HomingTorpedo").extends(gfx.sprite)

function HomingTorpedo:init(x, y, angle, ammo)
    HomingTorpedo.super.init(self)
    self.ammo = ammo
    local target = Debug.game and Debug.game.aimTarget
    if target and target.isBoat and (target.chilledLeft or 0)>0 then
        -- Ice banks the launch away from the direct line. The normal
        -- steering and actual curved contact still decide the result.
        angle = angle + (target:centerX()>x and 42 or -42)
    end
    self.heading, self.initialHeading = angle, angle
    self.speed = ammo.startSpeed
    self.age = 0
    self.images = turned("TORPEDO", TORPEDO_HEADINGS)
    self.shown = nil
    self:setZIndex(Z.PROJECTILE)
    self:moveTo(x, y)
    self:show()
    self:add()
end

function HomingTorpedo:show()
    local i = headingIndex(self.heading, TORPEDO_HEADINGS)
    if i ~= self.shown then
        self.shown = i
        self:setImage(self.images[i])
    end
end

function HomingTorpedo:update()
    local ammo = self.ammo
    self.age += 1
    self.speed = min(self.speed + ammo.accel, ammo.maxSpeed)
    -- steer to the nearest enemy (looked for every few frames)
    if self.age % 4 == 1 then
        local near = Damage.near(self.x, self.y, 420)
        self.target = near[1]
    end
    local t = self.target
    if t and not t.exploded and self.age > 6 then
        local tx, ty = Damage.center(t)
        local want = deg(atan(ty - self.y, tx - self.x))
        local d = (want - self.heading + 540) % 360 - 180
        self.heading += clamp(d, -ammo.turn, ammo.turn)
    end
    local curved = abs(self.heading - self.initialHeading) >= 35
    local a = rad(self.heading)
    local x, y = self.x + cos(a) * self.speed, self.y + sin(a) * self.speed
    self:moveTo(x, y)
    self:show()
    if self.age % 3 == 0 then
        local bx, by = x - cos(a) * 12, y - sin(a) * 12
        if Level.current and Level.current.boats then Effects.bubble(bx, by, curved and 3 or 1) else Effects.smoke(bx, by, 1, 3) end
    end
    local found = querySprites(x - 5, y - 5, 10, 10)
    for i = 1, #found do
        local s = found[i]
        if Damage.TARGETS[s.tag] then
            local amount = ammo.damage * ((s --[[@as any]]).isBoat and ammo.boatDamage or 1)
            local chilled = ((s --[[@as any]]).chilledLeft or 0)>0
            if Damage.hit(s, amount) and curved and s == t and (s --[[@as any]]).isBoat then
                -- Bubble takes a radius (1..3), and enforces the reef's sprite cap.
                for i=-2,2 do Effects.bubble(x+i*4,y-abs(i)*2,3-abs(i)) end
                Mastery.earn("TORPEDO",nil,s)
                if Level.current.boats then MapWeapons.wake(x,y,chilled) end
            end
            self:burst(s)
            return
        elseif s.tag == "wall" or s.tag == "boss" then
            self:burst()
            return
        end
    end
    if self.age > TORPEDO_LIFE or isOutOfWorld(x, y) or y > DISPLAY_HEIGHT then self:remove() end
end

function HomingTorpedo:burst(direct)
    Effects.blast(self.x, self.y, self.ammo.blastSize)
    Sfx.smallBlast()
    local splash = self.ammo.splash
    Damage.area(self.x, self.y, splash.radius, splash.damage, direct)
    self:remove()
end

-- ---------------------------------------------------------------- flames

local FLAME_LIFE <const> = 4   -- frames it shows after the last tick

class("FlameJet").extends(gfx.sprite)

function FlameJet:init(gun)
    FlameJet.super.init(self)
    self.gun = gun
    self.life = 0
    self.targets = {}
    self:setZIndex(Z.PROJECTILE)
    self:setCenter(0, 0)
    self:add()
end

-- each tick of the trigger: refresh it and burn what's in the cone
local function curl(angle)
    local p = Player.current
    if not p or (p.liftUntil or -1) < RunClock.frame then return angle, false end
    return angle + clamp((270 - angle + 540) % 360 - 180, -12, 12), true
end

local function inCone(s, x, y, angle, ammo)
    local cx, cy = Damage.center(s)
    local diff = (deg(atan(cy-y, cx-x)) - angle + 540) % 360 - 180
    return abs(diff) <= ammo.cone + (Damage.distance[s] < 40 and 20 or 0)
end

function FlameJet:tick(x, y, angle, ammo)
    self.life = FLAME_LIFE
    self.ammo = ammo
    self:place()
    self.lit = false
    local aim, rising = curl(angle)
    local list = Damage.near(x, y, ammo.range, self.targets)
    for _, s in ipairs(list) do
        local frozen = (s.chilledLeft or 0) > 0
        if inCone(s, x, y, aim, ammo) and Damage.hit(s, ammo.damage, {kind = "flame"}) then
            self.lit = true
            if rising then
                Mastery.earn("FLAMER",nil,s)
                local p = Player.current
                if frozen and p and p.liftX and Level.current == Levels.embers and abs(s:centerX()-p.liftX) < 90 then
                    p.steamUntil = RunClock.frame + 45
                    Mastery.earn("steam")
                end
            end
            Damage.burn(s, ammo.burnFrames, "embers")
        end
    end
end

-- follows the muzzle
function FlameJet:place()
    local gun = self.gun
    local x, y = gun:muzzle()
    self.ox, self.oy, self.angle, self.rising = x, y, curl(gun.angle)
    local r = (self.ammo and self.ammo.range or 100) + 8
    self:moveTo(x - r, y - r)
    self:setSize(r * 2, r * 2)
    self:markDirty()
end

function FlameJet:update()
    if self.life <= 0 then
        if self:isVisible() then self:setVisible(false) end
        return
    end
    self.life -= 1
    if not self:isVisible() then self:setVisible(true) end
    self:place()
end

-- The same seven expanding rings repeat on a three-tick cycle.
-- Keep the core moving independently so the flame still flickers.
local rings = {}
local function flameRing(i, phase, f, radius)
    local key = phase * 7 + i
    local ring = rings[key]
    if not ring then
        ring = gfx.image.new(40, 40, gfx.kColorClear)
        gfx.pushContext(ring)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(20, 20, radius + 1)
        ditherBlack(0.85 - f * 0.55, gfx.image.kDitherTypeBayer4x4)
        gfx.fillCircleAtPoint(20, 20, radius)
        gfx.popContext()
        rings[key] = ring
    end
    return ring
end

function FlameJet:draw()
    local ammo = self.ammo
    if not ammo then return end
    local r = ammo.range + 8
    local a = rad(self.angle)
    local cx, cy = r, r   -- the muzzle, in the sprite
    local spread = rad(ammo.cone)
    local t = playdate.getCurrentTimeMilliseconds() // 60
    -- puffs of flame along the cone, bigger and thinner further out
    for i = 1, 7 do
        local f = (i + t % 3 / 3) / 7
        local dist = ammo.range * f
        local wob = sin(t * 1.7 + i * 2.1) * spread * 0.6
        local px, py = cx + cos(a + wob) * dist, cy + sin(a + wob) * dist
        local size = 3 + f * 13
        flameRing(i, t % 3, f, size):draw(px - 20, py - 20)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(px + rand(-1, 1), py + rand(-1, 1), size * 0.35)   -- the hot core
    end
    gfx.setColor(gfx.kColorBlack)
    local tx, ty = r + cos(a)*ammo.range, r + sin(a)*ammo.range
    if self.lit then
        gfx.fillCircleAtPoint(tx,ty,6)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(tx,ty,4)
    end
    if self.rising then gfx.drawArc(tx,ty,7,10,290) end
end

-- --------------------------------------------------------------- mortar

local JUG_SPINS <const> = 8

class("MortarJug").extends(gfx.sprite)

function MortarJug:init(x, y, angle, ammo)
    MortarJug.super.init(self)
    self.ammo = ammo
    self.vx, self.vy = ammo.speed * cos(rad(angle)), ammo.speed * sin(rad(angle))
    self.images = turned("MORTAR", JUG_SPINS)
    self.age = 0
    self:setImage(self.images[1])
    self:setZIndex(Z.PROJECTILE)
    self:moveTo(x, y)
    self:add()
end

function MortarJug:update()
    self.age += 1
    self.vy += self.ammo.gravity
    local x, y = self.x + self.vx, self.y + self.vy
    self:moveTo(x, y)
    if self.age % 3 == 0 then self:setImage(self.images[(self.age // 3) % JUG_SPINS + 1]) end
    if self.age % 4 == 0 then Effects.smoke(x, y, 1, 3) end   -- the lit rag
    local found = querySprites(x - 5, y - 6, 10, 12)
    for i = 1, #found do
        local s = found[i]
        if Damage.TARGETS[s.tag] then
            Damage.hit(s, self.ammo.damage)
            self:burst(s)
            return
        elseif s.tag == "wall" or s.tag == "boss" then
            self:burst()
            return
        end
    end
    if isOutOfWorld(x, max(y, 0)) or y > DISPLAY_HEIGHT then self:remove() end
end

function MortarJug:burst(direct)
    local ammo = self.ammo
    Effects.blast(self.x, self.y, ammo.blastSize)
    Sfx.smallBlast()
    Damage.area(self.x, self.y, ammo.splash.radius, ammo.splash.damage, direct)
    -- the moonshine spills and burns on the ground below
    local groundY = Map.current and Map.current:groundY(self.x) or DISPLAY_HEIGHT - 16
    FirePool(self.x, groundY, ammo)
    self:remove()
end

-- A puddle of burning moonshine: troops and jeeps crossing it burn.
class("FirePool").extends(gfx.sprite)

local POOL_H <const> = 16

-- Draw the flames inside their own bitmap. Direct triangle draws at the
-- edge of the screen can give the LCD an inverted update rectangle.
local poolImages = {}
local function poolImage(w, life)
    local frames = poolImages[w]
    if not frames then frames = {} poolImages[w] = frames end
    local t = life >= 30 and (30 + (life - 30) % 9) or life
    if frames[t] then return frames[t] end
    local img = gfx.image.new(w, POOL_H, gfx.kColorClear)
    local fade = min(1, t / 30)
    gfx.pushContext(img)
    -- the puddle
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.5)
    gfx.fillEllipseInRect(0, POOL_H - 4, w, 4)
    gfx.setColor(gfx.kColorBlack)
    gfx.drawEllipseInRect(1, POOL_H - 6, w - 2, 6)
    -- tongues of flame along it
    for i = 0, 5 do
        local fx = 4 + i * (w - 8) / 5
        local h = (5 + ((t * 7 + i * 13) % 9)) * fade
        gfx.setColor(gfx.kColorWhite)
        gfx.fillTriangle(fx - 4, POOL_H - 2, fx + 4, POOL_H - 2, fx + (i % 2 == 0 and 1 or -1), POOL_H - 2 - h - 1)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.7)
        gfx.fillTriangle(fx - 3, POOL_H - 2, fx + 3, POOL_H - 2, fx + (i % 2 == 0 and 1 or -1), POOL_H - 2 - h)
    end
    gfx.setColor(gfx.kColorBlack)
    gfx.popContext()
    frames[t] = img
    return img
end

function FirePool.prepare()
    for t = 1, 38 do poolImage(AMMO_TYPE.MORTAR.poolWidth, t) end
end

function FirePool:init(x, groundY, ammo)
    FirePool.super.init(self)
    self.ammo = ammo
    self.life = ammo.poolFrames
    self.clearsOnLevelChange = true
    Map.current.firePools = Map.current.firePools or {}
    Map.current.firePools[self] = true
    self.w = ammo.poolWidth
    self.groundY = groundY
    self:setImage(poolImage(self.w, self.life))
    self:setCenter(0.5, 1)
    self:setZIndex(Z.PROJECTILE - 1)
    self:moveTo(x, groundY)
    self:add()
end

function FirePool:update()
    self.life -= 1
    if self.life <= 0 then
        Map.current.firePools[self] = nil
        self:remove()
        return
    end
    self:setImage(poolImage(self.w, self.life))
    if self.life % 10 == 0 then
        local found = querySprites(self.x - self.w / 2, self.groundY - 34, self.w, 34)
        for i = 1, #found do
            local s = found[i]
            local tag = s.tag
            if tag == "prop" and (s --[[@as any]]).state == "fat" and not self.popped then
                self.popped = true
                Damage.hit(s, 4, {kind = "pool"})
                Mastery.earn("MORTAR")
                neighbor(s)
            elseif tag == "soldier" or tag == "jeep" or tag == "gunner" then
                Damage.hit(s, 4, {kind = "pool"})
                Damage.burn(s, self.ammo.burnFrames, "swamp")
            end
        end
    end
end

-- ------------------------------------------------------------ lightning

local BOLT_FRAMES <const> = 8

class("LightningBolt").extends(gfx.sprite)

-- points: a flat list of x, y the bolt passes through
function LightningBolt:init(points)
    LightningBolt.super.init(self)
    -- jagged: each leg broken into kinks
    local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
    local pts = {}
    for i = 1, #points - 2, 2 do
        local x1, y1, x2, y2 = points[i], points[i + 1], points[i + 2], points[i + 3]
        local legs = max(2, floor(sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2) / 14))
        for k = 0, legs - 1 do
            local f = k / legs
            local j = k == 0 and 0 or 7
            pts[#pts + 1] = x1 + (x2 - x1) * f + rand(-j, j)
            pts[#pts + 1] = y1 + (y2 - y1) * f + rand(-j, j)
        end
    end
    pts[#pts + 1], pts[#pts + 2] = points[#points - 1], points[#points]
    for i = 1, #pts, 2 do
        left, right = min(left, pts[i]), max(right, pts[i])
        top, bottom = min(top, pts[i + 1]), max(bottom, pts[i + 1])
    end
    left, top = floor(left) - 4, floor(top) - 4
    for i = 1, #pts, 2 do pts[i], pts[i + 1] = pts[i] - left, pts[i + 1] - top end
    self.life = BOLT_FRAMES
    self:setCenter(0, 0)
    -- The bolt only flickers. Rasterize the polyline once inside its own
    -- bounds, so clipped segments never create invalid LCD rectangles.
    local img = gfx.image.new(math.ceil(right) - left + 5, math.ceil(bottom) - top + 5, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(4)
        for i = 1, #pts - 3, 2 do gfx.drawLine(pts[i], pts[i + 1], pts[i + 2], pts[i + 3]) end
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(2)
        for i = 1, #pts - 3, 2 do gfx.drawLine(pts[i], pts[i + 1], pts[i + 2], pts[i + 3]) end
    gfx.popContext()
    self:setImage(img)
    self:moveTo(left, top)
    self:setZIndex(Z.EFFECT)
    self:add()
end

function LightningBolt:update()
    self.life -= 1
    if self.life <= 0 then self:remove() return end
    self:setVisible(self.life % 4 ~= 1)
end

-- the storm caller: the enemy at the aim point (or the nearest in range),
-- then on to the nearest not yet struck, `chain` in all
function MapWeapons.chain(x, y, ammo, aimX, aimY)
    local first = Damage.near(aimX, aimY, 30)[1]
    if first then
        local fx, fy = Damage.center(first)
        if sqrt((fx - x) ^ 2 + (fy - y) ^ 2) > ammo.range then first = nil end
    end
    first = first or Damage.near(x, y, ammo.range)[1]
    local path = {}
    local target, parent = first, {x=x, y=y}
    local struck = {}
    while target do
        local tx, ty = Damage.center(target)
        path[#path+1] = {x=tx, y=ty, target=target, parent=parent}
        struck[target] = true
        if #path == ammo.chain then break end
        target = nil
        local best = math.huge
        for _, node in ipairs(path) do
            for _, s in ipairs(Damage.near(node.x, node.y, ammo.chainRange)) do
                if not struck[s] and Damage.distance[s] < best then
                    target, best, parent = s, Damage.distance[s], node
                end
            end
        end
    end
    return path
end

function MapWeapons.storm(x, y, angle, ammo, aimX, aimY)
    Duets.bolt()
    local path = MapWeapons.chain(x, y, ammo, aimX, aimY)
    if #path == 0 then LightningBolt({x,y,x+cos(rad(angle))*90,y+sin(rad(angle))*90}) end
    local hits, lastLink = 0, nil
    for _, node in ipairs(path) do
        local p, target = node.parent, node.target
        LightningBolt({p.x,p.y,node.x,node.y})
        if Damage.hit(target, ammo.damage, {kind="lightning"}) then
            lastLink = target
            if Damage.isBurning(target) then Mastery.earn(target.burnMap == "swamp" and "jugStorm" or "firestorm",nil,target) end
            hits += 1
            Effects.impact(node.x,node.y)
        end
    end
    if hits >= 3 then Mastery.earn("STORM",nil,lastLink) end
end

-- --------------------------------------------------------------- tractor

local BEAM_LIFE <const> = 3

class("TractorBeam").extends(gfx.sprite)

function TractorBeam:init(gun)
    TractorBeam.super.init(self)
    self.gun = gun
    self.life = 0
    self:setCenter(0, 0)
    self:setZIndex(Z.PROJECTILE)
    self:add()
end

-- each tick: grab what's at the aim point (a helicopter: pulled down; a
-- boss's part: damaged) and show the beam to it
local function grab(x, y, ammo, aimX, aimY)
    local target = nil
    for _, s in ipairs(Damage.near(aimX, aimY, 40)) do
        if s.tag == "helicopter" or s.tag == "bosspart" then
            target = s
            break
        end
    end
    local tx, ty
    if target then
        tx, ty = Damage.center(target)
        if sqrt((tx - x) ^ 2 + (ty - y) ^ 2) > ammo.range then target = nil end
    end
    return target, tx, ty
end

function TractorBeam:tick(x, y, ammo, aimX, aimY)
    self.life = BEAM_LIFE
    local target, tx, ty = grab(x, y, ammo, aimX, aimY)
    if target and target.tag == "helicopter" then
        (target --[[@as Helicopter]]):tractor(ammo.pull)
    elseif target then
        Damage.hit(target, ammo.bossDamage, {kind = "beam"})
    end
    if not target then
        local a = rad(self.gun.angle)
        tx, ty = x + cos(a) * 60, y + sin(a) * 60   -- reaching for nothing
    end
    self.x1, self.y1, self.x2, self.y2 = x, y, tx, ty
    self.locked = target ~= nil
    local left, top = floor(min(x, tx)) - 10, floor(min(y, ty)) - 10
    self.left, self.top = left, top
    self:setSize(math.ceil(abs(tx - x)) + 21, math.ceil(abs(ty - y)) + 21)
    self:moveTo(left, top)
    self:setVisible(true)
    self:markDirty()
end

function TractorBeam:update()
    if self.life <= 0 then
        if self:isVisible() then self:setVisible(false) end
        return
    end
    self.life -= 1
end

function TractorBeam:draw()
    if not self.x1 then return end
    local x1, y1 = self.x1 - self.left, self.y1 - self.top
    local x2, y2 = self.x2 - self.left, self.y2 - self.top
    local dx, dy = x2 - x1, y2 - y1
    local len = max(1, sqrt(dx * dx + dy * dy))
    local nx, ny = -dy / len, dx / len
    local t = playdate.getCurrentTimeMilliseconds() // 50
    -- two wavy strands, and rings travelling down the beam
    for strand = -1, 1, 2 do
        local px, py = x1, y1
        for i = 1, 10 do
            local f = i / 10
            local w = sin(f * 12 + t * 0.8 * strand) * 4 * strand
            local qx, qy = x1 + dx * f + nx * w, y1 + dy * f + ny * w
            gfx.setColor(gfx.kColorWhite)
            gfx.setLineWidth(3)
            gfx.drawLine(px, py, qx, qy)
            gfx.setColor(gfx.kColorBlack)
            gfx.setLineWidth(1)
            gfx.drawLine(px, py, qx, qy)
            px, py = qx, qy
        end
    end
    for k = 0, 2 do
        local f = ((t % 10) / 10 + k / 3) % 1
        local cx, cy = x1 + dx * f, y1 + dy * f
        gfx.setColor(gfx.kColorWhite)
        gfx.fillCircleAtPoint(cx, cy, 4)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawCircleAtPoint(cx, cy, 4)
    end
    if self.locked then
        gfx.drawCircleAtPoint(x2, y2, 8 + t % 3)
    end
end

-- ------------------------------------------------------------- frost mark

local facets = {}
local function frostImage(n)
    if facets[n] then return facets[n] end
    local img = gfx.image.new(40, 22, gfx.kColorClear)
    gfx.pushContext(img)
        for i = 1, n do
            local x, y = 20 + (i - (n+1)/2)*12, 11
            gfx.setColor(gfx.kColorWhite)
            gfx.setLineWidth(3)
            gfx.drawLine(x - 4, y, x + 4, y)
            gfx.drawLine(x, y - 4, x, y + 4)
            gfx.drawLine(x - 3, y - 3, x + 3, y + 3)
            gfx.drawLine(x - 3, y + 3, x + 3, y - 3)
            gfx.setColor(gfx.kColorBlack)
            gfx.setLineWidth(1)
            gfx.drawLine(x - 3, y, x + 3, y)
            gfx.drawLine(x, y - 3, x, y + 3)
        end
    gfx.popContext()
    facets[n] = img
    return img
end

-- snowflakes on a chilled helicopter (the next hit does double)
class("FrostMark").extends(gfx.sprite)

function FrostMark:init(heli)
    FrostMark.super.init(self, frostImage(3))
    self.heli = heli
    self:setZIndex(Z.HELICOPTER + 2)
    self:add()
    self:update()
end

function FrostMark:update()
    local h = self.heli
    if h.exploded or (h.chilledLeft or 0) <= 0 then
        h.frostMark = nil
        self:remove()
        return
    end
    self:moveTo(h.x + h.width / 2, h.y + h.height / 2)
    self:setImage(frostImage(math.ceil(h.chilledLeft / 30)))
end

-- Ask the same geometry used for a shot, without resolving any hits.
function MapWeapons.preview(gun, target)
    local kind = gun.gun.fire
    if kind ~= "storm" and kind ~= "beam" and kind ~= "flame" and kind ~= "rail" then return end
    if target and target.tag == "boss" then target = target:currentTarget() end
    local ammo = AMMO_TYPE[gun.gun.ammoType]
    local tx, ty = gun.targetX, gun.targetY
    local angle = angleTo(gun.x, gun.y, tx, ty)
    local x, y = gun:muzzle(angle)
    if kind == "storm" then
        local path = MapWeapons.chain(x, y, ammo, tx, ty)
        for _, n in ipairs(path) do if n.target == target then return true, #path end end
        return false, #path
    elseif kind == "beam" then
        return target ~= nil and grab(x, y, ammo, tx, ty) == target
    elseif kind == "rail" then
        local first, n = RailShot(x,y,angle,ammo,1,true)
        return first ~= nil and (first == target or n >= 2), nil, n >= 2
    elseif target then
        local cx, cy = Damage.center(target)
        local d = sqrt((cx-x)^2+(cy-y)^2)
        Damage.distance[target] = d
        return d <= ammo.range and inCone(target,x,y,curl(angle),ammo)
    end
end
