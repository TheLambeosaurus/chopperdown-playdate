---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- Phase 1 of the variety work: attack patterns, scouts, waves and skies,
-- combo scoring, and crate risk/reward.

local gfx <const> = playdate.graphics

local function setup()
    local game = H.freshGame()
    SimTest.waitUntil(function() return game.player.onGround end, 60, "player on the ground")
    resetPerks()
    PERKS.INVINCIBLE:activate()
    return game
end

local function enemyBullets()
    local list = {}
    for _, b in ipairs(H.spritesTagged("bullet")) do
        if not b:isPlayerShooting() then list[#list + 1] = b end
    end
    return list
end

-- -------------------------------------------------------- attack patterns

SimTest.add("patterns: strafing run makes low, fast passes spraying forward and down", function()
    local game = setup()
    Settings.set("heliStyle", "classic")   -- (the old always-moving patterns)
    local heli = H.spawnOnly(game, "gunship", "strafe")
    SimTest.expectEq(heli.phase, "strafe", "starts a pass")
    local goingLeft = heli.facingLeft
    -- passes start off the map; count once it's over the level
    SimTest.waitUntil(function() return heli:centerX() > 60 and heli:centerX() < WORLD_MAX_X - 60 end, 90, "over the level")
    SimTest.waitFrames(15)
    SimTest.expect(math.abs(heli.y - 45) < 1, "flies low, y=" .. heli.y)
    SimTest.expect(heli.gun.shooting, "firing during the pass")
    local down = 0
    for _, b in ipairs(enemyBullets()) do
        if b.dy > 0 then down += 1 end
        SimTest.expect((b.dx < 0) == goingLeft, "bullets go the way it flies")
    end
    SimTest.expect(down >= 3, "a line of bullets going down: " .. down)
    SimTest.screenshot("40_strafe")
    SimTest.waitUntil(function() return heli.phase == "regroup" end, 120, "end of the pass")
    SimTest.expect(not heli.gun.shooting, "quiet between passes")
    SimTest.waitUntil(function() return heli.phase == "strafe" end, 90, "next pass")
    SimTest.expect(heli.facingLeft ~= goingLeft, "comes back the other way")
end)

SimTest.add("patterns: bomber drops bombs that hurt if you stand under them", function()
    local game = setup()
    Settings.set("heliStyle", "classic")   -- (the old always-moving patterns)
    resetPerks()   -- no shield: the bombs should hurt
    local heli = H.spawnOnly(game, "gunship", "bomber")
    SimTest.expectEq(heli.phase, "bomb", "bombing run")
    SimTest.expect(not heli.gun.shooting, "gun quiet")
    SimTest.waitUntil(function() return H.countClass(Bomb) > 0 end, 150, "a bomb")
    SimTest.waitFrames(6)
    SimTest.screenshot("41_bomber")
    -- (one pass's stick can miss; the next pass comes back the other way)
    SimTest.waitUntil(function() return game.player:getHealth() < 100 end, 450, "a bomb to land near the player")
end)

SimTest.add("patterns: sniper keeps its distance and warns with an aim line before a heavy shot", function()
    local game = setup()
    local heli = H.spawnOnly(game, "gunship", "sniper")
    SimTest.waitUntil(function() return heli.phase == "aim" end, 120, "the sniper to take position")
    local dist = math.abs(heli:centerX() - game.player.position.x)
    SimTest.expect(dist > 150, "keeps away from the player: " .. dist)
    SimTest.waitFrames(10)
    SimTest.expect(heli.aimLine:isVisible(), "aim line shown while aiming")
    SimTest.screenshot("42_sniper_aim")
    local before = #enemyBullets()
    SimTest.waitUntil(function() return heli.phase == "cooldown" end, 60, "the shot")
    SimTest.waitFrames(1)
    local heavy = false
    for _, b in ipairs(enemyBullets()) do
        if b:getCollideRect().width == 5 then heavy = true end   -- (the core; it may have a rim)
    end
    SimTest.expect(heavy, "a heavy round was fired")
    SimTest.expect(not heli.aimLine:isVisible(), "aim line hidden after the shot")
    SimTest.waitUntil(function() return heli.phase == "move" end, 400, "moving to a new spot after a few shots")
end)

SimTest.add("patterns: scouts are smaller, weaker and pilotless", function()
    local game = setup()
    local heli = H.spawnOnly(game, "scout", "hover")
    SimTest.waitFrames(2)
    SimTest.expect(heli.width < 100, "smaller: " .. heli.width)
    SimTest.expectEq(heli.health, 50, "half health")
    SimTest.expect(heli.pilot == nil, "no pilot")
    SimTest.waitUntil(function() return heli.phase == "hover" end, 90, "hover")
    SimTest.screenshot("43_scout")
    heli:takeDown()
    SimTest.waitUntil(function() return heli.exploded end, 60, "explodes")
end)

-- ----------------------------------------------------------------- waves

SimTest.add("waves: every 5 kills a banner, a health crate and a new sky", function()
    local game = setup()
    for i = 1, 5 do
        SimTest.waitUntil(function() return game.helicopter and game.helicopter.phase ~= "crash" and not game.helicopter.exploded end, 150, "helicopter " .. i)
        game.helicopter:takeDown()
        SimTest.waitFrames(1)
    end
    SimTest.expectEq(game.director.wave, 2, "wave 2")
    SimTest.expectEq(H.countClass(Banner), 1, "wave banner")
    local health = false
    for _, c in ipairs(H.spritesTagged("crate")) do
        if c.itemName == "ADD_HEALTH" then health = true end
    end
    SimTest.expect(health, "a health crate dropped for the new wave")
    SimTest.expectEq(game.sky.kind, "rain", "rain in wave 2")
    SimTest.expectEq(H.countClass(RainOverlay), 1, "rain overlay")
    SimTest.waitFrames(4)
    SimTest.expectEq(game.hud.values.wave, 2, "HUD shows wave 2")
    SimTest.screenshot("44_wave2_banner")
end)

SimTest.add("waves: rain comes and goes (there's no night any more)", function()
    local game = setup()
    game.sky:set("rain")
    SimTest.waitFrames(5)
    SimTest.expectEq(H.countClass(RainOverlay), 1, "rain")
    SimTest.screenshot("45_rain")
    game.sky:set("clear")
    SimTest.waitFrames(5)
    SimTest.expectEq(H.countClass(RainOverlay), 0, "rain stopped")
    for _, name in ipairs(Director.LEVELS) do
        for _, sky in ipairs(Levels[name].skies or Director.SKIES) do
            SimTest.expect(sky ~= "night", name .. ": no night")
        end
    end
end)

SimTest.add("waves: from wave 3, two helicopters at once and the gun aims at the nearest", function()
    local game = setup()
    game.director.wave = 3
    -- (two at once; a drone swarm comes as three)
    SimTest.waitUntil(function() return game:aliveHelicopters() >= 2 end, 150, "a second helicopter")
    SimTest.waitUntil(function() return game.helicopters[1].phase ~= "enter" and game.helicopters[2].phase ~= "enter" end, 150, "both arrived")
    SimTest.waitFrames(2)
    local gun = game.gun
    -- the nearest enemy: a helicopter, or a paratrooper one of them dropped
    local nearest = game:nearestTarget(gun.x, gun.y)
    local nx, ny = nearest:aimPoint()
    SimTest.expect(math.abs(angleTo(gun.x, gun.y, nx, ny) - gun.angle) < 6, "aiming at the nearest enemy")
    SimTest.screenshot("47_two_helicopters")
end)

-- ---------------------------------------------------------------- scoring

SimTest.add("scoring: kills score points, chain a combo, and getting hit resets it", function()
    local game = setup()
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli.ageFrames = 1000   -- not a fast kill
    heli:takeDown()
    SimTest.expectEq(game.score.total, 100, "base points")
    SimTest.expect(H.countClass(Popup) >= 1, "score pop-up")
    SimTest.expectEq(game.score.combo, 2, "combo x2")

    heli = H.spawnOnly(game, "gunship", "hover")
    heli.ageFrames = 1000
    heli:takeDown()
    SimTest.expectEq(game.score.total, 100 + 200, "second kill doubled")

    resetPerks()
    game.player:hit({ammo = {damage = 1}})
    SimTest.expectEq(game.score.combo, 1, "hit resets the combo")
    SimTest.waitFrames(3)
    SimTest.expectEq(game.hud.values.score, 300, "HUD shows the score")
end)

SimTest.add("scoring: fast, airborne and harpoon bonuses", function()
    local game = setup()
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli:stopFlying()
    heli:moveTo(game.player.position.x + 40, 10)   -- on screen, for the screenshot
    SimTest.tap(H.A)
    SimTest.waitFrames(4)
    SimTest.expect(not game.player.onGround, "in the air")
    heli:takeDown("harpoon")
    -- 100 base + FAST 100 + AIRBORNE 75 + HARPOON 200
    SimTest.expectEq(game.score.total, 475, "all three bonuses")
    SimTest.waitFrames(2)
    SimTest.screenshot("48_bonus_popup")
end)

SimTest.add("scoring: a falling wreck takes down a helicopter below it (crash bonus)", function()
    local game = setup()
    local top = H.spawnOnly(game, "gunship", "hover")
    local below = Helicopter{kind = "gunship", pattern = "hover", level = 0, playerX = 200, playerY = 210}
    below.onDowned = function(h, cause) game:onHelicopterDowned(h, cause) end
    table.insert(game.helicopters, below)
    for _, h in ipairs({top, below}) do h:stopFlying() h.phase = "hover" h.hoverLeft = math.huge end
    top:moveTo(150, 0)
    below:moveTo(150, 90)
    top.ageFrames, below.ageFrames = 1000, 1000
    top:takeDown()
    SimTest.waitUntil(function() return below.phase == "crash" end, 30, "the wreck to hit it")
    SimTest.expectEq(below.killCause, "crash", "downed by the crash")
    SimTest.expectEq(game.score.total, 100 + (100 + 300) * 2, "crash bonus with the combo")
end)

-- ----------------------------------------------------------------- crates

SimTest.add("crates: landed crates blink and disappear after 8 seconds", function()
    local game = setup()
    -- a helicopter that can't shoot (now and then they shoot landed crates)
    local gun = H.spawnOnly(game, "gunship", "hover").gun
    gun:stopShooting()
    gun.startShooting = function() end
    local crate = Crate(game.player.position.x + 200, "SHOTGUN")
    SimTest.waitUntil(function() return crate.landed end, 240, "landing")
    SimTest.waitFrames(8 * 30 - 50)
    local blinks = 0
    for _ = 1, 40 do
        if not crate:isVisible() then blinks += 1 end
        coroutine.yield()
    end
    SimTest.expect(blinks > 5, "blinking before it goes")
    SimTest.waitFrames(15)
    SimTest.expectEq(H.countTagged("crate"), 0, "gone")
end)

SimTest.add("crates: helicopter bullets destroy landed crates", function()
    local game = setup()
    H.spawnOnly(game, "gunship", "hover").gun:stopShooting()
    local crate = Crate(game.player.position.x + 150, "RPG")
    SimTest.waitUntil(function() return crate.landed end, 240, "landing")
    Bullet(crate.x, crate.y - 40, 90, {damage = 5, speed = 4, isPlayerShooting = false})
    SimTest.waitUntil(function() return H.countTagged("crate") == 0 end, 30, "the crate to be shot")
end)

SimTest.add("crates: some land far away or up on the bridge", function()
    local game = setup()
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli:stopFlying()
    heli:moveTo(game.player.position.x - 68, 0)
    local near, far, bridge = 0, 0, 0
    for _ = 1, 60 do
        game:dropCrate(heli)
    end
    for _, c in ipairs(H.spritesTagged("crate")) do
        local cx = c.x + c.width / 2
        if cx >= 290 and cx <= 445 then bridge += 1
        elseif math.abs(cx - heli:centerX()) < 50 then near += 1
        else far += 1 end
        c:pickUp()
    end
    SimTest.expect(near > 15, "most land where it went down: " .. near)
    SimTest.expect(far >= 3, "some land far away: " .. far)
    SimTest.expect(bridge > 5, "some land on the bridge: " .. bridge)
end)

SimTest.add("crates: the crate rate sets how many a helicopter drops", function()
    local game = setup()
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli:stopFlying()
    local function drops(rate, times)
        Debug.crateRate = rate
        for _, c in ipairs(H.spritesTagged("crate")) do c:pickUp() end
        SimTest.waitFrames(1)
        for _ = 1, times do game:dropCrate(heli) end
        local n = H.countTagged("crate")
        for _, c in ipairs(H.spritesTagged("crate")) do c:pickUp() end
        return n
    end
    SimTest.expectEq(Debug.crateRateValue(), 2, "2x by default")
    SimTest.expectEq(drops("1x", 10), 10, "1x: one each")
    SimTest.expectEq(drops("2x", 10), 20, "2x: two each")
    SimTest.expectEq(drops("3x", 10), 30, "3x: three each")
    local half = drops("0.5x", 40)
    SimTest.expect(half > 8 and half < 32, "0.5x: about half: " .. half)
    local one5 = drops("1.5x", 40)
    SimTest.expect(one5 > 48 and one5 < 72, "1.5x: about one and a half: " .. one5)
    Debug.crateRate = "2x"
end)

SimTest.add("crates: the same seed gives the same crate sequence", function()
    local function sequence(seed)
        local game = H.freshGame()
        game:newGame(seed)
        SimTest.waitFrames(1)
        local items = {}
        for i = 1, 8 do
            local c = Crate(100 + i * 20)
            items[i] = c.itemName
            c:pickUp()
        end
        return table.concat(items, ",")
    end
    local a, b = sequence(4242), sequence(4242)
    SimTest.expectEq(a, b, "crate order")
    SimTest.expect(sequence(777) ~= a, "a different seed differs")
end)
