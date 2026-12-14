---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- Phase 4: the game-over/loadout screen, run modifiers, starting weapons,
-- unlocks and the daily challenge. Each sim run starts with a fresh save,
-- so everything begins locked.

local gfx <const> = playdate.graphics

local ALL_UNLOCKED <const> = {kills = 999, harpoonKills = 99, airborneKills = 99, bossKills = 9,
    soldiers = 99, bestWave = 99, bestScore = 1e7}

local function die(game)
    game.player.health = 0
    SimTest.waitFrames(2)
    SimTest.expect(game.gameOverScreen:isShowing(), "game over screen")
end

local function press(game, button)
    game.gameOverScreen.inputHandler[button .. "ButtonDown"]()
    SimTest.waitFrames(1)
end

SimTest.add("loadout: fresh save shows the screen with only the standard loadout", function()
    Save.set("stats", {})
    Save.set("loadout", {modifier = "standard", weapon = "MACHINE_GUN"})
    local game = H.freshGame()
    game.score.total = 900
    die(game)
    local screen = game.gameOverScreen
    SimTest.expect(screen.summary:find("Score 900", 1, true) ~= nil, "score shown: " .. screen.summary)
    SimTest.expectEq(screen:modifier().id, "standard", "standard modifier")
    SimTest.expectEq(screen:weapon(), "MACHINE_GUN", "machine gun")
    SimTest.screenshot("70_game_over")

    -- a locked choice can't be started
    press(game, "right")
    SimTest.expectEq(screen:modifier().id, "glass", "right cycles the modifier")
    SimTest.expect(not screen:selectionUnlocked(), "glass cannon is locked on a fresh save")
    SimTest.screenshot("71_locked_choice")
    press(game, "A")
    SimTest.expect(screen:isShowing(), "A does nothing on a locked choice")
    press(game, "left")
    press(game, "A")
    SimTest.expect(not screen:isShowing() and game.playing, "A starts the next run")
end)

SimTest.add("loadout: an unlocked modifier and weapon apply to the next run", function()
    Save.set("stats", ALL_UNLOCKED)
    local game = H.freshGame()
    die(game)
    local screen = game.gameOverScreen
    press(game, "right")                       -- modifier: glass cannon
    press(game, "down")                        -- weapon row
    press(game, "right")                       -- uzis
    press(game, "right")                       -- shotgun
    SimTest.expectEq(screen:modifier().id, "glass", "glass cannon picked")
    SimTest.expectEq(screen:weapon(), "SHOTGUN", "shotgun picked")
    SimTest.screenshot("72_loadout")
    press(game, "A")
    SimTest.waitFrames(2)
    SimTest.expectEq(game.player.maxHealth, 50, "glass cannon: half health")
    SimTest.expectEq(game.gun.gun.name, "SHOTGUN", "starts holding the shotgun")
    SimTest.expectEq(#game.inventory.guns, 2, "machine gun plus the shotgun")
    -- 3x damage
    local heli = H.pinHelicopter(game)
    heli:hit({ammo = {damage = 10}})
    SimTest.expectEq(heli.health, 70, "glass cannon triples damage")
    SimTest.waitFrames(3)
    SimTest.expectEq(game.hud.values.maxHealth, 50, "HUD health bar uses the lower max")
    Save.set("loadout", {modifier = "standard", weapon = "MACHINE_GUN"})
end)

SimTest.add("loadout: no crates doubles the score; late start begins at wave 3", function()
    Save.set("stats", ALL_UNLOCKED)
    Save.set("loadout", {modifier = "nocrates", weapon = "MACHINE_GUN"})
    local game = H.freshGame()
    game:newGame()
    SimTest.waitFrames(2)
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli.ageFrames = 1000
    heli:takeDown()
    SimTest.expectEq(game.score.total, 200, "double score")
    SimTest.waitUntil(function() return heli.exploded end, 60, "crash")
    SimTest.waitFrames(2)
    SimTest.expectEq(H.countTagged("crate"), 0, "no crate dropped")

    Save.set("loadout", {modifier = "latestart", weapon = "MACHINE_GUN"})
    game:newGame()
    SimTest.waitFrames(2)
    SimTest.expectEq(game.director.wave, 3, "starts at wave 3")
    Save.set("loadout", {modifier = "standard", weapon = "MACHINE_GUN"})
end)

SimTest.add("unlocks: progress is saved across runs and new unlocks are announced", function()
    Save.set("stats", {})
    local game = H.freshGame()
    -- reach wave 2 and get two harpoon kills this run
    game.director.wave = 2
    game.run.harpoonKills = 2
    die(game)
    local stats = Save.get("stats")
    SimTest.expectEq(stats.bestWave, 2, "best wave saved")
    SimTest.expectEq(stats.harpoonKills, 2, "harpoon kills saved")
    local news = game.gameOverScreen.r.newUnlocks
    SimTest.expect(#news == 1 and news[1].id == "UZI", "uzis announced")
    SimTest.screenshot("73_new_unlock")

    press(game, "A")
    SimTest.waitFrames(2)
    game.run.harpoonKills = 1
    die(game)
    SimTest.expectEq(Save.get("stats").harpoonKills, 3, "kills add up across runs")
    SimTest.expect(Progress.isUnlocked("SPEAR", Save.get("stats")), "harpoon unlocked")
    press(game, "A")
end)

SimTest.add("unlocks: a-bomb crates only drop once unlocked", function()
    Save.set("stats", {})
    local game = H.freshGame()
    local found = false
    for _ = 1, 60 do
        local c = Crate(200)
        if c.itemName == "ABOMB" then found = true end
        c:pickUp()
    end
    SimTest.expect(not found, "no a-bomb crates while locked")
    Save.set("stats", ALL_UNLOCKED)
    for _ = 1, 60 do
        local c = Crate(200)
        SimTest.expect(c.itemName ~= "ABOMB", "current run keeps its manifest")
        c:pickUp()
    end
    game:newGame(1234)
    for _ = 1, 60 do
        local c = Crate(200)
        if c.itemName == "ABOMB" then found = true end
        c:pickUp()
    end
    SimTest.expect(found, "a-bomb crates once unlocked")
end)

SimTest.add("daily: same helicopters and crates every time today, fixed loadout, own best", function()
    Save.set("stats", ALL_UNLOCKED)
    Save.set("loadout", {modifier = "glass", weapon = "RPG"})
    local game = H.freshGame()
    game.mode = "daily"

    local function sequence()
        game:newGame()
        SimTest.waitFrames(1)
        local out = {}
        for i = 1, 12 do
            game.director.wave = 1 + i // 3
            local h = game.director:nextHelicopter()
            out[#out + 1] = h.kind .. ":" .. h.pattern
        end
        for _ = 1, 6 do
            local c = Crate(200)
            out[#out + 1] = c.itemName
            c:pickUp()
        end
        return table.concat(out, ",")
    end
    local a, b = sequence(), sequence()
    SimTest.expectEq(a, b, "same sequence twice in a day")
    SimTest.expectEq(game.loadout.modifier, "standard", "daily ignores the chosen modifier")
    SimTest.expectEq(game.gun.gun.name, "MACHINE_GUN", "daily starts with the machine gun")

    game.score.total = 4321
    die(game)
    local seed = game:today()
    SimTest.expectEq(Save.get("daily").seed, seed, "daily best saved for today")
    SimTest.expectEq(Save.get("daily").best, 4321, "daily best")
    SimTest.expect(game.gameOverScreen.r.daily, "daily screen")
    SimTest.screenshot("74_daily_over")
    -- the normal best isn't touched by the daily
    SimTest.expect(Save.get("bestScore") ~= 4321, "normal best kept separate")
    game.mode = "normal"
    Save.set("loadout", {modifier = "standard", weapon = "MACHINE_GUN"})
    press(game, "A")
end)
