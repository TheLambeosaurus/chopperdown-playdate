---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- The crank experiments (src/settings.lua): gatling, rocket steering,
-- digging in, the rideable jeep, the air-raid siren,
-- crate steering, the night flashlight and hotwiring wrecks.

local gfx <const> = playdate.graphics

-- a fresh round with the helicopter parked out of the way
local function setup()
    local game = H.freshGame()
    SimTest.waitUntil(function() return game.player.onGround end, 60, "player on the ground")
    resetPerks()
    PERKS.INVINCIBLE:activate()
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli:stopFlying()
    heli.phase = "hover"
    heli.hoverLeft = math.huge
    heli:moveTo(-400, -100)
    heli.gun:stopShooting()
    return game, heli
end

local function firstOf(cls)
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if H.isA(s, cls) then return s end
    end
end

-- counts the shots the current gun fires from now on
local function countShots(game)
    local gun = game.gun
    local counter = {n = 0}
    local spawn = AnimatedGun.spawnShot
    gun.spawnShot = function(...)
        counter.n += 1
        return spawn(...)
    end
    return counter
end

local function angleBetween(a, b)
    return math.abs((a - b + 540) % 360 - 180)
end

-- ------------------------------------------------------------------ settings

SimTest.add("crank settings: saved, and changed from the debug panel", function()
    local game = setup()
    SimTest.expectEq(Settings.get("dig"), "on", "default")
    Settings.set("dig", "off")
    SimTest.expectEq(Save.get("settings").dig, "off", "saved")
    local panel = game.debugPanel
    panel:show()
    panel:select("Dig in (down+crank back)")
    panel.inputHandler.rightButtonDown()
    SimTest.expectEq(Settings.get("dig"), "on", "right cycles to the next choice")
    panel:select("  depth")
    SimTest.screenshot("crank_00_settings_panel")
    panel:close()
    Settings.reset()
    SimTest.expectEq(Settings.get("dig"), "on", "reset to defaults")
end)

-- ------------------------------------------------------------------ gatling

SimTest.add("crank gatling: cranking fires the machine gun, stopping stops it; B still works", function()
    local game = setup()
    H.pinHelicopter(game)
    local shots = countShots(game)
    H.crank(0, 30)
    SimTest.waitFrames(20)
    SimTest.expect(shots.n >= 8, "about 2 shots every 3 frames, got " .. shots.n)
    SimTest.screenshot("crank_01_gatling")
    H.crank(0, 0)
    SimTest.waitFrames(2)
    local n = shots.n
    SimTest.waitFrames(20)
    SimTest.expectEq(shots.n, n, "no shots with the crank still")
    SimTest.hold(H.B)
    SimTest.waitFrames(20)
    SimTest.release(H.B)
    SimTest.expect(shots.n > n, "with the crank still, B fires it as usual")
end)

SimTest.add("crank gatling: spinning too fast jams it", function()
    local game = setup()
    H.crank(0, 50)
    SimTest.waitUntil(function() return game.gun.jamLeft > 0 end, 120, "the gatling to jam")
    local shots = countShots(game)
    SimTest.waitFrames(10)
    SimTest.expectEq(shots.n, 0, "no shots while jammed")
    SimTest.expect(game.gun:getReloadProgress() > 50, "the bar shows the heat")
end)

SimTest.add("crank gatling: crank+B needs the trigger; off falls back to B", function()
    local game = setup()
    Settings.set("gatling", "crank+B")
    local shots = countShots(game)
    H.crank(0, 30)
    SimTest.waitFrames(15)
    SimTest.expectEq(shots.n, 0, "no trigger, no shots")
    SimTest.hold(H.B)
    SimTest.waitFrames(15)
    SimTest.expect(shots.n >= 5, "trigger + crank fires, got " .. shots.n)
    SimTest.release(H.B)
    Settings.set("gatling", "off")
    H.crank(0, 0)
    SimTest.waitFrames(10)
    local n = shots.n
    SimTest.hold(H.B)
    SimTest.waitFrames(15)
    SimTest.release(H.B)
    SimTest.expect(shots.n > n, "off: B fires as usual")
end)

-- --------------------------------------------------------------------- dig

SimTest.add("crank dig: down + crank back digs in, halves damage, moving climbs out", function()
    local game = setup()
    local player = game.player
    SimTest.hold(H.DOWN)
    H.crank(0, -30)
    SimTest.waitFrames(15)
    SimTest.expectEq(player.sink, Settings.get("digDepth"), "sunk the full depth")
    SimTest.release(H.DOWN)
    H.crank(0, 0)
    SimTest.waitFrames(3)
    SimTest.expectEq(player.sink, Settings.get("digDepth"), "still dug in standing up")
    resetPerks()
    SimTest.screenshot("crank_04_dug_in")
    local before = player.health
    player:hit(H.fakeShot(20))
    SimTest.expectEq(before - player.health, 10, "half damage")
    SimTest.hold(H.RIGHT)
    SimTest.waitFrames(2)
    SimTest.release(H.RIGHT)
    SimTest.expectEq(player.sink, 0, "climbed out")
    SimTest.expectEq(H.countClass(DirtMound), 0, "mound gone")
end)

SimTest.add("crank dig: cranking forward or without down doesn't dig", function()
    local game = setup()
    H.crank(0, -30)
    SimTest.waitFrames(10)
    SimTest.expectEq(game.player.sink, 0, "no down, no dig")
    SimTest.hold(H.DOWN)
    H.crank(0, 30)
    SimTest.waitFrames(10)
    SimTest.release(H.DOWN)
    SimTest.expectEq(game.player.sink, 0, "forward doesn't dig")
end)

-- -------------------------------------------------------------- ride jeep

SimTest.add("crank jeep: a destroyed jeep can be driven forward and back", function()
    local game = setup()
    local jeep = game:spawnJeep(1)
    SimTest.waitUntil(function() return jeep.vy == 0 and jeep.y > 150 end, 90, "the jeep to land")
    jeep:hit(H.fakeShot(999))
    local ride = firstOf(RideJeep) --[[@as RideJeep]]
    SimTest.expect(ride ~= nil, "a rideable jeep left behind")
    SimTest.waitFrames(5)
    local player = game.player
    player.position.x = ride.x
    player:moveTo(player.position.x, player.position.y)
    H.crank(0, 40)
    SimTest.waitUntil(function() return player.vehicle == ride end, 30, "climbing in")
    local dir = ride.facingLeft and -1 or 1
    local x0 = ride.x
    H.crank(0, 20)
    SimTest.waitFrames(30)
    SimTest.expect((ride.x - x0) * dir > 20, ("forward: %.0f -> %.0f"):format(x0, ride.x))
    SimTest.expect(math.abs(player.position.x - ride.x) < 6, "the player rides along")
    SimTest.screenshot("crank_05_jeep")
    local x1 = ride.x
    H.crank(0, -20)
    SimTest.waitFrames(30)
    SimTest.expect((ride.x - x1) * dir < -20, ("reverse: %.0f -> %.0f"):format(x1, ride.x))
    H.crank(0, 0)
    SimTest.tap(H.A)
    SimTest.waitFrames(2)
    SimTest.expect(player.vehicle == nil, "hopped out")
    SimTest.waitUntil(function() return player.onGround end, 60, "back on foot")
end)

SimTest.add("crank jeep: off leaves nothing to drive", function()
    local game = setup()
    Settings.set("jeepRide", "off")
    local jeep = game:spawnJeep(1)
    SimTest.waitFrames(10)
    jeep:hit(H.fakeShot(999))
    SimTest.expectEq(H.countClass(RideJeep), 0, "no rideable jeep")
end)

-- ------------------------------------------------------------------ siren

SimTest.add("crank siren: the crate drops, and cranking the post calls an airstrike", function()
    local game = setup()
    local p = game.player.position
    local crate = Crate(p.x + 50, "SIREN")
    SimTest.waitFrames(60)
    SimTest.screenshot("crank_06_siren_crate")
    crate:pickUp()
    local heli = H.pinHelicopter(game)
    game.player.onPickup({itemName = "SIREN", pickUp = function() end} --[[@as any]])
    local post = firstOf(SirenPost) --[[@as SirenPost]]
    SimTest.expect(post ~= nil, "siren planted")
    H.crank(0, 20)
    SimTest.waitFrames(45)
    SimTest.screenshot("crank_07_siren_winding")
    SimTest.waitUntil(function() return firstOf(Airstrike) ~= nil end, 120, "the airstrike")
    SimTest.expectEq(H.countClass(SirenPost), 0, "one use")
    SimTest.waitFrames(22)
    SimTest.screenshot("crank_08_airstrike")
    SimTest.waitFrames(10)
    SimTest.screenshot("crank_08b_airstrike")
    SimTest.waitFrames(8)
    SimTest.expect(H.countClass(StrikeBomb) > 0, "bombs falling from the B-52")
    SimTest.waitUntil(function() return heli.phase == "crash" or heli.exploded end, 60, "the helicopter bombed")
end)

SimTest.add("crank siren: slow cranking never calls it; off keeps it out of crates", function()
    local game = setup()
    game.player.onPickup({itemName = "SIREN", pickUp = function() end} --[[@as any]])
    H.crank(0, 4)
    SimTest.waitFrames(150)
    SimTest.expectEq(H.countClass(Airstrike), 0, "too slow")
    local function hasSiren()
        for _, kind in ipairs(Crate.pool()) do
            if kind.item == "SIREN" then return true end
        end
        return false
    end
    SimTest.expect(hasSiren(), "in the crate pool when on")
    Settings.set("siren", "off")
    SimTest.expect(not hasSiren(), "not when off")
end)

SimTest.add("crank siren: grabbed in mid-air, the post drops to the ground in reach", function()
    local game = setup()
    local player = game.player
    local groundY = player.position.y
    SimTest.tap(H.A)
    SimTest.waitUntil(function() return player.vy >= 0 end, 60, "the top of the jump")
    SimTest.expect(player.position.y < groundY - 20, "well up in the air")
    game.player.onPickup({itemName = "SIREN", pickUp = function() end} --[[@as any]])
    local post = firstOf(SirenPost) --[[@as SirenPost]]
    SimTest.expect(post.falling, "dropping")
    SimTest.expect(post.y < groundY - 20, "starts where it was grabbed")
    SimTest.screenshot("crank_09_siren_dropping")
    SimTest.waitUntil(function() return not post.falling end, 60, "lands")
    SimTest.expectEq(post.y, groundY, "on the ground")
    SimTest.waitUntil(function() return player.onGround end, 60, "player lands")
    H.crank(0, 20)
    SimTest.waitUntil(function() return firstOf(Airstrike) ~= nil end, 150, "in reach: cranking calls the strike")
end)

-- -------------------------------------------------------------- crate steer

SimTest.add("crank crates: turning the crank steers a falling crate", function()
    local game = setup()
    local p = game.player.position
    local crate = Crate(p.x + 60, "UZI")
    SimTest.hold(H.DOWN)
    local x0 = crate.x
    H.crank(0, 30)
    SimTest.waitFrames(20)
    SimTest.expect(crate.x > x0 + 30, ("steered right: %.0f -> %.0f"):format(x0, crate.x))
    Settings.set("crateSteer", "off")
    local x1 = crate.x
    SimTest.waitFrames(10)
    SimTest.expectEq(crate.x, x1, "off: falls straight")
end)

-- ------------------------------------------------------------------ hotwire

SimTest.add("crank hotwire: crank fast by a wreck to fly it, A bails out", function()
    local game = setup()
    local player = game.player
    local p = player.position
    Settings.set("hotwireChance", 1)   -- (this one can be started)
    Wreck(p.x + 12, p.y, "gunship")
    H.crank(0, 6)
    SimTest.waitFrames(30)
    SimTest.expect(player.vehicle == nil, "slow cranking doesn't start it")
    H.crank(0, 30)
    SimTest.waitFrames(20)
    SimTest.screenshot("crank_11_hotwiring")
    SimTest.waitUntil(function() return player.vehicle ~= nil end, 60, "the engine to catch")
    local heli = player.vehicle --[[@as PlayerHeli]]
    H.crank(0, 0)
    SimTest.waitFrames(35)   -- takeoff
    local y0 = heli.y
    SimTest.hold(H.UP)
    SimTest.waitFrames(15)
    SimTest.release(H.UP)
    SimTest.expect(heli.y < y0 - 10, ("climbing: %.0f -> %.0f"):format(y0, heli.y))
    SimTest.expect(math.abs(player.position.y - (heli.y + heli.height * PlayerHeliArt.DOOR_Y)) < 2, "the player is aboard, in the door")
    SimTest.expect(heli.width == PlayerHeliArt.W, "your own chopper, not a shrunken enemy")
    local shown = false
    for _, s in ipairs(playdate.graphics.sprite.getAllSprites()) do shown = shown or s == heli end
    SimTest.expect(shown and heli:isVisible(), "and it's on screen")
    if SimTest.outDir and playdate.simulator then
        -- every frame of it, zoomed: three tilts, four turns of the rotors
        local frames = PlayerHeliArt.frames()
        local sheet = playdate.graphics.image.new(4 * 108, 3 * 66, playdate.graphics.kColorWhite)
        playdate.graphics.pushContext(sheet)
            for t = 1, 3 do
                for turn = 1, 4 do frames[t][turn]:draw((turn - 1) * 108 + 2, (t - 1) * 66 + 2) end
            end
        playdate.graphics.popContext()
        playdate.simulator.writeToFile(sheet:scaledImage(2), SimTest.outDir .. "/crank_12b_player_heli.png")
    end
    SimTest.screenshot("crank_12_flying")
    SimTest.tap(H.A)
    SimTest.waitFrames(2)
    SimTest.expect(player.vehicle == nil, "bailed out")
    SimTest.waitUntil(function() return player.onGround end, 90, "landing")
end)

SimTest.add("crank hotwire: boss mode only hotwires the boss's wreck", function()
    local game = setup()
    Settings.set("hotwire", "boss")
    local p = game.player.position
    Settings.set("hotwireChance", 1)
    local wreck = Wreck(p.x + 120, p.y, "gunship")
    SimTest.expect(wreck.hotwire == nil, "a gunship wreck can't be hotwired")
    local boss = game:spawnSpec({kind = "boss", pattern = "boss"})
    SimTest.waitFrames(2)
    boss:explode()
    local found = false
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        local w = s --[[@as Wreck]]
        if w.isWreck and w.hotwire then found = true end
    end
    SimTest.expect(found, "the boss leaves a wreck you can hotwire")
end)

SimTest.add("crank hotwire: running out of fuel drops you out", function()
    local game = setup()
    Settings.set("hotwireSeconds", 6)
    local player = game.player
    local p = player.position
    Settings.set("hotwireChance", 1)   -- (this one can be started)
    Wreck(p.x + 12, p.y, "gunship")
    H.crank(0, 40)
    SimTest.waitUntil(function() return player.vehicle ~= nil end, 90, "the engine to catch")
    H.crank(0, 0)
    SimTest.waitUntil(function() return player.vehicle == nil end, 6 * 30 + 60, "out of fuel")
end)

SimTest.add("crank hotwire: only about a third of the wrecks can be started, and they spark", function()
    local game = setup()
    Settings.set("hotwire", "any")
    Settings.set("hotwireChance", 0.33)
    local p = game.player.position
    local can = 0
    for i = 1, 60 do
        local w = Wreck(p.x + 200 + i, p.y, "gunship")
        if w.hotwire then can += 1 end
        w:destroy()
    end
    SimTest.expect(can > 8 and can < 35, "about a third can be hotwired: " .. can .. " of 60")
    SimTest.expect(Wreck(p.x + 200, p.y, "boss").hotwire ~= nil, "the boss's always can")
    Settings.reset()
end)
