import 'ammo/bullet'
import 'ammo/projectile'
import 'ammo/spear'
import 'ammo/railshot'
import 'weapons/mapweapons'
import 'library/AnimatedSprite'
import 'crank'
import 'effects'
import 'settings'

local gfx <const> = playdate.graphics
local cos <const>, sin <const>, rad <const>, floor <const> = math.cos, math.sin, math.rad, math.floor
local now <const> = RunClock.now

-- rotating a sprite is costly, so the angle is snapped to this many degrees
-- and the sprite is only re-rotated when the snapped angle changes
local ROTATION_STEP <const> = 4   -- (re-rotated only when the snapped angle changes: AnimatedSprite:setTurn)
local LOB_AIM_DROP <const> = 30        -- lobs aim this far below the target's top
local MAX_EXTRA_DAMAGE <const> = 1     -- full charge doubles the damage
-- gatling (machine gun with the crank out): the crank spins the barrels
local GATLING_HEAT <const> = 1 / 60    -- heat per frame spun too fast (2 s to jam)
local GATLING_COOL <const> = 1 / 45    -- cooling per frame otherwise
local GATLING_JAM_FRAMES <const> = 45  -- jammed this long after overheating
local GATLING_MAX_PER_FRAME <const> = 2
local GATLING_SPREAD <const> = 3       -- degrees of jitter

-- The gun the player holds. It auto-aims at the nearest enemy and fires
-- while B is held, as fast as the gun's reloadTime allows.
-- (Game picks the target and leads it: Game:updateAim.)
--
-- Gatling (Settings "gatling", guns with gatling = true): with the crank
-- out the crank spins the barrels; each Settings.gatlingDegreesPerShot of
-- turning fires a round. Spinning faster than gatlingOverheat heats it up
-- until it jams. The reload bar shows the heat. With the crank still, B
-- fires it as usual.
class("AnimatedGun").extends(AnimatedSprite)

function AnimatedGun:init(gun)
    local sheet, muzzleInset, look = gunSheet(gun)
    AnimatedGun.super.init(self, sheet)

    self.pairUntil, self.lastSide, self.lastHit = nil,nil,nil
    self.onSpend = nil
    self.gun = gun   -- inventory entry: a GUN_TYPE copy with its own ammo count
    self.hold = look or gun   -- where it's held (xOffset etc.): the look's own, or the gun's
    self.kick = look and look.kick   -- a jolt of the screen when it fires
    -- the barrel points along the aim angle, ending at the image's edge
    -- (or muzzleInset in from it)
    self.muzzleDistance = self.imagetable[1]:getSize() / 2 - muzzleInset
    self.reloadMS = gun.reloadTime * 1000
    self.lastShotMS = gun.lastShotMS
    self.turnDegrees, self.turns, self.burst, self.beatUntil = 0, 0, 0, -1
    self.queueUntil = nil
    self.triggerHeld = false
    self.angle = 270
    self.shownAngle = nil
    self.flipped = false
    self.targetX, self.targetY = 0, 0
    self.heat, self.jamLeft, self.spinShots, self.spin = gun.heat or 0, gun.jamLeft or 0, 0, 0

    local away = math.max(0, RunClock.frame - (gun.stowedAt or RunClock.frame))
    self.heat = math.max(0, self.heat - away * GATLING_COOL)
    self.jamLeft = math.max(0, self.jamLeft - away)
    self.wasHeld, self.buttonPace = false, false

    self:addState("fire", nil, nil, {frames = gun.framesNormal, loop = false, nextAnimation = "reloading"})
    self:addState("fire_flipped", nil, nil, {frames = gun.framesFlipped, loop = false, nextAnimation = "reloading_flipped"})
    self:addState("ready", gun.framesIdleReloaded, gun.framesIdleReloaded)
    self:addState("ready_flipped", gun.framesIdleReloadedFlipped, gun.framesIdleReloadedFlipped)
    self:addState("reloading", gun.framesIdleNotReloaded, gun.framesIdleNotReloaded)
    self:addState("reloading_flipped", gun.framesIdleNotReloadedFlipped, gun.framesIdleNotReloadedFlipped)
    -- the new guns are drawn in front of the player (the old art hid behind)
    self:setZIndex(look and look.setting == "weaponLook" and Z.GUN + 1 or Z.GUN)
    self:showPose("ready")
end

-- pose is "fire", "ready" or "reloading"; picks the variant facing the right way
function AnimatedGun:showPose(pose)
    self.pose = pose
    self:changeState(self.flipped and pose .. "_flipped" or pose, true)
end

-- Called every frame by Game with the player's feet and the point to aim
-- at (the nearest helicopter).
function AnimatedGun:track(playerX, playerY, targetX, targetY)
    self.targetX, self.targetY = targetX, targetY
    local hold = self.hold
    self:moveTo(
        playerX + hold.xOffsetFixed + hold.xOffset * cos(rad(self.angle)),
        playerY + hold.yOffsetFixed + hold.yOffset * sin(rad(self.angle))
    )
end

function AnimatedGun:gatling()
    return self.gun.gatling and not Crank.docked and Settings.on("gatling")
end

-- the crank spins the barrels: rounds come out as fast as it turns
function AnimatedGun:updateGatling()
    local turned = Crank.focus == "spin" and math.abs(Crank.change) or 0
    self.spin = self.spin * 0.7 + turned * 0.3   -- smoothed, so one jerk doesn't jam it
    if self.jamLeft > 0 then
        self.jamLeft -= 1
        self.heat = self.jamLeft / GATLING_JAM_FRAMES
        if self.jamLeft % 5 == 0 then Effects.smoke(self:muzzle()) end
        return
    end
    if turned >= 3 then
        if not self.lastTurn or RunClock.frame-self.lastTurn>8 then self.turns,self.turnDegrees=0,0 end
        self.lastTurn = RunClock.frame
        self.turnDegrees += turned
        if self.turnDegrees>=360 then
            self.turnDegrees -= 360
            self.turns = self.turns%3+1
            self.beatUntil = RunClock.frame+32
            Music.accent(self.turns)
        end
    end
    local limit = Settings.get("gatlingOverheat")
    if limit ~= "never" and self.spin > limit then
        self.heat += GATLING_HEAT
    else
        self.heat = math.max(0, self.heat - GATLING_COOL)
    end
    if self.heat >= 0.8 and self.heat < 1 and turned >= 3 then
        self.hotTicks = (self.hotTicks or 0) + 1
        if self.hotTicks == 1 then Music.cue(523) end
        if self.hotTicks == 3 then Music.cue(659) end
        if self.hotTicks == 6 then Mastery.earn("MACHINE_GUN") end
    else
        self.hotTicks = 0
    end
    if self.heat >= 1 then
        self.heat, self.jamLeft, self.spinShots = 1, GATLING_JAM_FRAMES, 0
        local mx, my = self:muzzle()
        Popup(mx, my - 20, {"JAMMED!"})
        Effects.smoke(mx, my, 4, 8)
        return
    end
    if self.heat > 0.6 and self.spin > 0 and Crank.change ~= 0 and (now() // 100) % 2 == 0 then
        Effects.smoke(self:muzzle())   -- running hot
    end

    -- One firing phase shared by both inputs. A ready press spends the
    -- first shot immediately. Rotation only replaces a slower cadence.
    local held = self.triggerHeld
    if not held and Settings.get("gatling") == "crank+B" then
        self.spinShots, self.wasHeld = 0, false
        return
    end
    local rotation = turned >= 3 and turned / Settings.get("gatlingDegreesPerShot") or 0
    local base = held and 1000 / (30 * self.reloadMS) or 0
    self.buttonPace = held and base >= rotation
    local pressed = held and not self.wasHeld
    local ready = pressed and self:canFire()
    if pressed and not ready and self.lastShotMS then
        -- Carry elapsed cooldown when undocking or tapping during reload.
        local elapsed=(now()-self.lastShotMS)/self.reloadMS
        self.spinShots=math.max(self.spinShots,elapsed-base)
    end
    self.wasHeld = held
    if ready then
        self.spinShots = math.max(1, self.spinShots + rotation)
    else
        self.spinShots += math.max(rotation, base)
    end
    local fired = 0
    while self.spinShots >= 0.999999 and fired < GATLING_MAX_PER_FRAME do
        self.spinShots = math.max(0, self.spinShots - 1)
        fired += 1
        local jitter = not self.buttonPace and (Rngs.spread:random() * 2 - 1) * GATLING_SPREAD or 0
        self:fire(0, jitter)
        self.lastShotMS = now()
    end
    self.spinShots = self.spinShots % 1
end

function AnimatedGun:update()
    local ammo = AMMO_TYPE[self.gun.ammoType]
    if ammo.gravity then
        -- lobbed shots: tilt up so the arc lands on the target's body
        -- (a little below the aim point, which is its top edge)
        self.angle = ballisticAngle(self.x, self.y, self.targetX, self.targetY + LOB_AIM_DROP, ammo.speed, ammo.gravity)
    else
        self.angle = angleTo(self.x, self.y, self.targetX, self.targetY)
    end

    -- face left when aiming into the left half of the circle
    local flipped = self.angle > 90 and self.angle < 270
    if flipped ~= self.flipped then
        self.flipped = flipped
        self:showPose(self:canFire() and "ready" or "reloading")
    end

    local busy = Debug.game and Debug.game.busy
    local step = busy and 8 or ROTATION_STEP
    local snapped = floor(self.angle / step + 0.5) * step
    if snapped ~= self.shownAngle then
        self.shownAngle = snapped
        self:setTurn(snapped)
    end

    local gatling = self:gatling()
    if self.gun.gatling and not gatling then
        self.heat = math.max(0, self.heat - GATLING_COOL)
        self.jamLeft = math.max(0, self.jamLeft - 1)
        self.wasHeld, self.spinShots, self.spin = false, 0, 0
        self.hotTicks = 0
    end
    if gatling then
        self:updateGatling()
    elseif self.triggerHeld and self.gun.shotsPerFrame then
        -- Start a volley once. Every extra round consumes its own spread
        -- sample in order, but shares the origin, pose and sound.
        local gun, angle, rng = self.gun, self.angle, Rngs.spread
        local spray = gun.spray
        self:fire(nil, (rng:random() * 2 - 1) * spray)
        local x, y = self.burstX, self.burstY
        for round = 2, gun.shotsPerFrame do
            Bullet.vehicle(x, y, angle + (rng:random() * 2 - 1) * spray, ammo)
        end
    elseif self.triggerHeld and self:canFire() then
        self:fire()
    end
    if self.pose ~= "ready" and not self.triggerHeld and self:canFire() then
        self:showPose("ready")
    end


    -- idle poses are a single still frame; only the firing pose animates
    -- During sustained vehicle fire keep the firing pose while under
    -- load. Aim, shot timing and the release pose still update every tick.
    if self.pose == "fire" and not (busy and self.triggerHeld and self.gun.vehicleOnly) then
        self:updateAnimation()
    end
end

-- where shots come out: the barrel tip, rotated with the gun
function AnimatedGun:muzzle(angle)
    local a = rad(angle or self.angle)
    return self.x + self.muzzleDistance * cos(a), self.y + self.muzzleDistance * sin(a)
end

function AnimatedGun:setTriggerHeld(held)
    self.triggerHeld = held
end

function AnimatedGun:canFire()
    local gun = self.gun
    -- a map weapon with its ammo used up waits for it to refill
    if gun.maxAmmo and gun.ammo < (gun.ammoPerShot or 1) and not PERKS.INFINITE_AMMO:isActive()
        and not Debug.infiniteAmmo then
        return false
    end
    return not self.lastShotMS or now() - self.lastShotMS >= self.reloadMS
end

-- Called when the last round is fired; Game swaps to the next gun.
function AnimatedGun:setOutOfAmmoCallback(callback)
    self.onOutOfAmmo = callback
end

-- charge: 0..1, extra damage (nothing charges shots now: always 0).
-- jitter: degrees added to this shot's angle (the gatling's spray)
function AnimatedGun:fire(charge, jitter)
    self.queueUntil = nil
    -- while the trigger is held, schedule from the previous shot so the
    -- fire rate doesn't drift down to the frame rate
    local t = now()
    if self.lastShotMS and t - self.lastShotMS < self.reloadMS * 2 then
        self.lastShotMS += self.reloadMS
    else
        self.lastShotMS = t
    end

    if self.currentState ~= "fire" and self.currentState ~= "fire_flipped" then self:showPose("fire") end
    local mx, my = self:muzzle()
    if self.gun.vehicleOnly then self.burstX, self.burstY = mx, my end
    self:spawnShot(mx, my, self.angle + (jitter or 0), charge or 0)
    Sfx.gun(self.gun.sound)
    if self.kick then Effects.shake(self.kick + 2, self.kick) end

    local gun = self.gun
    if not gun.infinite and not PERKS.INFINITE_AMMO:isActive() and not Debug.infiniteAmmo then
        gun.ammo = math.max(0, gun.ammo - (gun.ammoPerShot or 1))
        if self.onSpend then self.onSpend() end
        -- (a map weapon never runs out for good: it refills, Inventory:update)
        if gun.ammo <= 0 and self.onOutOfAmmo and not gun.maxAmmo then
            self.onOutOfAmmo()
        end
    end
end

-- Count connected starter shots. A miss, long pause or swap starts over.
function AnimatedGun:connect()
    if RunClock.frame>(self.burstUntil or 0) then self.burst=0 end
    self.burst,self.burstUntil = self.burst+1,RunClock.frame+15
    if self.burst==3 then
        self.beatUntil,self.turns = RunClock.frame+15,3
        if RunClock.frame>=(self.accentUntil or 0) then
            Music.accent(3)
            self.accentUntil=RunClock.frame+36
        end
        self.burst=0
    end
end

function AnimatedGun:spawnShot(x, y, angle, charge)
    local kind = self.gun.fire
    local ammo = AMMO_TYPE[self.gun.ammoType]
    local damageScale = 1 + (charge or 0) * MAX_EXTRA_DAMAGE

    if kind == "single" then
        if self.gun.vehicleOnly then return Bullet.vehicle(x, y, angle, ammo) end
        local shot = Bullet(x, y, angle, ammo)
        shot.starter = self.gun.name == "MACHINE_GUN"
        if shot.starter and self.triggerHeld and (not self:gatling() or self.buttonPace) then shot.burstGun=self end
    elseif kind == "dual" then
        -- two barrels side by side, taking turns (one bullet a shot hitting
        -- twice as hard: half the sprites of firing both at once)
        self.barrel = -(self.barrel or 1)
        local side = self.barrel * 2
        local shot = Bullet(x - sin(rad(angle)) * side, y + cos(rad(angle)) * side, angle, ammo)
        shot.pair, shot.side = self, self.barrel
    elseif kind == "spread" then
        local middle = (ammo.pelletsPerShot+1)//2
        local volley = {hits = {}, majority = ammo.pelletsPerShot // 2 + 1}
        for i = 1, ammo.pelletsPerShot do
            local pellet = Bullet(x, y, angle - 25 + i * 4, ammo)
            pellet.volley = volley
            if i==middle then pellet.centerPellet=true end
        end
    elseif kind == "rail" then
        RailShot(x, y, angle, ammo, damageScale)
    elseif kind == "spear" then
        Spear(self, x, y, angle, ammo)
    elseif kind == "boomerang" then
        local d = math.sqrt((self.targetX - x) ^ 2 + (self.targetY - y) ^ 2)
        Boomerang(self.gun, x, y, angle, ammo, d)
    elseif kind == "torpedo" then
        HomingTorpedo(x, y, angle, ammo)
    elseif kind == "mortar" then
        MortarJug(x, y, angle, ammo)
    elseif kind == "flame" then
        self.flameJet = self.flameJet or FlameJet(self)
        self.flameJet:tick(x, y, angle, ammo)
    elseif kind == "storm" then
        MapWeapons.storm(x, y, angle, ammo, self.targetX, self.targetY)
    elseif kind == "beam" then
        self.beam = self.beam or TractorBeam(self)
        self.beam:tick(x, y, ammo, self.targetX, self.targetY)
    else
        local shot = Projectile(x, y, angle, ammo)
        shot.damageScale, shot.charge = damageScale, charge
    end
end

-- 0 when ready to fire, otherwise percent of the reload completed (while
-- charging: how charged it is)
function AnimatedGun:getReloadProgress()
    if self:gatling() or self.heat > 0 then
        return self.heat * 100   -- the gatling shows its heat instead
    end
    if self:canFire() then return 0 end
    -- The slower of reload and ammo regeneration determines readiness.
    -- Boomerangs return by hand and have no timed regeneration.
    local gun = self.gun
    local progress = self.lastShotMS and math.min(100, (now() - self.lastShotMS) / self.reloadMS * 100) or 100
    if gun.maxAmmo and gun.ammo < (gun.ammoPerShot or 1) then
        if not gun.regen then return 0 end
        return math.min(progress, 100 * gun.ammo / (gun.ammoPerShot or 1))
    end
    return progress
end

function AnimatedGun:remove()
    self.gun.stowedAt = RunClock.frame
    self.gun.lastShotMS = self.lastShotMS
    self.gun.heat, self.gun.jamLeft = self.heat, self.jamLeft
    if self.flameJet then self.flameJet:remove() end
    if self.beam then self.beam:remove() end
    AnimatedGun.super.remove(self)
end
