import 'helicopter/bomb'
import 'settings'

-- Attack patterns. Each is {start(heli), update(heli)}: start runs once
-- when the helicopter spawns, update every frame (except while crashing or
-- stunned). They drive the helicopter through flyTo/enter/exit and its gun.
-- Tactical randomness has its own stream, independent of which
-- helicopter comes next is seeded (see director.lua).

local gfx <const> = playdate.graphics
local easing <const> = playdate.easingFunctions
local abs <const> = math.abs
local function rand(a, b) return Rngs.tactics:random(a, b) end

local FOLLOW_MAX_DISTANCE_X <const> = 150  -- hover re-centers over the player beyond this
local CRATE_SNIPE_RANGE <const> = 260      -- hover shoots at landed crates this close
local CRATE_SNIPE_FRAMES <const> = 45
local SWING_X <const> = 110                -- "swing over": hovers again this far the other side of the player
local SWING_FRAMES <const> = 40

Patterns = {}

-- Settings "heliStyle" hover: hovering over you is what they mostly do (so
-- you can hit them); now and then they fly off, or make a run (strafers,
-- bombers), and come back to hover. classic: the old patterns, always on
-- the move.
local FLY_OFF_CHANCE <const> = 0.25   -- after a hover, the odds it leaves for a while

local function hoverStyle()
    return Settings.get("heliStyle") == "hover"
end

local function hoverTime(heli)
    return heli.hoverFrames * Settings.get("heliHover")
end

local function rightSide()
    return rand(2) == 1
end

-- ------------------------------------------------------------------ hover
-- Swoop in, hover over the player shooting, then (Settings "heliLeave")
-- swoop out the far side and come back from there, or swing over to the
-- other side of the player and keep at it. Settings "heliHover" makes the
-- hover last longer. Now and then it shoots at a crate lying on the ground
-- instead.

-- swinging: true when it only crossed over (no new paratrooper)
local function hoverArrive(heli, swinging)
    heli.phase = "hover"
    heli.hoverLeft = heli.hoverFrames * Settings.get("heliHover")
    heli.gun:startShooting()
    -- sometimes drops a paratrooper (Game decides if it's allowed)
    if not swinging and heli.onDropTrooper and rand() < 0.5 then
        heli.onDropTrooper(heli)
    end
end

-- across to the other side of the player, still on screen and shooting
local function swingOver(heli)
    heli.gunTarget = nil
    local half = heli.width / 2
    local side = heli:centerX() >= heli.playerX and -1 or 1
    local x = clamp(heli.playerX + side * SWING_X - half, 0, WORLD_MAX_X - heli.width)
    heli.phase = "swing"
    heli.facingLeft = side < 0
    heli:showPose("fly")
    heli:flyTo(heli.x, heli.y, x, heli.y, easing.inOutQuad, heli:passFrames(SWING_FRAMES), function()
        hoverArrive(heli, true)
    end)
end

local function hoverEnter(heli, fromRight)
    heli:enter(fromRight, function() hoverArrive(heli) end)
end

local function nearbyCrate(heli)
    local cx = heli:centerX()
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        local crate = s --[[@as Crate]]
        if s.tag == "crate" and crate.landed and abs(s.x - cx) < CRATE_SNIPE_RANGE then
            return crate
        end
    end
end

Patterns.hover = {
    start = function(heli)
        hoverEnter(heli, rightSide())
    end,
    update = function(heli)
        if heli.phase ~= "hover" then return end
        heli.hoverLeft -= enemyTimeScale()

        -- shoot at a crate for a moment, then back to the player
        if heli.gunTarget then
            heli.snipeLeft -= 1
            if heli.snipeLeft <= 0 or not heli.gunTarget.landed then heli.gunTarget = nil end
        elseif rand() < 0.006 then
            local crate = nearbyCrate(heli)
            if crate then heli.gunTarget, heli.snipeLeft = crate, CRATE_SNIPE_FRAMES end
        end

        if heli:isFlying() then return end
        if heli.hoverLeft <= 0 and hoverStyle() then
            -- mostly it just stays; now and then it flies off and comes back
            if rand() < FLY_OFF_CHANCE then
                heli.gunTarget = nil
                local leftward = heli.facingLeft
                heli:exit(function() hoverEnter(heli, not leftward) end)
            else
                heli.hoverLeft = hoverTime(heli)
            end
        elseif heli.hoverLeft <= 0 and Settings.get("heliLeave") == "swing over" then
            swingOver(heli)
        elseif heli.hoverLeft <= 0 then
            heli.gunTarget = nil
            local leftward = heli.facingLeft
            heli:exit(function() hoverEnter(heli, not leftward) end)
        elseif abs(heli.x - heli.playerX) > FOLLOW_MAX_DISTANCE_X then
            heli:flyTo(heli.x, heli.y, heli.playerX, 0, easing.linear, heli:passFrames())
        end
    end,
}

-- --------------------------------------------------------- hover spells
-- (Settings "heliStyle" hover) Strafers and bombers fly in and hover over
-- you, shooting, for a good while between their runs. hoverSpell flies in
-- from that side, hovers, then flies off and calls onDone off screen.

local function hoverSpell(heli, fromRight, onDone)
    heli.spellDone = onDone
    heli.gun:setFixedAngle(nil)
    heli:enter(fromRight, function()
        heli.phase = "spell"
        heli.hoverLeft = hoverTime(heli)
        heli.gun:startShooting()
    end)
end

-- the spell's part of a pattern's update: true while it's on (the pattern
-- waits), false otherwise
local function updateSpell(heli)
    if not heli.spellDone then return false end
    if heli.phase ~= "spell" or heli:isFlying() then return true end
    heli.hoverLeft -= enemyTimeScale()
    if heli.hoverLeft <= 0 then
        local done = heli.spellDone
        heli.spellDone = nil
        local leftward = heli.facingLeft
        heli:exit(function() done(leftward) end)
    elseif abs(heli.x - heli.playerX) > FOLLOW_MAX_DISTANCE_X then
        heli:flyTo(heli.x, heli.y, heli.playerX, 0, easing.linear, heli:passFrames())
    end
    return true
end

-- ----------------------------------------------------------------- strafe
-- Fast, low passes across the whole level, spraying a line of bullets
-- ahead of itself, then back the other way.

local STRAFE_Y <const> = 45
local STRAFE_FRAMES <const> = 75
local STRAFE_FIRE_EVERY <const> = 5        -- frames between shots
local STRAFE_DIVE_ANGLE <const> = 50       -- degrees below horizontal
local STRAFE_GAP_FRAMES <const> = 45       -- off screen between passes

local function strafePass(heli, fromRight)
    heli.phase = "strafe"
    heli.facingLeft = fromRight
    heli:showPose("fly")
    local reach = heli.openingPass and 255 or 480
    local startX = fromRight and heli.playerX + reach or heli.playerX - reach - heli.width
    local endX = fromRight and heli.playerX - reach - heli.width or heli.playerX + reach
    -- shoot forward and down: 130 = down-left, 50 = down-right
    heli.gun:setFixedAngle(fromRight and 180 - STRAFE_DIVE_ANGLE or STRAFE_DIVE_ANGLE)
    heli.gun:startShooting(heli.openingPass and 9 or STRAFE_FIRE_EVERY)
    heli:flyTo(startX, STRAFE_Y, endX, STRAFE_Y, easing.linear, heli:passFrames(STRAFE_FRAMES), function()
        heli.phase = "regroup"
        heli.gun:stopShooting()
        heli.waitLeft = heli.openingPass and 10 or STRAFE_GAP_FRAMES
    end)
end

-- (hover style) hover a while, then a run from the side it left by
local function strafeSpell(heli, fromRight)
    hoverSpell(heli, fromRight, function(leftward) strafePass(heli, not leftward) end)
end

Patterns.strafe = {
    start = function(heli)
        if hoverStyle() and not heli.openingPass then strafeSpell(heli, rightSide()) else strafePass(heli, rightSide()) end
    end,
    update = function(heli)
        if updateSpell(heli) then return end
        if heli.phase == "regroup" and not heli:isFlying() then
            heli.waitLeft -= enemyTimeScale()
            if heli.waitLeft <= 0 then
                -- back in to hover (hover style), or straight round for another run
                if hoverStyle() then
                    strafeSpell(heli, not heli.facingLeft)
                else
                    strafePass(heli, not heli.facingLeft)   -- turn around
                end
            end
        end
    end,
}

-- ----------------------------------------------------------------- bomber
-- Flies high and slow across the player, dropping bombs to dodge. Its gun
-- stays quiet.

local BOMBER_Y <const> = -20
local BOMBER_FRAMES <const> = 150
local BOMB_EVERY <const> = 9               -- frames between bombs in a stick
local BOMB_RANGE_X <const> = 60            -- drops while bombs would land this close

local function bomberPass(heli, fromRight)
    heli.phase = "bomb"
    heli.facingLeft = fromRight
    heli.bombLeft = 0
    heli.troopsLeft = rand() < 0.4 and 2 or 0
    heli.gun:stopShooting()
    heli:showPose("fly")
    local reach = 420
    local startX = fromRight and heli.playerX + reach or heli.playerX - reach - heli.width
    local endX = fromRight and heli.playerX - reach - heli.width or heli.playerX + reach
    heli:flyTo(startX, BOMBER_Y, endX, BOMBER_Y, easing.linear, heli:passFrames(BOMBER_FRAMES), function()
        heli.phase = "regroup"
        heli.waitLeft = 30
    end)
end

local function bomberSpell(heli, fromRight)
    hoverSpell(heli, fromRight, function(leftward) bomberPass(heli, not leftward) end)
end

Patterns.bomber = {
    start = function(heli)
        if hoverStyle() then bomberSpell(heli, rightSide()) else bomberPass(heli, rightSide()) end
    end,
    update = function(heli)
        if updateSpell(heli) then return end
        if heli.phase == "bomb" then
            heli.bombLeft -= enemyTimeScale()
            -- lead the target: drop a stick of bombs that lands across the player
            local scale = enemyTimeScale()
            if scale == 0 then return end   -- frozen (debug)
            local vx = heli:velocity() / scale
            local dropY = heli.y + heli.height * 0.85
            local landX = Bomb.landingX(heli:centerX(), dropY, vx)
            if heli.bombLeft <= 0 and abs(landX - heli.playerX) < BOMB_RANGE_X then
                Bomb(heli:centerX(), dropY, vx * enemyTimeScale())
                heli.bombLeft = BOMB_EVERY
            end
            -- the twin-rotor lifter unloads two paratroopers off its ramp
            -- as it passes over you (now and then)
            if heli.design == "lifter" and heli.onDropTrooper and heli.troopsLeft > 0
                and abs(heli:centerX() - heli.playerX) < 30 + (2 - heli.troopsLeft) * 40 then
                heli.troopsLeft -= 1
                heli.onDropTrooper(heli)
            end
        elseif heli.phase == "regroup" and not heli:isFlying() then
            heli.waitLeft -= enemyTimeScale()
            if heli.waitLeft <= 0 then
                if hoverStyle() then bomberSpell(heli, not heli.facingLeft) else bomberPass(heli, not heli.facingLeft) end
            end
        end
    end,
}

-- ----------------------------------------------------------------- sniper
-- Hangs back at a distance, shows a dotted aim line for a moment, then
-- fires one slow, heavy shot. Moves to a new spot every few shots.

local SNIPER_Y <const> = 6
local SNIPER_DISTANCE <const> = 240
local AIM_FRAMES <const> = 45
local AIM_BLINK_FRAMES <const> = 15        -- the line blinks just before the shot
local COOLDOWN_FRAMES <const> = 40
local SHOTS_PER_SPOT <const> = 3
local SNIPER_AMMO <const> = {source = "Sniper", damage = 20, speed = 4.5, width = 5, height = 5, isPlayerShooting = false}

-- a spot about SNIPER_DISTANCE to one side of the player, inside the level
local function vantageX(heli)
    local maxX = WORLD_MAX_X - heli.width
    local left = heli.playerX - SNIPER_DISTANCE - heli.width / 2
    local right = heli.playerX + SNIPER_DISTANCE - heli.width / 2
    local options = {}
    if left >= 0 then options[#options + 1] = left end
    if right <= maxX then options[#options + 1] = right end
    if #options == 0 then return clamp(right, 0, maxX) end
    return options[rand(#options)]
end

-- the recon's scope glinting: a little white star on its nose that
-- flashes while it lines up a shot
local function glintImage()
    local img = gfx.image.new(11, 11, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillCircleAtPoint(5, 5, 4)
        gfx.setColor(gfx.kColorWhite)
        gfx.drawLine(5, 0, 5, 10)
        gfx.drawLine(0, 5, 10, 5)
        gfx.fillCircleAtPoint(5, 5, 2)
    gfx.popContext()
    return img
end
local GLINT_IMAGE <const> = glintImage()

local function showGlint(heli, on)
    if heli.design ~= "recon" then return end
    if not heli.glint then
        heli.glint = gfx.sprite.new(GLINT_IMAGE)
        heli.glint:setZIndex(Z.WEATHER + 3)
        heli.glint:add()
    end
    local s = heli.scale
    local x = heli.facingLeft and heli.x + HeliArts.SCOPE.x * s or heli.x + heli.width - HeliArts.SCOPE.x * s
    heli.glint:moveTo(x, heli.y + HeliArts.SCOPE.y * s)
    heli.glint:setVisible(on)
end

local function startAiming(heli)
    heli.phase = "aim"
    heli.aimLeft = AIM_FRAMES
    heli.facingLeft = heli:centerX() > heli.playerX
    heli:showPose("fly")
end

local function sniperRelocate(heli)
    heli.phase = "move"
    heli.shots = 0
    if heli.aimLine then heli.aimLine:hide() end
    local x = vantageX(heli)
    heli.facingLeft = x < heli.x
    heli:showPose("fly")
    heli:flyTo(heli.x, heli.y, x, SNIPER_Y, easing.inOutQuad, heli:passFrames(60), function() startAiming(heli) end)
end

Patterns.sniper = {
    start = function(heli)
        heli.shots = 0
        heli.aimLine = AimLine(Z.WEATHER + 2)
        heli.aimLine:hide()
        local x = vantageX(heli)
        heli:enter(x > heli.playerX, function() startAiming(heli) end, x, SNIPER_Y)
    end,
    update = function(heli)
        if heli.phase == "aim" then
            heli.aimLeft -= enemyTimeScale()
            local mx, my = heli.gun:muzzle()
            heli.aimLine:aim(mx, my, heli.playerX, heli.playerY - 15, heli.aimLeft < AIM_BLINK_FRAMES)
            showGlint(heli, (heli.aimLeft // 4) % 2 == 0 or heli.aimLeft < AIM_BLINK_FRAMES)
            if heli.aimLeft <= 0 then
                heli.gun:fireOnce(SNIPER_AMMO)
                heli.aimLine:hide()
                showGlint(heli, false)
                heli.shots += 1
                heli.phase = "cooldown"
                heli.coolLeft = COOLDOWN_FRAMES
            end
        elseif heli.phase == "cooldown" then
            heli.coolLeft -= enemyTimeScale()
            if heli.coolLeft <= 0 then
                if heli.shots >= SHOTS_PER_SPOT then sniperRelocate(heli) else startAiming(heli) end
            end
        end
    end,
}

-- ---------------------------------------------------------------- rockets
-- The Hind's: it keeps its distance off to one side, lights up its rocket
-- pods (a warning), then fires a fan of three rockets at you; every third
-- salvo it moves to your other side, and after six it leaves and comes back.

local STANDOFF_X <const> = 150       -- how far to the side of you it hangs
local STANDOFF_Y <const> = 10
local SALVO_GAP <const> = {75, 105}  -- frames between salvos
local WARN_FRAMES <const> = 20       -- pods lit before they fire
local POD_X <const>, POD_Y <const> = 73, 50   -- the pod's mouth on the art (facing left, full size)

local function standoffX(heli, side)
    local half = heli.width / 2
    return clamp(heli.playerX + side * STANDOFF_X - half, 0, WORLD_MAX_X - heli.width)
end

local function rocketsArrive(heli)
    heli.phase = "hover"
    heli.gun:stopShooting()
    heli.waitLeft = rand(SALVO_GAP[1], SALVO_GAP[2]) // 2   -- (the first one sooner)
end

local function rocketsEnter(heli, fromRight)
    local side = fromRight and 1 or -1
    -- (no room that side, by the edge of the map: the other side)
    if math.abs(standoffX(heli, side) + heli.width / 2 - heli.playerX) < STANDOFF_X * 0.7 then
        side, fromRight = -side, not fromRight
    end
    heli:enter(fromRight, function() rocketsArrive(heli) end, standoffX(heli, side), STANDOFF_Y)
end

local function fireSalvo(heli)
    local s = heli.scale
    local x = heli.facingLeft and heli.x + POD_X * s or heli.x + heli.width - POD_X * s
    local y = heli.y + POD_Y * s
    local player = Player.current
    local a = player and angleTo(x, y, player.position.x, player.position.y - 12) or 90
    for _, spread in ipairs({-12, 0, 12}) do BossRocket(x, y, a + spread) end
    Sfx.gun("launcher")
    heli.shots += 1
end

Patterns.rockets = {
    start = function(heli)
        heli.shots = 0
        rocketsEnter(heli, rightSide())
    end,
    update = function(heli)
        if heli.phase ~= "hover" or heli:isFlying() then return end
        -- face you
        local left = heli:centerX() > heli.playerX
        if left ~= heli.facingLeft then
            heli.facingLeft = left
            heli:showPose("fly")
        end
        heli.waitLeft -= enemyTimeScale()
        if heli.waitLeft <= WARN_FRAMES and not heli.warned then
            heli.warned = true
            -- the pods glow: here it comes (the helicopter art has them lit;
            -- as a boat or a lander it fires without the warning glow)
            if heli.states.lit_left then heli:showPose("lit") end
        end
        if heli.waitLeft > 0 then return end
        heli.warned = false
        fireSalvo(heli)
        heli:showPose("fly")
        heli.waitLeft = rand(SALVO_GAP[1], SALVO_GAP[2])
        if heli.shots >= 6 then
            heli.shots = 0
            local leftward = heli.facingLeft
            heli:exit(function() rocketsEnter(heli, not leftward) end)
        elseif heli.shots % 3 == 0 then
            -- over to your other side (if there's room there)
            local side = heli:centerX() > heli.playerX and -1 or 1
            if math.abs(standoffX(heli, side) + heli.width / 2 - heli.playerX) < STANDOFF_X * 0.7 then side = -side end
            heli.phase = "swing"
            heli:flyTo(heli.x, heli.y, standoffX(heli, side), heli.y, easing.inOutQuad, heli:passFrames(60), function()
                heli.phase = "hover"
            end)
        end
    end,
}

-- ------------------------------------------------------------------ swarm
-- Drones, three at a time: they circle over you, each on its own place in
-- the ring, and take turns diving at you, spraying bullets on the way
-- down, then climb back into the ring.

local RING_X <const>, RING_Y <const> = 70, 16   -- the ring's half-width and half-height
local RING_TOP <const> = 22                      -- its centre's height
local RING_SPEED <const> = 3                     -- degrees a frame
local DIVE_TURN <const> = 50                     -- frames between one drone's dive and the next's
local DIVE_FRAMES <const>, CLIMB_FRAMES <const> = 22, 30

local function ringPoint(heli)
    local a = math.rad(heli.ringAngle)
    local x = heli.playerX + math.cos(a) * RING_X - heli.width / 2
    local y = RING_TOP + math.sin(a) * RING_Y - heli.height / 2
    return clamp(x, 0, WORLD_MAX_X - heli.width), y
end

local function swarmCircle(heli)
    heli.phase = "hover"
    heli.gun:stopShooting()
end

local function swarmDive(heli)
    heli.phase = "dive"
    heli.gun:startShooting()
    local tx = clamp(heli.playerX - heli.width / 2 + rand(-20, 20), 0, WORLD_MAX_X - heli.width)
    local ty = heli.playerY - 80 - heli.height / 2
    heli:flyTo(heli.x, heli.y, tx, ty, easing.inQuad, heli:passFrames(DIVE_FRAMES), function()
        local x, y = ringPoint(heli)
        heli:flyTo(heli.x, heli.y, x, y, easing.outQuad, heli:passFrames(CLIMB_FRAMES), function()
            swarmCircle(heli)
        end)
    end)
    heli.waitLeft = DIVE_TURN * 3   -- (its next turn, after the other two)
end

Patterns.swarm = {
    start = function(heli)
        local i = heli.swarmIndex
        heli.ringAngle = i * 120
        heli.waitLeft = 60 + i * DIVE_TURN
        local x, y = ringPoint(heli)
        heli:enter(i % 2 == 1, function() swarmCircle(heli) end, x, y)
    end,
    update = function(heli)
        local scale = enemyTimeScale()
        local left = heli:centerX() > heli.playerX
        if left ~= heli.facingLeft and heli.phase ~= "enter" then
            heli.facingLeft = left
            heli:showPose("fly")
        end
        if heli.phase ~= "hover" or heli:isFlying() then return end
        heli.ringAngle = (heli.ringAngle + RING_SPEED * scale) % 360
        heli:moveTo(ringPoint(heli))
        heli.waitLeft -= scale
        if heli.waitLeft <= 0 then swarmDive(heli) end
    end,
}
