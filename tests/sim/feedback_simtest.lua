---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- Tests for the second round of requests: slow-mo slowing the helicopter,
-- bullets stopping on the player with an impact, shots coming out of the
-- barrel tips, scenery not killing helicopters, and the new explosions.

local gfx <const> = playdate.graphics

local function setup(keepShooting)
    local game = H.freshGame()
    SimTest.waitUntil(function() return game.player.onGround end, 60, "player on the ground")
    resetPerks()
    local heli = H.pinHelicopter(game, keepShooting)
    return game, heli
end

local function inWorld(sprite)
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if s == sprite then return true end
    end
    return false
end

local function countClass(cls)
    local n = 0
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if H.isA(s, cls) then n += 1 end
    end
    return n
end

local function dist(x1, y1, x2, y2)
    return math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
end

-- the first bullet that appears for which `want(bullet)` is true
local function nextBullet(want, frames)
    local seen = {}
    for _, b in ipairs(H.spritesTagged("bullet")) do seen[b] = true end
    local found
    SimTest.waitUntil(function()
        for _, b in ipairs(H.spritesTagged("bullet")) do
            if not seen[b] and want(b) then found = b return true end
        end
        return false
    end, frames, "a new bullet")
    return found
end

-- ----------------------------------------------------------------- slow-mo

SimTest.add("slow-mo: the helicopter flies 5x slower", function()
    local _, heli = setup()
    local function moved(frames)
        heli:moveTo(100, 0)
        heli.phase = "enter"
        heli:flyTo(100, 0, 400, 0, playdate.easingFunctions.linear, 60)
        SimTest.waitFrames(frames)
        return heli.x - 100
    end
    local normal = moved(10)
    PERKS.TIME_SLOW:activate()
    local slowed = moved(10)
    SimTest.expect(normal > 40, "normal flight moved " .. normal)
    SimTest.expect(math.abs(slowed - normal / 5) < 2, ("slow-mo flight %.1f px vs %.1f normal"):format(slowed, normal))
end)

SimTest.add("slow-mo: the minigun fires 5x slower and the hover lasts longer", function()
    local game, heli = setup(true)
    PERKS.INVINCIBLE:activate()
    local function shots(frames)
        local count = 0
        local seen = {}
        -- bullets already in the air don't count
        for _, b in ipairs(H.spritesTagged("bullet")) do seen[b] = true end
        for _ = 1, frames do
            for _, b in ipairs(H.spritesTagged("bullet")) do
                if not b:isPlayerShooting() and not seen[b] then seen[b] = true count += 1 end
            end
            coroutine.yield()
        end
        return count
    end
    heli.gun.sinceShot = 0
    local normal = shots(150)
    PERKS.TIME_SLOW:activate()
    heli.gun.sinceShot = 0
    local slowed = shots(150)
    SimTest.expect(normal >= 6 and normal <= 7, "normally 6-7 shots in 5 s, got " .. normal)
    SimTest.expect(slowed >= 1 and slowed <= 2, "slow-mo 1-2 shots in 5 s, got " .. slowed)

    heli.hoverLeft = 30
    SimTest.waitFrames(30)
    SimTest.expect(heli.phase == "hover", "1 s of hover lasts 5 s in slow-mo")
end)

-- ---------------------------------------------------------- bullet impacts

SimTest.add("impacts: an enemy bullet stops on the player with an impact puff", function()
    local game = setup()
    local p = game.player
    local ammo = {damage = 5, speed = 3, isPlayerShooting = false}
    local bullet = Bullet(p.position.x, p.position.y - 70, 90, ammo)   -- straight down
    SimTest.waitUntil(function() return not inWorld(bullet) end, 40, "the bullet to hit the player")
    SimTest.expectEq(p:getHealth(), 95, "player took the hit")
    SimTest.expect(countClass(Impact) >= 1, "impact puff shown")
    SimTest.waitFrames(1)
    SimTest.screenshot("20_player_hit")
end)

SimTest.add("impacts: with the shield, bullets still stop on the player but do no damage", function()
    local game = setup()
    PERKS.INVINCIBLE:activate()
    local p = game.player
    local bullet = Bullet(p.position.x, p.position.y - 70, 90, {damage = 5, speed = 3, isPlayerShooting = false})
    SimTest.waitUntil(function() return not inWorld(bullet) end, 40, "the bullet to stop on the player")
    SimTest.expectEq(p:getHealth(), 100, "no damage with the shield")
    SimTest.expect(countClass(Impact) >= 1, "impact puff shown")
end)

SimTest.add("impacts: player bullets puff on the helicopter", function()
    local _, heli = setup()
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return heli.health < 100 end, 90, "a hit")
    SimTest.release(H.B)
    SimTest.expect(countClass(Impact) >= 1, "impact puff on the helicopter")
end)

-- -------------------------------------------------------------- muzzles

SimTest.add("muzzle: helicopter bullets come out of the minigun's barrel tip", function()
    local _, heli = setup(true)
    PERKS.INVINCIBLE:activate()
    local gun = heli.gun
    local bullet = nextBullet(function(b) return not b:isPlayerShooting() end, 60)
    local mx, my = gun:muzzle()
    -- the bullet may already have moved one step (2 px) when we see it
    SimTest.expect(dist(bullet.x, bullet.y, mx, my) <= 4,
        ("bullet at %.0f,%.0f, barrel tip at %.0f,%.0f"):format(bullet.x, bullet.y, mx, my))
    -- (the chin turret pivots at its middle; its barrels reach 15 px out)
    SimTest.expect(dist(bullet.x, bullet.y, gun.x, gun.y) >= 12, "not from the middle of the gun")
    SimTest.expect(bullet.y > heli.y + 50, "below the helicopter's body, y=" .. bullet.y)
    SimTest.screenshot("21_minigun_muzzle")
end)

SimTest.add("muzzle: the player's bullets come out of the barrel tip", function()
    local game = setup()
    SimTest.waitFrames(3)
    local gun = game.gun
    SimTest.hold(H.B)
    local bullet = nextBullet(function(b) return b:isPlayerShooting() end, 30)
    SimTest.release(H.B)
    local d = dist(bullet.x, bullet.y, gun.x, gun.y)
    SimTest.expect(d >= gun.muzzleDistance - 1 and d <= gun.muzzleDistance + 2 * 7 + 1,
        ("bullet %.1f px from the gun center; barrel tip is %.1f"):format(d, gun.muzzleDistance))
end)

SimTest.add("muzzle: rockets start just ahead of the barrel tip", function()
    local game = setup()
    H.equip(game, "RPG")
    SimTest.waitFrames(3)
    local gun = game.gun
    local mx, my = gun:muzzle()
    SimTest.tap(H.B)
    local rocket
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if H.isA(s, Projectile) then rocket = s end
    end
    SimTest.expect(rocket ~= nil, "a rocket was fired")
    -- (the new look's rocket starts with its nozzle at the tip)
    local look = ammoLook(AMMO_TYPE.RPG)
    local half = look and look.ahead or AMMO_TYPE.RPG.imgTable[1]:getSize() / 2
    local d = dist(rocket.x, rocket.y, mx, my)
    SimTest.expect(math.abs(d - half) <= 8, ("rocket center %.1f px past the tip, expected ~%.1f"):format(d, half))
end)

-- ------------------------------------------------------------- scenery

SimTest.add("scenery: a flying helicopter can pass through scenery without exploding", function()
    local game, heli = setup()
    heli.phase = "enter"
    heli:flyTo(heli.x, heli.y, heli.x, 190, playdate.easingFunctions.linear, 10)   -- down into the ground
    SimTest.waitFrames(20)
    SimTest.expect(not heli.exploded, "still in one piece")
    SimTest.expectEq(game.helisDestroyed, 0, "no free kill")
end)

-- ---------------------------------------------------------- explosions

SimTest.add("explosions: rockets blow up where they hit", function()
    local game = setup()
    H.equip(game, "RPG")
    SimTest.tap(H.B)
    SimTest.waitUntil(function() return countClass(Blast) > 0 end, 90, "the rocket's blast")
    SimTest.screenshot("22_rocket_blast")
end)

SimTest.add("explosions: helicopter blast, follow-ups, shake and falling debris", function()
    local game, heli = setup()
    heli:moveTo(heli.x + 120, 0)   -- out from under the HUD for the screenshots
    heli:takeDown()
    SimTest.waitUntil(function() return heli.exploded end, 60, "the crash")
    local explosion
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if H.isA(s, Explosion) then explosion = s end
    end
    SimTest.expect(explosion ~= nil, "explosion running")
    SimTest.expect(countClass(Blast) >= 1, "main fireball")

    -- the camera shakes (its vertical offset is normally 0); the display itself never moves
    local shook, displayMoved = false, false
    for frame = 1, 30 do
        local _, oy = gfx.getDrawOffset()
        if oy ~= 0 then shook = true end
        local dx, dy = playdate.display.getOffset()
        if dx ~= 0 or dy ~= 0 then displayMoved = true end
        if frame == 2 then SimTest.screenshot("23_explosion_a") end
        if frame == 8 then SimTest.screenshot("23_explosion_b") end
        if frame == 18 then SimTest.screenshot("23_explosion_c") end
        coroutine.yield()
    end
    SimTest.expect(shook, "the camera shook")
    SimTest.expect(not displayMoved, "the display didn't move (no black bars on the device)")
    SimTest.expect(countClass(Blast) >= 1, "follow-up blasts or smoke still going")

    local falling = 0
    for _, piece in ipairs(explosion.pieces) do
        if piece.vy > 0 then falling += 1 end
    end
    SimTest.expect(falling > #explosion.pieces / 2, ("debris falls under gravity: %d of %d"):format(falling, #explosion.pieces))

    SimTest.waitFrames(60)
    local _, oy = gfx.getDrawOffset()
    SimTest.expect(oy == 0 and Effects.shakeX == 0, "camera back in place after the shake")
    SimTest.expectEq(countClass(Explosion) + countClass(Blast), 0, "all effects cleaned up")
end)

SimTest.add("explosions: a restart mid-shake puts the screen back", function()
    local game = setup()
    Effects.shake(60, 5)
    SimTest.waitFrames(3)
    game:newGame()
    SimTest.waitFrames(2)
    local _, oy = gfx.getDrawOffset()
    SimTest.expect(oy == 0 and Effects.shakeX == 0 and Effects.shakeY == 0, "camera shake reset")
end)

-- ------------------------------------------------------------- crates

SimTest.add("crates: the shield crate falls and gives the shield", function()
    local game = setup()
    local crate = Crate(game.player.position.x)
    crate.itemName = "INVINCIBLE"
    crate:setImage(Assets.image("images/crates/parachuteShield"))
    SimTest.waitFrames(70)
    SimTest.screenshot("24_shield_crate")
    SimTest.waitUntil(function() return PERKS.INVINCIBLE:isActive() end, 150, "picking up the shield")
    SimTest.waitFrames(2)
    SimTest.expectEq(game.hud.values.perkText, "SHLD 15", "HUD shows the shield")
end)

SimTest.add("effects: precipitation resumes after heavy action and fog stays visible", function()
    local game = setup()
    local sky = game.sky
    for _,kind in ipairs({"rain","snow","ash"}) do
        sky:set(kind)
        sky:update(true)
        SimTest.expect(not sky.overlay:isVisible() and not sky.overlay:updatesEnabled(),kind.." paused")
        sky:update(false)
        SimTest.expect(sky.overlay:isVisible() and sky.overlay:updatesEnabled(),kind.." restored")
        sky:update(true)
    end
    sky:set("fog")
    sky:update(true)
    SimTest.expect(sky.overlay:isVisible() and sky.overlay:updatesEnabled(),"fog stays active")
end)

SimTest.add("effects: trails and boss flashes clip cleanly at the left edge", function()
    setup()
    local function paint(mark, side, offset)
        local im = gfx.image.new(side,side,gfx.kColorWhite)
        gfx.pushContext(im)
        gfx.setDrawOffset(offset,0)
        mark:draw()
        gfx.popContext()
        return im
    end
    local function checkClip(mark, side, cut)
        local clipped, full = paint(mark,side,-cut), paint(mark,side,0)
        local visible = false
        for y=0,side-1 do
            for x=0,side-cut-1 do
                local pixel = clipped:sample(x,y)
                SimTest.expectEq(pixel,full:sample(x+cut,y),"same visible portion of "..mark.shape)
                if pixel == gfx.kColorBlack then visible = true end
            end
        end
        SimTest.expect(visible,"the stroke reaches the visible area")
    end
    local trail = BeatMark(0,100,"dash",5,3.54,1.58)
    local flash = BeatMark(0,100,"split",14)
    checkClip(trail,16,9)
    checkClip(flash,34,19)
    SimTest.waitFrames(6)
    SimTest.expect(not inWorld(trail) and inWorld(flash),"trail expires first")
    checkClip(flash,34,19)
end)

SimTest.add("effects: smoke keeps its displacement as frame cost changes", function()
    local g = setup()
    local puff = Smoke(100, 100)
    for _, busy in ipairs({true, false, false, true, true, true}) do
        g.busy = busy
        puff:update()
    end
    SimTest.expect(math.abs(puff.y - 95.8) < 0.01, "six ticks of rise")
    SimTest.expect(math.abs(puff.x - 100 - 6 * puff.drift) < 0.01, "six ticks of drift")
    puff:remove()
end)

SimTest.add("animation: simple forward clips keep their last frame and transition", function()
    local sprite = AnimatedSprite(Assets.imagetable("images/player"))
    sprite:addState("run",nil,nil,{frames={2,3,3,4},tickStep=1,nextAnimation="stand"})
    sprite:addState("stand",1,1)
    sprite:changeState("run",true)
    for _,expected in ipairs({3,3,4,1}) do
        sprite:updateAnimation()
        SimTest.expectEq(sprite:getCurrentFrameIndex(),expected,"displayed frame")
    end
    SimTest.expectEq(sprite.currentState,"stand","one-shot switches once")
    sprite:remove()
end)
