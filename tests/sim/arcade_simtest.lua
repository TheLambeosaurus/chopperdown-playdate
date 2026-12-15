---@diagnostic disable: need-check-nil -- scenarios require specific spawned objects
local T = SimTest
local function press(g, name)
    g.gameOverScreen.inputHandler[name .. "ButtonDown"]()
    T.waitFrames(2)
end

T.add("arcade: local rankings, initials, awards, jukebox and instant retry", function()
    Save.reset()
    local g = H.freshGame()
    T.screenshot("arcade_intro")
    for _, n in ipairs({150, 800, 1275, 125, 1600, 825}) do
        g:newGame()
        g.score.total = n
        g:gameOver()
    end
    local screen = g.gameOverScreen
    T.expectEq(screen.r.record.rank, 3, "third place")
    T.waitFrames(2)
    T.screenshot("arcade_result")
    press(g, "B")
    T.screenshot("arcade_scores")
    press(g, "up")
    press(g, "up")
    T.screenshot("arcade_sign")
    press(g, "A")
    T.expectEq(Records.read("standard").rows[3].initials, "ZOU", "signature")
    press(g, "down")
    T.screenshot("arcade_detail")
    press(g, "right")
    press(g, "B")
    press(g, "down")
    T.screenshot("arcade_loadout")
    press(g, "B")
    Save.set("band", 11)
    press(g, "up")
    press(g, "right")
    press(g, "A")
    T.expectEq(Music.state.members, 11, "full arrangement")
    T.screenshot("arcade_jukebox")
    press(g, "down")
    press(g, "A")
    T.expect(Save.get("reduceShake"), "comfort switch")
    press(g, "down")
    press(g, "A")
    T.screenshot("arcade_awards")
    press(g, "B")
    press(g, "B")
    press(g, "A")
    T.expect(g.playing, "retry from scores")
    Debug.godMode = true
    T.waitFrames(1)
    Debug.godMode = false
    g:gameOver()
    T.expectEq(Records.read("standard").count, 6, "assists invalidate the whole run")
    T.waitFrames(2)
    T.screenshot("arcade_practice")
    Save.reset()
end)

T.add("arcade: mode confirmation and Daily retry keep Normal gear", function()
    Save.set("stats", Debug.ALL_STATS)
    Save.set("loadout", {weapon="RPG", modifier="nocrates"})
    local g = H.freshGame()
    g.director.wave = 2
    g:startWave()
    T.expectEq(H.countTagged("crate"), 0, "no gold crate")
    g.pendingMode = "daily"
    T.waitFrames(2)
    T.screenshot("arcade_switch")
    T.tap(H.B)
    T.expectEq(g.mode, "normal", "decline switch")
    g.pendingMode = "daily"
    T.tap(H.A)
    T.expectEq(g.mode, "daily", "confirm switch")
    local start = g.runDate
    g.runDate = start - 1
    g.score.total = 753
    g:gameOver()
    T.expectEq(Save.get("daily").seed, start - 1, "rank by start date")
    T.waitFrames(2)
    T.screenshot("arcade_daily")
    press(g, "A")
    T.expectEq(Save.get("loadout").weapon, "RPG", "no overwrite")
    T.expectEq(g.runDate, start, "new challenge")
    g.mode = "normal"
    Save.reset()
end)

T.add("arcade: same Daily inputs reproduce gameplay across visual noise", function()
    local g = H.freshGame()
    g.mode = "daily"
    local function replay(noise)
        g:newGame(20261213)
        local log = {tostring(g.jeepDelay)}
        T.hold(H.B)
        for f=1,330 do
            if noise then for _=1,5 do math.random() end end
            T.waitFrames(1)
            if f%30==0 then
                local h = g.helicopter
                log[#log+1] = ("%d %d %d %s"):format(g.player.health, g.score.total, math.floor(h.x), h.phase)
            end
        end
        T.release(H.B)
        for _, c in ipairs(H.spritesTagged("crate")) do log[#log+1] = c.itemName .. math.floor(c.x) end
        return table.concat(log, "|")
    end
    playdate.display.setRefreshRate(15)
    local first = replay(false)
    playdate.display.setRefreshRate(50)
    local second = replay(true)
    playdate.display.setRefreshRate(30)
    T.expectEq(second, first, "same play")
    g.mode = "normal"
end)

T.add("arcade: long jump keeps the player in frame on every map", function()
    local g = H.freshGame()
    Debug.godMode = true
    for _, key in ipairs(Director.LEVELS) do
        g:loadLevel(key)
        g.player.jetFuel = 60
        T.waitFrames(10)
        T.hold(H.A)
        T.just[H.A] = true
        for f=1,75 do
            T.waitFrames(1)
            T.expect(g.player.y >= 35, key .. " player in frame")
            if f == 58 then T.screenshot("arcade_jump_" .. key) end
        end
        T.release(H.A)
    end
    Debug.godMode = false
end)

T.add("arcade: timed pickup, air catch, selector and crank priority", function()
    Save.reset()
    local g = H.freshGame()
    local harpoon = false
    for _, kind in ipairs(Crate.pool()) do if kind.item == "SPEAR" then harpoon = true end end
    T.expect(harpoon, "fresh harpoon drops")
    H.pinHelicopter(g)
    g.inventory:addGun("RPG")
    local a, b = Crate(300, "UZI"), Crate(350, "RAIL")
    a.drop = {}
    b.drop = a.drop
    T.tap(H.A)
    g.player.onPickup(a)
    g.player.onPickup(b)
    T.expectEq(g.score.total, 250, "one bonus per craft")
    T.tap(H.UP)
    T.waitFrames(1)
    T.expectEq(g.gun.gun.name, "RAIL", "direct equip")
    T.tap(H.B)
    for _ = 1, 2 do T.tap(H.UP) T.waitFrames(1) end
    T.expectEq(g.gun.gun.name, "RAIL", "returned to same item")
    T.expect(not g.gun:canFire(), "switching preserves the cooldown")
    T.waitFrames(1)
    T.hold(H.UP)
    T.just[H.UP] = true
    T.waitFrames(12)
    T.tap(H.RIGHT)
    T.screenshot("arcade_selector")
    T.release(H.UP)
    T.waitFrames(2)
    T.expectEq(g.gun.gun.name, "RPG", "release to equip")
    T.waitUntil(function() return g.player.onGround end, 80, "landing")
    g.inventory.currentIdx = 1
    local w = Wreck(g.player.x, g.player.y, "boss")
    local c = Crate(240, "UZI")
    local x = c.x
    H.crank(0, 24)
    T.waitFrames(12)
    T.expect(w.hotwire > 0, "cranking the wreck")
    T.expectEq(c.x, x, "no chute movement")
    T.expectEq(g.gun.lastShotMS, nil, "no unwanted fire")
    T.screenshot("arcade_boarding")
end)

T.add("arcade: Normal opening gives a ride, nearby gear and a warned pass", function()
    Save.reset()
    local g = H.freshGame()
    g.mode = "normal"
    g:newGame(42)
    T.waitFrames(3)
    local first = H.pinHelicopter(g)
    first:takeDown()
    T.waitUntil(function() return g.guide.firstRide ~= nil end, 60, "wreck lands")
    local w = g.guide.firstRide
    T.expectEq(w.hotwire, 0, "guaranteed ride")
    local found = false
    for _, c in ipairs(H.spritesTagged("crate")) do
        if c.itemName == "UZI" and math.abs(c.x - g.player.x) <= 90 then found = true end
    end
    T.expect(found, "first gear within a dash")
    T.hold(w.x > g.player.x and H.RIGHT or H.LEFT)
    T.waitUntil(function() return Crank.focus == w end, 45, "docked prompt in reach")
    T.releaseAll()
    T.screenshot("arcade_first_ride")
    H.crank(0, 36)
    T.waitUntil(function() return g.player.vehicle ~= nil end, 55, "boarding")
    T.expectEq(g.player.vehicle.tag, "playerheli", "flying")
    T.waitFrames(4)
    T.screenshot("arcade_takeoff")
    local second = g.helicopter
    second:takeDown()
    T.waitUntil(function() return g.helicopter ~= second end, 60, "third craft")
    T.expect(g.helicopter.openingPass, "third pass")
    T.expectEq(g.helicopter.phase, "strafe", "starts low")
    T.expect(g.guide.lowPass > 0, "warning")
end)

T.add("arcade: map lessons and the seven-map result", function()
    Save.reset()
    local g = H.freshGame()
    g.director.wave = 5
    g:startWave()
    T.expect(g.run.reef, "reached the reef at 40+")
    T.waitFrames(90)
    T.expectEq(g:aliveHelicopters(), 0, "safe swim")
    T.screenshot("arcade_swim")
    T.waitFrames(50)
    T.expectEq(g.helicopter.kind, "boss", "boss arrives")
    g:newGame(1234)
    g.helicopter:destroy()
    g.helicopters = {}
    g.director.wave = 9
    g:startWave()
    T.waitFrames(92)
    T.expectEq(g.map.gas[1].state, "fat", "first bubble ready")
    T.expect(#g.soldiers >= 1, "first gas target")
    T.screenshot("arcade_gas")
    g.map.gas[1]:hit()
    T.expect(g.run.soldiers >= 1, "chain reaction")
    g.director.wave = 11
    g:startWave()
    g.map.wind:gust(1)
    T.waitUntil(function() return g.player.onGround end, 20, "touch down")
    T.holdFor(H.A, 8)
    T.screenshot("arcade_wind")
    T.expect(g.guide.wind:isVisible(), "landing arrow")
    g.director.wave = 15
    g:startWave()
    g.run.kills, g.run.airborneKills, g.run.harpoonKills, g.run.soldiers = 60, 6, 4, 12
    g.score.total, g.helisDestroyed = 12345, 60
    g.run.lastHit = "Patrol boat"
    g:gameOver()
    T.waitFrames(2)
    T.expect(Save.get("stats").loop, "full circuit recorded")
    T.screenshot("arcade_loop")
    press(g, "up")
    press(g, "down")
    press(g, "down")
    press(g, "A")
    T.screenshot("arcade_all_awards")
    Save.reset()
end)

T.add("onboarding: opening and pickup prompts stay readable over targeting markers", function()
    Save.reset()
    local g = H.freshGame()
    T.waitUntil(function() return g.player.onGround end, 60, "landing")
    local guide = g.guide
    T.expect(guide.label:isVisible() and guide.text:find("Hold B"), "first action visible")
    for _, marker in ipairs({guide.lock, guide.ready, guide.notch}) do
        T.expect(guide.label:getZIndex() > marker:getZIndex(), "hint draws above the reticle")
    end
    T.expect(guide.label:getZIndex() < guide.danger:getZIndex(), "danger keeps priority")
    local drop = Crate(g.player.x, "UZI")
    g.player.onPickup(drop)
    T.waitFrames(1)
    T.expect(guide.text == guide.pickup and guide.text:find("UP"), "prompt for collected gear")
    T.tap(H.UP)
    T.waitFrames(1)
    T.expectEq(g.gun.gun.name, "UZI", "release equips the drop")
    T.expect(guide.text ~= guide.pickup, "expired pickup prompt cleared")
end)
