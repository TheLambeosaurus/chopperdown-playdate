---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- The moon: low gravity, landers instead of helicopters, the general's
-- moon buggy, the moon rabbit, rover, cow and dish, the moon folk in their
-- lava tube, and the band's songs for each map.

local gfx <const> = playdate.graphics

local function firstOf(cls)
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if H.isA(s, cls) then return s end
    end
end

local function onMoon()
    local game = H.freshGame()
    game:loadLevel("moon")
    game.sky:set("clear")
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli:stopFlying()
    heli.phase = "hover"
    heli.hoverLeft = math.huge
    heli:moveTo(-400, -100)
    heli.gun:stopShooting()
    SimTest.waitFrames(30)
    SimTest.waitUntil(function() return game.player.onGround end, 200, "player lands on the moon")
    return game, heli
end

local function standAt(game, x, y)
    local p = game.player
    p.position.x, p.position.y = x, y or 100
    p.vx, p.vy = 0, 0
    p.onGround = false
    p:moveTo(p.position.x, p.position.y)
    SimTest.waitFrames(2)
    SimTest.waitUntil(function() return p.onGround end, 200, "landing at " .. x)
end

SimTest.add("moon: the Sea of Tranquility is in the rotation, with landers, a rabbit, a rover and the cow", function()
    local game, heli = onMoon()
    SimTest.expectEq(Level.current.title, "SEA OF TRANQUILITY", "its banner")
    local found = false
    for _, name in ipairs(Director.LEVELS) do found = found or name == "moon" end
    SimTest.expect(found, "in the level rotation")
    SimTest.expect(heli.isLander, "a lander, not a helicopter")
    SimTest.expect(heli.pilot == nil, "no pilot hanging out of a lander")
    SimTest.expect(firstOf(MoonRabbit) ~= nil and firstOf(Rover) ~= nil, "the moon rabbit and a rover")
    SimTest.expect(firstOf(CowJump) ~= nil and firstOf(DishAndSpoon) ~= nil, "the cow and the dish and spoon")
    SimTest.expect(Map.current:groundY(PLAYER_START_X) >= 200, "solid ground at the start")
    heli:moveTo(game.player.position.x - 40, 40)
    SimTest.waitFrames(10)
    SimTest.screenshot("moon_01_start")
    standAt(game, 450)
    SimTest.waitFrames(10)
    SimTest.screenshot("moon_02_base")
    standAt(game, 820, 60)
    SimTest.expect(game.player.position.y <= 142, "up on the crashed lander")
    SimTest.waitFrames(10)
    SimTest.screenshot("moon_03_lander")
    standAt(game, 1000)
    Map.current.cow:jump()
    SimTest.waitFrames(50)
    SimTest.screenshot("moon_04_cow")
end)

SimTest.add("moon: low gravity makes for big floaty jumps", function()
    local game = onMoon()
    local p = game.player
    standAt(game, 140)
    SimTest.expectEq(p:footing(), Player.FOOTING.moon, "moon footing")
    local y0 = p.position.y
    p.vy = -390
    p.onGround = false
    local top, frames = y0, 0
    repeat
        SimTest.waitFrames(1)
        frames += 1
        top = math.min(top, p.position.y)
    until (p.onGround and frames > 3) or frames > 200
    SimTest.expect(y0 - top > 90, ("a big jump: %.0f px"):format(y0 - top))
    SimTest.expect(frames > 18, "and a long one: " .. frames .. " frames")
end)

SimTest.add("moon: landers leave when the level does, helicopters come back", function()
    local game, heli = onMoon()
    SimTest.expect(heli.isLander, "a lander")
    game:loadLevel("jungle")
    SimTest.waitFrames(2)
    local still = false
    for _, s in ipairs(gfx.sprite.getAllSprites()) do still = still or s == heli end
    SimTest.expect(not still, "the lander's gone")
    local new = game:spawnHelicopter()
    SimTest.expect(not new.isLander, "a helicopter in the jungle")
end)

SimTest.add("moon: the general drives a moon buggy", function()
    local game = onMoon()
    standAt(game, 140)
    local jeep = game:spawnJeep(1)
    SimTest.expectEq(jeep.modelName, "buggy", "a moon buggy")
    jeep.grenadeLeft = math.huge
    SimTest.waitUntil(function() return jeep.onGround end, 300, "it lands")
    SimTest.waitFrames(20)
    SimTest.screenshot("moon_05_buggy")
end)

SimTest.add("bands: the moon folk, every one, and their cave full", function()
    local game = onMoon()
    Settings.set("bandPerMap", "on")
    SimTest.waitFrames(2)
    SimTest.expectEq(game.band.key, "moon", "the moon folk on the moon")
    SimTest.expectEq(Music.state.song, "clair de lune", "playing the moon's first song")
    if SimTest.outDir and playdate.simulator then
        local members = Bands.LIST.moon.members
        local sheet = gfx.image.new(4 * 40, 3 * 48, gfx.kColorWhite)
        gfx.pushContext(sheet)
            for i, name in ipairs(members) do
                local img = Creatures.image(name, 3)
                local col, row = (i - 1) % 4, (i - 1) // 4
                img:draw(col * 40 + 4, row * 48 + 46 - select(2, img:getSize()))
            end
        gfx.popContext()
        playdate.simulator.writeToFile(sheet:scaledImage(4), SimTest.outDir .. "/moon_06_band.png")
    end
    game.band:setMembers(11)
    SimTest.waitFrames(5)
    if SimTest.outDir and playdate.simulator then
        playdate.simulator.writeToFile(game.band:caveSnapshot():scaledImage(3), SimTest.outDir .. "/moon_07_cave.png")
    end
    Bands.resetAll()
    Settings.reset()
end)

SimTest.add("songs: every map's songs play on the Playdate's sequencer", function()
    local game = H.freshGame()
    SimTest.expectEq(#Music.SONGS, 24, "three shared and 21 map songs")
    for _, s in ipairs(Music.SONGS) do
        Settings.set("bandSong", s.key)
        SimTest.waitFrames(2)
        SimTest.expectEq(Music.state.song, s.key, "plays " .. s.key)
    end
    Settings.reset()
end)
