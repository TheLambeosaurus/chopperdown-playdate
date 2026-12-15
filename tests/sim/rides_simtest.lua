---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- The general's rides by level (a Bv206 on the snowfield, an NR-1 sub on
-- the reef), hijacking them, and what riding gives you.

local gfx <const> = playdate.graphics

local function firstOf(cls)
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if H.isA(s, cls) then return s end
    end
end

-- a level with the helicopter parked out of the way
local function onLevel(name)
    local game = H.freshGame()
    game:loadLevel(name)
    game.sky:set("clear")
    local heli = H.spawnOnly(game, "gunship", "hover")
    heli:stopFlying()
    heli.phase = "hover"
    heli.hoverLeft = math.huge
    heli:moveTo(-400, -100)
    heli.gun:stopShooting()
    SimTest.waitFrames(30)
    SimTest.waitUntil(function() return game.player.onGround end, 200, "player lands in " .. name)
    return game
end

local function landed(jeep)
    SimTest.waitUntil(function() return jeep.vy == 0 and jeep.onGround end, 150, "the ride to land")
end

-- destroys it, climbs into the wreck and drives a little
local function hijack(game, jeep)
    jeep:hit(H.fakeShot(999))
    local ride = firstOf(RideJeep) --[[@as RideJeep]]
    SimTest.expect(ride ~= nil, "a wreck to drive")
    SimTest.expectEq(ride.model, jeep.model, "the same ride")
    SimTest.waitFrames(5)
    local player = game.player
    player.position.x = ride.x
    player:moveTo(player.position.x, player.position.y)
    H.crank(0, 40)
    SimTest.waitUntil(function() return player.vehicle == ride end, 40, "climbing in")
    H.crank(0, 15)
    SimTest.waitFrames(20)
    H.crank(0, 0)
    return ride
end

SimTest.add("rides: the snow general drives a Bv206, and you can take it", function()
    local game = onLevel("snow")
    local jeep = game:spawnJeep(1)
    SimTest.expectEq(jeep.modelName, "bv206", "a Bv206 on the snowfield")
    jeep.grenadeLeft = math.huge
    landed(jeep)
    local x = jeep.x
    SimTest.waitFrames(20)
    SimTest.expect(jeep.x ~= x, "it drives")
    SimTest.expect(jeep.gunner:isAlive(), "a gunner in the roof hatch")
    SimTest.screenshot("rides_01_bv206")
    hijack(game, jeep)
    SimTest.screenshot("rides_02_bv206_hijacked")
end)

SimTest.add("rides: the reef general crawls the sea floor in an NR-1 and fires torpedoes", function()
    local game = onLevel("reef")
    Debug.godMode = true
    local jeep = game:spawnJeep(1)
    SimTest.expectEq(jeep.modelName, "nr1", "a sub on the reef")
    SimTest.expect(not jeep.gunner:isAlive(), "no gunner on a sub")
    jeep.chargeCooldown = math.huge
    landed(jeep)
    SimTest.expect(jeep.y > Levels.REEF_SURFACE_Y + 60, "down on the sea floor")
    jeep.facingLeft = jeep.x > game.player.position.x
    jeep.grenadeLeft = 1
    SimTest.waitUntil(function() return firstOf(Torpedo) ~= nil end, 30, "a torpedo")
    SimTest.waitFrames(12)
    SimTest.screenshot("rides_03_nr1_torpedo")
    SimTest.waitUntil(function() return firstOf(Torpedo) == nil end, 200, "the torpedo bursts")
    hijack(game, jeep)
    SimTest.screenshot("rides_04_nr1_hijacked")
end)

SimTest.add("rides: hijacked, your gun hits harder and you take less damage", function()
    local game = onLevel("jungle")
    local player = game.player
    SimTest.expectEq(playerDamageScale(), 1, "on foot")
    local before = player.health
    player:hit(H.fakeShot(20))
    SimTest.expectEq(before - player.health, 20, "full damage on foot")
    local jeep = game:spawnJeep(1)
    landed(jeep)
    hijack(game, jeep)
    SimTest.expectEq(playerDamageScale(), 1.5, "1.5x riding")
    before = player.health
    player:hit(H.fakeShot(20))
    SimTest.expectEq(before - player.health, 15, "25% less riding")
    Settings.set("vehicleGun", 1)
    Settings.set("vehicleArmor", 0)
    SimTest.expectEq(playerDamageScale(), 1, "off: no boost")
    SimTest.tap(H.A)
    SimTest.waitFrames(2)
    Settings.set("vehicleGun", 1.5)
    SimTest.expectEq(playerDamageScale(), 1, "back on foot")
end)

-- ------------------------------------------------------------------ boats

-- replaces whatever is around with one helicopter (or boat) from Game:spawnSpec
local function spawnFromGame(game, kind, pattern)
    for _, heli in ipairs(game.helicopters) do heli:destroy() end
    game.helicopters = {}
    game.spawnDelay = math.huge
    return game:spawnSpec({kind = kind, pattern = pattern}) --[[@as Helicopter]]
end

SimTest.add("boats: on the reef, patrol boats ride the surface instead of helicopters", function()
    local game = onLevel("reef")
    Debug.godMode = true
    local boat = spawnFromGame(game, "gunship", "hover")
    SimTest.expect(boat.isBoat, "a boat on the water")
    SimTest.expect(boat.pilot == nil, "no pilot waving from a boat")
    SimTest.waitUntil(function() return boat.phase == "hover" end, 150, "pulls up over the player")
    SimTest.expectEq(boat.y, boat:waterY(), "on the surface")
    local _, ay = boat:aimPoint()
    SimTest.expect(ay > Levels.REEF_SURFACE_Y - 12 and ay < Levels.REEF_SURFACE_Y + 4, "aim at the hull: " .. ay)
    SimTest.waitFrames(30)
    SimTest.screenshot("rides_05_boat")
    -- a small fast one for the scouts
    local scout = game:spawnSpec({kind = "scout", pattern = "strafe"}) --[[@as Helicopter]]
    SimTest.expect(scout.isBoat and scout.scale < 1, "a speedboat")
    SimTest.waitFrames(20)
    SimTest.expectEq(scout.y, scout:waterY(), "the speedboat stays on the water")
    -- sunk
    boat:hit(H.fakeShot(9999))
    SimTest.expectEq(boat.phase, "crash", "going down")
    SimTest.waitFrames(20)
    SimTest.expect(boat.exploded or boat.y > boat:waterY() + 10, "sinking")
    SimTest.screenshot("rides_06_boat_sinking")
    SimTest.waitUntil(function() return boat.exploded end, 90, "on the bottom")
end)

SimTest.add("boats: they go when the level leaves the water, and helicopters come back", function()
    local game = onLevel("reef")
    local boat = spawnFromGame(game, "gunship", "hover")
    SimTest.waitFrames(5)
    game:loadLevel("jungle")
    local still = false
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if s == boat then still = true end
    end
    SimTest.expect(not still, "the boat's gone")
    SimTest.expectEq(#game.helicopters, 0, "none left over")
    game.spawnDelay = 0
    SimTest.waitFrames(2)
    SimTest.expect(#game.helicopters == 1 and not game.helicopters[1].isBoat, "a helicopter again")
    game:loadLevel("reef")
    SimTest.expectEq(#game.helicopters, 0, "the helicopter gives way to boats")
end)

-- ------------------------------------------------------------ battleship

SimTest.add("battleship: the reef boss rides the surface, weak points below the waterline", function()
    local game = onLevel("reef")
    Debug.godMode = true
    local p = game.player
    p.position.x = 600
    p:moveTo(p.position.x, p.position.y)
    SimTest.waitFrames(20)
    local boss = spawnFromGame(game, "boss", "boss") --[[@as Boss]]
    SimTest.expect(boss.design == BossDesigns.battleship, "a battleship on the water")
    SimTest.waitUntil(function() return boss.phase == "fight" end, 200, "steams in")
    SimTest.expectEq(boss.y, boss.design.hoverY, "on the surface")
    for _, part in ipairs(boss.parts) do
        local _, top = part:getBounds()
        SimTest.expect(top >= Levels.REEF_SURFACE_Y, part.name .. " below the waterline, where you swim")
    end
    SimTest.waitFrames(10)
    SimTest.screenshot("rides_07_battleship")
    local tubes, sonar, screws, core = boss.parts[1], boss.parts[2], boss.parts[3], boss.parts[4]
    SimTest.expect(core.shielded, "the magazine's behind armour")
    -- each attack
    SimTest.waitUntil(function() return firstOf(Torpedo) ~= nil end, 200, "torpedoes from the bow")
    SimTest.waitUntil(function() return firstOf(DepthCharge) ~= nil end, 300, "depth charges off the stern")
    SimTest.waitFrames(15)
    SimTest.screenshot("rides_08_battleship_charges")
    sonar.cooldown, sonar.warn = 0, 0
    SimTest.waitUntil(function() return H.countClass(Bomb) >= 3 end, 60, "a salvo plunging in")
    SimTest.waitFrames(6)
    SimTest.screenshot("rides_09_battleship_salvo")
    -- wreck the outer parts: the magazine opens
    for _, part in ipairs({tubes, sonar, screws}) do boss:hitPart(part, H.fakeShot(999)) end
    SimTest.expect(boss.enraged and not core.shielded, "magazine exposed")
    SimTest.waitFrames(20)
    SimTest.screenshot("rides_10_battleship_exposed")
    boss:hitPart(core, H.fakeShot(999))
    SimTest.expectEq(boss.phase, "crash", "going down")
    SimTest.waitFrames(40)
    SimTest.screenshot("rides_11_battleship_sinking")
    SimTest.waitUntil(function() return boss.exploded end, 300, "sunk")
end)

SimTest.add("rides: in a hijacked car the gatling is your only gun, never runs dry, and sprays", function()
    local game = onLevel("jungle")
    Settings.set("carGatling", "on")
    Settings.set("carGatlingRate", 2)
    local before = game.gun.gun
    local jeep = game:spawnJeep(1)
    jeep.grenadeLeft = math.huge
    landed(jeep)
    local ride = hijack(game, jeep)
    SimTest.waitFrames(2)
    SimTest.expect(game.gun.gun.vehicleOnly, "the car's gatling")
    SimTest.expectEq(game.gun.gun.label, "gatling", "labelled gatling")
    -- up doesn't switch guns while you drive
    SimTest.tap(H.UP)
    SimTest.waitFrames(2)
    SimTest.expect(game.gun.gun.vehicleOnly, "still the gatling")
    local fired = 0
    local onBullet = Bullet.init
    Bullet.init = function(self, ...)
        onBullet(self, ...)
        if self.ammo and self.ammo.isPlayerShooting then fired += 1 end
    end
    SimTest.holdFor(H.B, 15)
    Bullet.init = onBullet
    SimTest.expect(fired >= 25, "a huge rate: " .. fired .. " rounds in 15 frames")
    SimTest.screenshot("rides_12_car_gatling")
    -- hop out: your own gun back
    SimTest.tap(H.A)
    SimTest.waitFrames(3)
    SimTest.expect(game.player.vehicle ~= ride, "out of the car")
    SimTest.expect(not game.gun.gun.vehicleOnly, "the gatling stays with the car")
    SimTest.expectEq(game.gun.gun, before, "your own gun back")
    Settings.reset()
end)

SimTest.add("rides: driving or flying, crates you touch are picked up", function()
    local game = onLevel("jungle")
    local jeep = game:spawnJeep(1)
    jeep.grenadeLeft = math.huge
    landed(jeep)
    local ride = hijack(game, jeep)
    local before = #game.inventory.guns
    local crate = Crate(ride.x, "SHOTGUN")
    crate:moveTo(ride.x - crate.width / 2, ride.y - crate.height)
    SimTest.waitUntil(function() return #game.inventory.guns > before end, 300, "the car picks up the crate")
    SimTest.expect(game.player.vehicle == ride, "still driving")
end)

SimTest.add("rides: a crate of a gun you've got adds its ammo, and says so", function()
    local game = onLevel("jungle")
    game.inventory:addGun("RPG")
    local _, rpg = game.inventory:findGun("RPG")
    local ammo = rpg.ammo
    local p = game.player.position
    local crate = Crate(p.x, "RPG")
    crate:moveTo(p.x - crate.width / 2, p.y - crate.height)
    SimTest.waitUntil(function() return rpg.ammo > ammo end, 300, "ammo added")
    SimTest.expectEq(rpg.ammo, ammo + GUN_TYPE.RPG.ammo, "a crate's worth")
    local said = false
    for _, s in ipairs(playdate.graphics.sprite.getAllSprites()) do
        local popup = s --[[@as any]]
        if H.isA(s, Popup) and popup.lines and table.concat(popup.lines, " "):find("RPG AMMO", 1, true) then said = true end
    end
    SimTest.expect(said, "a pop-up says how much")
end)

SimTest.add("rides: in a hotwired chopper the door minigun is your only gun", function()
    local game = onLevel("jungle")
    local p = game.player
    PlayerHeli(p.position.x, p.position.y, p)
    SimTest.waitFrames(3)
    SimTest.expect(game.gun.gun.vehicleOnly and game.gun.gun.label == "minigun", "the chopper's minigun")
    SimTest.tap(H.UP)
    SimTest.waitFrames(2)
    SimTest.expectEq(game.gun.gun.label, "minigun", "up doesn't switch guns")
    p.vehicle:bailOut(p)
    SimTest.waitFrames(3)
    SimTest.expect(not game.gun.gun.vehicleOnly, "your own gun back when you bail out")
end)

SimTest.add("rides: vehicle stream preserves individual sweeps, cover, and restart cleanup", function()
    local game = onLevel("jungle")
    local count = 0
    local function obstacle(x,tag)
        local s = gfx.sprite.addEmptyCollisionSprite(x,90,4,20) --[[@as any]]
        s.tag = tag
        s.hit = function(_,shot)
            SimTest.expectEq(shot.ammo, AMMO_TYPE.MACHINEGUN_BULLET, "vehicle ammo")
            count += 1
            return true
        end
        return s
    end
    local cover = obstacle(126,"wall")
    local target = obstacle(132,"soldier")
    -- The pickup overlaps both sweeps. Discarding a transparent candidate
    -- must never discard a wall or a target from the same query.
    local pickup = obstacle(126,"crate")
    pickup:setTag(STREAM_PASS_THROUGH)
    local function pair()
        game.busyUntil = RunClock.frame + 10
        for i=1,2 do Bullet.vehicle(120,96+i,0,AMMO_TYPE.MACHINEGUN_BULLET) end
        SimTest.waitFrames(4)
    end
    pair()
    SimTest.expectEq(count,0,"cover stops the pair")
    cover:remove()
    pair()
    SimTest.expectEq(count,2,"both shots register")
    SimTest.expectEq(H.countClass(Impact),1,"only overlapping puffs were combined")
    pickup:remove()
    SimTest.expectEq(H.countClass(VehicleRounds),0,"empty layer removed")
    target:remove()
    Bullet.vehicle(120,96,0,AMMO_TYPE.MACHINEGUN_BULLET)
    game:newGame(1234)
    SimTest.waitFrames(2)
    SimTest.expectEq(H.countClass(VehicleRounds),0,"no rounds survive a restart")
end)

SimTest.add("rides: a clear stretch ends at a new obstacle on the same floor", function()
    local g = onLevel("jungle")
    local p = g.player
    local ride = RideJeep(p.x,p.y,false)
    ride:board(p)
    local start = ride.x
    H.crank(0,14)
    SimTest.waitFrames(7)
    SimTest.expect(ride.x > start+2,"moving on open ground")
    local bumper = ride.model.w/2-4
    local x = ride.x + bumper + 5
    local wall = gfx.sprite.addEmptyCollisionSprite(x,ride.y-60,8,60) --[[@as any]]
    wall.tag = "wall"
    SimTest.waitFrames(8)
    SimTest.expect(ride.x+bumper <= x+0.1,"the new wall blocks the jeep")
    wall:remove()
    SimTest.waitFrames(9)
    SimTest.expect(ride.x+bumper > x,"resumes when the obstruction clears")
    H.crank(0,0)
end)

SimTest.add("rides: busy frames thin only the display of a vehicle volley", function()
    local g = onLevel("jungle")
    local x, y = 120 - g.offsetX, 60 - g.offsetY
    for i=0,1 do Bullet.vehicle(x,y+i*16,0,AMMO_TYPE.MACHINEGUN_BULLET) end
    local layer = assert(firstOf(VehicleRounds))
    local function render(busy)
        g.busy = busy
        -- Native draw targets the display, even inside a Lua image context.
        -- Use the same surface as sprite.update on both paths.
        gfx.pushContext()
        gfx.setDrawOffset(0,0)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRect(100,50,40,40)
        layer:draw(0,0,400,240)
        gfx.popContext()
        local image = gfx.getWorkingImage()
        SimTest.expectEq(image:sample(120,60),gfx.kColorBlack,"lead tracer visible")
        return image:sample(120,76)
    end
    SimTest.expectEq(render(true),gfx.kColorWhite,"one tracer while under load")
    SimTest.expectEq(render(false),gfx.kColorBlack,"both rounds remain in the stream")
    g:newGame()
end)

SimTest.add("rides: a shared empty sweep ends before a later lane hits", function()
    local g = onLevel("jungle")
    local hits = {}
    local function sensor(x,y,name)
        local s = gfx.sprite.addEmptyCollisionSprite(x,y,3,6) --[[@as any]]
        s.tag = "soldier"
        s.hit = function()
            hits[#hits+1] = name
            s:remove()
            return true
        end
        return s
    end
    -- Both lanes cross empty space first. Only the second lane reaches
    -- the near sensor. An object between the lanes must stay untouched.
    local middle = sensor(141,73,"middle")
    sensor(141,89,"near")
    sensor(155,57,"far")
    for _,y in ipairs({60,92}) do Bullet.vehicle(120,y,0,AMMO_TYPE.MACHINEGUN_BULLET) end
    SimTest.waitFrames(8)
    SimTest.expectEq(table.concat(hits,","),"near,far","independent sweeps in contact order")
    SimTest.expectEq(H.countClass(VehicleRounds),0,"both contacts removed")
    middle:remove()
    g:newGame()
end)

SimTest.add("rides: level ground supports a parked ride and a gap does not", function()
    local g = onLevel("sky")
    local ride = RideJeep(100, g.map:groundY(100), false)
    local y = ride.y
    SimTest.expect(ride:fall() and ride.y == y, "supported with no vertical drift")
    ride:moveTo(270, DISPLAY_HEIGHT)
    SimTest.expect(not ride:fall() and ride.y > DISPLAY_HEIGHT, "empty columns are not floors")
    ride:destroy()
end)
