import 'library/AnimatedSprite'
import 'gun/minigun'
import 'helicopter/explosion'
import 'helicopter/pilot'
import 'helicopter/patterns'
import 'helicopter/wreck'
import 'helicopter/art'
import 'helicopter/boatart'
import 'helicopter/landerart'
import 'helicopter/hindart'
import 'helicopter/heliarts'
import 'difficulty'

local gfx <const> = playdate.graphics
local easing <const> = playdate.easingFunctions
local min <const> = math.min
local FRAME_MS <const> = 1000 / 30

local HOVER_Y <const> = 0
local OFFSCREEN_Y <const> = -50
local OFFSCREEN_X_OFFSET <const> = 600     -- how far past the player it flies when leaving
local PASS_FRAMES <const> = 50             -- frames to fly in or out
local CRASH_FRAMES <const> = 30
local CRASH_DRIFT_X <const> = 60
local CHILL_FRAMES <const> = 90          -- chilled by the frost cannon this long (3 s)
local TRACTOR_RISE <const> = 0.6         -- px a frame it climbs back once let go

-- full-size gunship, or a smaller, faster, weaker scout
local KINDS <const> = {
    gunship = {scale = 1, health = 1, speed = 1, pilot = true},
    scout = {scale = 0.6, health = 0.5, speed = 1.4, pilot = false},
    -- a heavy rocket gunship (helicopter/hindart): tougher and slower, it
    -- keeps its distance and fires salvos of rockets (Patterns.rockets)
    hind = {scale = 1, health = 1.6, speed = 0.8, pilot = false, art = "hind"},
    -- a small quadcopter, one of a swarm of three (Patterns.swarm): goes
    -- down in a few machine-gun hits at any level (hp: fixed hit points),
    -- flies over water and the moon all the same
    drone = {scale = 0.45, hp = 6, speed = 1.6, pilot = false, art = "drone", alwaysAir = true},
}

-- the new looks (Settings "heliLook"): by kind, then by attack pattern
local function newDesign(kindName, kind, pattern)
    if kind.art then return kind.art end
    if pattern == "bomber" then return "lifter" end
    if pattern == "sniper" then return "recon" end
    return kindName == "scout" and "hornet" or "viper"
end

-- frames in images/helicopter (art faces left; right is the flipped image)
--   1-4 rotor spin, 5 hit flash, 7-11 tilting nose-up, 12 crashing
local LEVEL_IN_LEFT <const> = {7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,7,8,9,10,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11}
local LEVEL_IN_RIGHT <const> = {7,8,9,10,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11,11}

-- A helicopter: a kind (how big and tough) and an attack pattern (how it
-- moves and shoots; see patterns.lua). Common phases:
--   "enter"  swooping in from off screen
--   "hover"  over the player, following them, shooting (hover pattern)
--   "swing"  crossing over the player to hover the other side (hover pattern)
--   "exit"   swooping out the far side
--   "crash"  shot down or harpooned, falling until it explodes
-- Patterns add their own phases ("strafe", "bomb", "aim", ...).
-- On the water (opts.boat) it's a patrol boat instead: the same kinds and
-- patterns, but it stays on the surface, fires from its bow, and sinks.
class("Helicopter").extends(AnimatedSprite)

-- On the moon (opts.lander) it's a lunar lander: it flies just the same,
-- on its thrusters.
-- opts: kind, pattern, level (kills so far), playerX, playerY, boat, lander
function Helicopter:init(opts)
    self.kind = opts.kind or "gunship"
    local kind = KINDS[self.kind]
    self.scale = kind.scale
    self.isBoat = (opts.boat and not kind.alwaysAir) or false
    self.isLander = (opts.lander and not self.isBoat and not kind.alwaysAir) or false
    self.craft = self.isBoat and "boat" or (self.isLander and "lander" or "helicopter")
    -- the design drawn (HeliArts), nil for the original helicopter art
    self.design = nil
    if self.craft == "helicopter" and kind.art ~= "hind"
        and (kind.art or Settings.get("heliLook") == "new") then
        self.design = newDesign(self.kind, kind, opts.pattern)
    end
    local art = self.isBoat and BoatArt.imagetable(kind.scale)
        or (self.isLander and LanderArt.imagetable(kind.scale))
        or (kind.art == "hind" and HindArt.imagetable(kind.scale))
        or (self.design and HeliArts.imagetable(self.design, kind.scale))
        or HeliArt.imagetable(kind.scale)
    Helicopter.super.init(self, art)

    local difficulty = Difficulty.forLevel(opts.level or 0)
    if opts.introductory then difficulty.fireIntervalMS *= 1.5 end
    self.tag = "helicopter"
    self.health = kind.hp or difficulty.health * kind.health
    self.speed = kind.speed
    self.hoverFrames = difficulty.hoverMS / FRAME_MS
    self.exploded = false
    self.frozenFrames = 0
    self.ageFrames = 0
    ---@type fun(heli: Helicopter, cause: string)? set by Game: scores the kill
    self.onDowned = nil
    ---@type fun(heli: Helicopter)? set by Game for gunships: may drop a paratrooper
    self.onDropTrooper = nil
    ---@type AimLine? the sniper's warning line
    self.aimLine = nil
    ---@type any the recon's scope glint, a sprite (patterns.lua)
    self.glint = nil
    self.swarmIndex = opts.swarmIndex or 0   -- (a drone's place in its swarm)
    -- the map weapons' hold on it: chilled by the frost cannon (the next
    -- hit does double), dragged down by the tractor beam
    self.chilledLeft, self.tractorLeft, self.tractorDrop, self.tractorPull = 0, 0, 0, 0
    ---@type any snowflakes on it while chilled (weapons/mapweapons.lua)
    self.frostMark = nil
    ---@type Crate? what the gun aims at instead of the player (a crate it's shooting)
    self.gunTarget = nil
    -- countdowns and counters the attack patterns use (patterns.lua)
    self.hoverLeft, self.snipeLeft, self.waitLeft, self.bombLeft = 0, 0, 0, 0
    self.aimLeft, self.coolLeft, self.shots, self.troopsLeft, self.ringAngle = 0, 0, 0, 0, 0
    self.playerX, self.playerY = opts.playerX or PLAYER_START_X, opts.playerY or PLAYER_START_Y

    -- (the rotor turns every other frame: a new 136 x 75 image each frame
    -- made the Playdate redraw all of it 30 times a second)
    self:addState("fly_left", 1, 4, {loop = true, tickStep = 2})
    self:addState("fly_right", 1, 4, {loop = true, flip = gfx.kImageFlippedX, tickStep = 2})
    self:addState("hit_left", nil, nil, {frames = {5,5}, nextAnimation = "fly_left"})
    self:addState("hit_right", nil, nil, {frames = {5,5}, nextAnimation = "fly_right", flip = gfx.kImageFlippedX})
    self:addState("exit_left", 7, 11, {loop = false})
    self:addState("exit_right", 7, 11, {loop = false, flip = gfx.kImageFlippedX})
    self:addState("enter_left", nil, nil, {frames = LEVEL_IN_LEFT, reverse = true, nextAnimation = "fly_left"})
    self:addState("enter_right", nil, nil, {frames = LEVEL_IN_RIGHT, reverse = true, nextAnimation = "fly_right", flip = gfx.kImageFlippedX})
    if kind.art == "hind" and self.craft == "helicopter" then
        -- its rocket pods lit, about to fire (HindArt frames 13-16)
        self:addState("lit_left", 13, 16, {loop = true, tickStep = 2})
        self:addState("lit_right", 13, 16, {loop = true, flip = gfx.kImageFlippedX, tickStep = 2})
    end
    self:addState("crash_left", 12, 12, {loop = true})
    self:addState("crash_right", 12, 12, {loop = true, flip = gfx.kImageFlippedX})

    self:changeState("fly_right", true)   -- sets the sprite size for the collide rect
    self:setZIndex(Z.HELICOPTER)
    self:setCenter(0, 0)
    if self.isBoat then
        self:setCollideRect(0, 10 * self.scale, self.width, (BoatArt.H - 14) * self.scale)   -- bridge and hull
    else
        self:setCollideRect(0, 5 * self.scale, self.width, self.height - 10 * self.scale)
    end
    self:moveTo(-200, OFFSCREEN_Y)

    local source = opts.boat and "Patrol boat" or (opts.lander and "Lander" or
        (opts.pattern == "sniper" and "Sniper" or (opts.pattern == "strafe" and "Low pass" or "Air fire")))
    local bullet = {source = source, damage = AMMO_TYPE.MINIGUN_BULLET.damage,
        speed = difficulty.bulletSpeed, isPlayerShooting = false}
    local mount = self.isBoat and BoatArt.MOUNT or (self.design and HeliArts.MOUNTS[self.design]) or nil
    self.gun = MiniGun(difficulty.fireIntervalMS, bullet, self.scale, mount)
    -- (the pilot sits in the original art's cockpit; the new designs draw their own)
    ---@type Pilot?
    self.pilot = nil
    if kind.pilot and self.craft == "helicopter" and not self.design then self.pilot = Pilot() end

    self.firstWreck = false
    self.openingPass = opts.openingPass
    self.patternName = opts.pattern or "hover"
    self.pattern = Patterns[self.patternName]
    assert(self.pattern, "unknown attack pattern: " .. tostring(self.patternName))
    self.pattern.start(self)
end

-- the point the player's gun aims at
function Helicopter:aimPoint()
    if self.isBoat then return self.x + self.width / 2, self.y + (BoatArt.WATERLINE - 6) * self.scale end
    return self.x + self.width / 2, self.y
end

-- a boat's y (top) riding on the water's surface
function Helicopter:waterY()
    local physics = Level.current and Level.current.physics
    local surface = physics and physics.surfaceY or Levels.REEF_SURFACE_Y
    return surface - BoatArt.WATERLINE * self.scale
end

function Helicopter:centerX()
    return self.x + self.width / 2
end

-- Plays a state facing the current direction: pose "fly" -> "fly_left"
function Helicopter:showPose(pose)
    self:changeState(pose .. (self.facingLeft and "_left" or "_right"), true)
end

-- frames for a swoop, shorter for faster kinds
function Helicopter:passFrames(frames)
    return (frames or PASS_FRAMES) / self.speed
end

-- Moves from (x1,y1) to (x2,y2) along an easing curve over `frames`, then
-- calls onDone. Advanced by hand in update() (not with timers) so slow-mo
-- can slow it down.
function Helicopter:flyTo(x1, y1, x2, y2, curve, frames, onDone)
    if self.isBoat and self.phase ~= "crash" then
        y1, y2 = self:waterY(), self:waterY()   -- boats keep to the surface
    end
    self.flight = {t = 0, frames = frames, x1 = x1, y1 = y1, dx = x2 - x1, dy = y2 - y1, curve = curve, onDone = onDone}
end

function Helicopter:stopFlying()
    self.flight = nil
end

function Helicopter:isFlying()
    return self.flight ~= nil
end

-- next point along the current flight; finishes it at the end
function Helicopter:advanceFlight()
    local f = self.flight
    f.t = min(f.t + enemyTimeScale(), f.frames)
    local x = f.curve(f.t, f.x1, f.dx, f.frames)
    local y = f.curve(f.t, f.y1, f.dy, f.frames)
    if f.t >= f.frames then
        self.flight = nil
        if f.onDone then f.onDone() end
    end
    return x, y
end

-- ------------------------------------------------------ harpoon tug-of-war

-- average pixels per frame along the current flight (for things it drops)
function Helicopter:velocity()
    local f = self.flight
    if not f then return 0, 0 end
    return f.dx / f.frames * enemyTimeScale(), f.dy / f.frames * enemyTimeScale()
end

-- Swoops in from one side to (x, y) (default: over the player), then calls
-- onArrive.
function Helicopter:enter(fromRight, onArrive, x, y)
    self.phase = "enter"
    self.facingLeft = fromRight
    local startX = fromRight and self.playerX + OFFSCREEN_X_OFFSET or self.playerX - OFFSCREEN_X_OFFSET
    self:showPose("enter")
    self:flyTo(startX, OFFSCREEN_Y, x or self.playerX, y or HOVER_Y, easing.inOutBack, self:passFrames(), onArrive)
end

-- keeps flying the way it faces until off screen, then calls onGone
function Helicopter:exit(onGone)
    self.phase = "exit"
    self.gun:stopShooting()
    local endX = self.facingLeft and self.playerX - OFFSCREEN_X_OFFSET or self.playerX + OFFSCREEN_X_OFFSET
    self:showPose("exit")
    self:flyTo(self.x, self.y, endX, OFFSCREEN_Y, easing.inOutBack, self:passFrames(), onGone)
end

-- Starts the fall. `cause` is "shot", "harpoon" or "crash" (hit by another
-- falling helicopter). Returns false if it was already going down.
function Helicopter:takeDown(cause)
    if self.phase == "crash" or self.exploded then
        return false
    end
    self.phase = "crash"
    self.killCause = cause or "shot"
    self.gun:stopShooting()
    self.gun:setVisible(false)
    if self.aimLine then self.aimLine:hide() end
    self:showPose("crash")
    Sfx.crash()
    local drift = self.facingLeft and -CRASH_DRIFT_X or CRASH_DRIFT_X
    local frames = CRASH_FRAMES
    if self.isBoat then
        drift, frames = drift / 3, CRASH_FRAMES * 2   -- slipping under, bow first
        Effects.blast(self:centerX(), self.y + self.height / 2, 18)
    end
    self:flyTo(self.x, self.y, self.x + drift, DISPLAY_HEIGHT, easing.inQuad, frames, function()
        self:explode()
    end)
    if self.onDowned then self.onDowned(self, self.killCause) end
    return true
end

-- Called by the player's shots. Returns false if the shot should pass
-- through (it's already crashing).
function Helicopter:hit(shot)
    if self.phase == "crash" or self.exploded then
        return false
    end

    local damage = shot.ammo.damage * (shot.damageScale or 1)
    damage *= playerDamageScale()
    -- the frost cannon chills it: the next other hit does double
    if shot.ammo.chill then
        self.chillMotion = Mastery.moving(self) and RunClock.frame + CHILL_FRAMES or nil
        self.chillTick = shot.firedAt or RunClock.frame
        self.chilledLeft = CHILL_FRAMES
        self.frostMark = self.frostMark or FrostMark(self)
    elseif self.chilledLeft > 0 and shot.ammo.kind ~= "burn" and shot.ammo.kind ~= "gas"
        and shot.ammo.kind ~= "splash" and shot.ammo.kind ~= "pool" then
        damage *= 2
        self.chilledLeft = 0
        if self.frostMark then self.frostMark:update() end
        BeatMark(self:centerX(), self.y + self.height/2, "split", 18)
        Mastery.earn("FROST",nil,self)
        if shot.ammo.kind == "return" and shot.ammo.thrown and self.chillTick and self.chillTick >= shot.ammo.thrown then
            Mastery.earn("returnIce", {0, self.chillTick - shot.ammo.thrown, RunClock.frame - shot.ammo.thrown},self)
        elseif shot.ammo.kind == "lightning" then
            Mastery.earn("relay",nil,self)
        elseif shot.ammo == AMMO_TYPE.RAIL then
            Mastery.earn("bell",nil,self)
        end
        self.chillMotion = nil
    end
    self.health -= damage
    Sfx.heliHit()
    if shot.ammo.freezeFrames then
        self.frozenFrames = shot.ammo.freezeFrames   -- stunned (rail gun)
    end

    if self.health <= 0 then
        self:takeDown("shot")
    elseif self.phase == "hover" or self.phase == "swing" or self.phase == "aim" then
        -- no flash while swooping; it's too quick to notice
        if Save.get("reduceShake") or playdate.getReduceFlashing() then
            BeatMark(self:centerX(),self.y+self.height/2,"ring",7)
        else
            self:showPose("hit")
            self.gun:flashHit()
        end
    end
    return true
end

-- onGround: it crashed into the ground (rather than falling off the map),
-- so a gunship leaves a burning wreck behind
function Helicopter:explode(onGround)
    if self.exploded then return end
    self.exploded = true
    if self.isBoat then
        -- gone down on the reef: a burst and a rush of bubbles
        local cx, cy = self.x + self.width / 2, self.y + self.height / 2
        Effects.blast(cx, cy, 20)
        for _ = 1, 6 do Effects.bubble(cx + math.random(-20, 20), cy + math.random(-6, 6)) end
    elseif self.kind == "gunship" then
        Explosion(self.x, self.y, self.facingLeft)
        if onGround and not self.isLander then
            self.wreck = Wreck(self.x + self.width / 2, self.y + self.height - 5, "gunship", self.firstWreck)
        end
    else
        Effects.blast(self.x + self.width / 2, self.y + self.height / 2, 24)
    end
    Sfx.explosion()
    self:removeParts()
end

function Helicopter:removeParts()
    self:stopFlying()
    self.gun:remove()
    if self.pilot then self.pilot:remove() end
    if self.aimLine then self.aimLine:remove() end
    if self.glint then self.glint:remove() end
    self:remove()
end

function Helicopter:setTarget(playerX, playerY)
    self.playerX, self.playerY = playerX, playerY
end

function Helicopter:isFrozen()
    return self.frozenFrames > 0
end

-- Dragged down by the tractor beam (or climbing back up once let go: the
-- drop is added to wherever its flight puts it). Brought down to the
-- ground, it's wrecked. Returns true when that took it down.
function Helicopter:updateTractor()
    local delta
    if self.tractorLeft > 0 then
        self.tractorLeft -= 1
        delta = self.tractorPull
        if self.ageFrames % 6 == 0 then Effects.smoke(self:centerX() + math.random(-20, 20), self.y + self.height, 1, 3) end
    else
        delta = -math.min(self.tractorDrop, TRACTOR_RISE)
    end
    local old = self.tractorDrift or 0
    local steer = self.tractorLeft > 0 and Player.current and clamp(Player.current.vx / 100,-1.5,1.5) or 0
    self.tractorDrift = clamp(old + steer, -36, 36)
    if self.tractorDrop + delta <= 0 then self.tractorDrift = 0 end
    if self.tractorDrift ~= old then self:moveBy(self.tractorDrift - old, 0) end
    self.rising = delta < 0
    self.tractorDrop += delta
    if not self:isFlying() then self:moveTo(self.x, self.y + delta) end
    local ground = Map.current and Map.current:groundY(self:centerX()) or DISPLAY_HEIGHT - 16
    if self.y + self.height * 0.75 >= ground then
        self.tractorLeft, self.tractorDrop = 0, 0
        if self.chilledLeft > 0 then
            self.chilledLeft = 0
            Mastery.earn("coldMoon",nil,self)
        end
        if Level.current and Level.current.landingX and math.abs(self:centerX() - Level.current.landingX) <= 24 then
            Mastery.earn("TRACTOR",nil,self)
            if math.abs(self:centerX() - Level.current.landingX) <= 5 then Mastery.earn("lunar",nil,self) end
        end
        self:takeDown("tractor")
        Effects.blast(self:centerX(), self.y + self.height * 0.6, 20)
        return true
    end
    return false
end

-- the tractor beam has it (TractorBeam:tick, each tick it's held on it):
-- pulled down `pull` px a frame for a moment
function Helicopter:tractor(pull)
    if self.phase == "crash" or self.exploded then return end
    self.rising,self.rebounded=false,false
    self.tractorLeft, self.tractorPull = 4, pull
end

function Helicopter:update()
    if self.chilledLeft > 0 then self.chilledLeft -= 1 end
    -- stunned: hang in the air, rotor and gun stopped
    self.gun.paused = self.frozenFrames > 0 or self.tractorLeft > 0
    if self.frozenFrames > 0 then
        self.frozenFrames -= 1
        return
    end
    self.ageFrames += 1

    local timing = Debug.perfDeep
    local t = timing and Perf.clock()
    if self:isFlying() then
        local x, y = self:advanceFlight()
        if self.exploded then return end   -- the crash finished this frame
        if self.phase == "crash" then
            local _, _, collisions, count = self:moveWithCollisions(x, y)
            for i = 1, count do
                local other = collisions[i].other
                if other.tag == "wall" then
                    self:explode(true)
                    return
                elseif other.tag == "helicopter" and other ~= self then
                    other:takeDown("crash")   -- the falling wreck takes it down too
                end
            end
        else
            self:moveTo(x + (self.tractorDrift or 0), y + self.tractorDrop)
        end
    end
    if self.phase ~= "crash" and (self.tractorLeft > 0 or self.tractorDrop > 0) and self:updateTractor() then
        return
    end

    if timing then Perf.since("Helicopter.flight", t) end
    if timing then t = Perf.clock() end
    if self.phase ~= "crash" then
        self.pattern.update(self)
    end
    if timing then Perf.since("Helicopter.pattern", t) end
    if self.exploded then return end

    -- the gun aims at the player unless the pattern picked something else
    local tx, ty = self.playerX, self.playerY
    if self.gunTarget then tx, ty = self.gunTarget.x, self.gunTarget.y end
    if timing then t = Perf.clock() end
    self.gun:track(self.x, self.y, self.facingLeft, self.phase == "exit", tx, ty)
    if timing then Perf.since("Helicopter.gunAim", t) end
    if timing then t = Perf.clock() end
    updateEnemyAnimation(self)
    if timing then Perf.since("Helicopter.anim", t) end
    if timing then t = Perf.clock() end
    if self.pilot then
        -- the pilot only fits the level art (frames 1-5), not the tilted swoops
        -- (frame 0 means a one-shot animation ended and left its last, tilted frame up)
        local frame = self:getCurrentFrameIndex()
        self.pilot:follow(self, self.phase ~= "crash" and frame ~= nil and frame >= 1 and frame <= 5)
    end
    if timing then Perf.since("Helicopter.pilot", t) end
end

-- a constant, not a function: no Lua call for each thing it touches
Helicopter.collisionResponse = gfx.sprite.kCollisionTypeOverlap

-- removes the helicopter without exploding (used when restarting)
function Helicopter:destroy()
    self:removeParts()
end
