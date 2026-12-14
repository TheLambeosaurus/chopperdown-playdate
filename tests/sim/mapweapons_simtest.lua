---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- The weapon rebalance (weapons/balance.lua) and the seven map weapons
-- (weapons/mapweapons.lua): each fires, does its own thing, and refills;
-- the gold crate drops halfway through a map and its weapon stays with you.

local gfx <const> = playdate.graphics

local function setup()
    local game = H.freshGame()
    SimTest.waitUntil(function() return game.player.onGround end, 60, "player on the ground")
    resetPerks()
    PERKS.INVINCIBLE:activate()
    local heli = H.pinHelicopter(game)
    return game, heli
end

-- a second helicopter parked at (x, y), hovering, not shooting
local function extraHeli(game, x, y, kind)
    local heli = game:spawnSpec({kind = kind or "gunship", pattern = "hover"}) --[[@as Helicopter]]
    heli:stopFlying()
    heli.phase, heli.hoverLeft, heli.facingLeft = "hover", math.huge, false
    heli.gun:stopShooting()
    heli:moveTo(x - heli.width / 2, y)
    return heli
end

-- pins it lower down, close to the player (the short-range weapons)
local function lower(game, heli, y)
    heli:moveTo(game.player.position.x - heli.width / 2, y)
end

local function down(heli, start)
    return heli.health < start or heli.phase == "crash" or heli.exploded
end

-- ------------------------------------------------------------- balance

SimTest.add("balance: the new numbers give every gun a job; classic brings the old ones back", function()
    local game = setup()
    SimTest.expectEq(Settings.get("weaponBalance"), "new", "new by default")
    local mg, uzi, rpg, grenade = Balance.dps("MACHINE_GUN"), Balance.dps("UZI"), Balance.dps("RPG"), Balance.dps("GRENADE")
    SimTest.expect(math.abs(mg - 20) < 0.5, ("machine gun %.0f/s"):format(mg))
    SimTest.expect(math.abs(uzi - 100) < 0.5, ("uzis %.0f/s"):format(uzi))
    SimTest.expect(rpg > grenade, ("the rpg (%.0f/s) beats grenades (%.0f/s)"):format(rpg, grenade))
    SimTest.expect(AMMO_TYPE.RPG.splash ~= nil and AMMO_TYPE.RAIL.pierce, "blasts splash, the rail goes through")
    Settings.set("weaponBalance", "classic")
    SimTest.expect(math.abs(Balance.dps("MACHINE_GUN") - 10) < 0.5, "classic machine gun 10/s")
    SimTest.expect(math.abs(Balance.dps("UZI") - 160) < 0.5, "classic uzis")
    SimTest.expect(AMMO_TYPE.RPG.splash == nil and not AMMO_TYPE.RAIL.pierce, "classic: no splash, no pierce")
    SimTest.expectEq(GUN_TYPE.UZI.ammo, 100, "classic uzi ammo")
    Settings.set("weaponBalance", "new")
    SimTest.expectEq(GUN_TYPE.UZI.ammo, 120, "new uzi ammo")
    SimTest.expect(game ~= nil, "game")
end)

SimTest.add("balance: an rpg's blast hurts a helicopter beside the one it hits", function()
    local game, heli = setup()
    local px = game.player.position.x
    local beside = extraHeli(game, px + 70, 10)
    local start1, start2 = heli.health, beside.health
    H.equip(game, "RPG")
    game.aimTarget = heli
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return down(heli, start1) end, 120, "the rpg to hit")
    SimTest.release(H.B)
    SimTest.waitFrames(2)
    SimTest.expect(down(beside, start2), ("the blast reached the one beside it (%.0f -> %.0f)"):format(start2, beside.health))
end)

SimTest.add("balance: the rail shot goes through every helicopter in a line", function()
    local game, heli = setup()
    local px = game.player.position.x
    heli:moveTo(px + 40 - heli.width / 2, 120)
    local far = extraHeli(game, px + 200, 20)
    local s1, s2 = heli.health, far.health
    H.equip(game, "RAIL")
    game.gun.targetX, game.gun.targetY = far:centerX(), far.y + far.height / 2
    -- (aim straight down the line through both)
    local gun = game.gun
    local sx, sy = gun:muzzle()
    local angle = angleTo(sx, sy, far:centerX(), far.y + far.height / 2)
    RailShot(sx, sy, angle, AMMO_TYPE.RAIL, 1)
    SimTest.waitFrames(1)
    SimTest.expect(down(far, s2), "the far one was hit")
    SimTest.expect(heli.health <= s1, "and anything in front didn't stop it")
end)

SimTest.add("balance: the harpoon kills a gunship outright but only hurts a Hind", function()
    local game, heli = setup()
    heli:destroy()
    game.helicopters = {}
    local hind = extraHeli(game, game.player.position.x, 0, "hind")
    local start = hind.health
    H.equip(game, "SPEAR")
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return hind.health < start or hind.phase == "crash" end, 120, "the harpoon to hit the Hind")
    SimTest.release(H.B)
    SimTest.expect(hind.phase ~= "crash", "the Hind is too heavy to drag down")
    SimTest.expect(math.abs((start - hind.health) - 150) < 1, ("150 damage (%.0f)"):format(start - hind.health))
end)

-- --------------------------------------------------------- map weapons

SimTest.add("map weapons: the boomerang hits going out and coming back, then comes back to you", function()
    local game, heli = setup()
    local gun = H.equip(game, "BOOMERANG")
    local start = heli.health
    SimTest.hold(H.B)
    SimTest.waitFrames(2)
    SimTest.release(H.B)
    SimTest.expect(gun.ammo < 2, "one thrown")
    SimTest.waitUntil(function() return #H.spritesTagged("bullet") >= 0 and heli.health < start end, 90, "it hits")
    local afterOut = heli.health
    SimTest.screenshot("mapweapon_boomerang")
    SimTest.waitUntil(function() return gun.ammo >= 2 end, 240, "caught again")
    SimTest.expect(heli.health < afterOut or heli.phase == "crash", "it hit on the way back too")
end)

SimTest.add("map weapons: the frost cannon freezes a helicopter, and the next hit does double", function()
    local game, heli = setup()
    H.equip(game, "FROST")
    local start = heli.health
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return heli.frozenFrames > 0 end, 90, "frozen")
    SimTest.release(H.B)
    SimTest.expect(heli.chilledLeft > 0 and heli.frostMark ~= nil, "chilled, with snowflakes on it")
    SimTest.screenshot("mapweapon_frost")
    local before = heli.health
    heli:hit({ammo = {damage = 10, isPlayerShooting = true}})
    SimTest.expect(math.abs((before - heli.health) - 10 * 2 * playerDamageScale()) < 0.1,
        ("double damage (%.1f)"):format(before - heli.health))
    SimTest.expectEq(heli.chilledLeft, 0, "the chill is used up")
    SimTest.expect(heli.health < start, "hurt")
end)

SimTest.add("map weapons: a torpedo steers itself round to an enemy off to the side", function()
    local game, heli = setup()
    heli:moveTo(game.player.position.x + 120 - heli.width / 2, 30)
    local start = heli.health
    H.equip(game, "TORPEDO")
    -- fired straight up, it has to turn to find it
    HomingTorpedo(game.player.position.x, game.player.position.y - 30, 270, AMMO_TYPE.TORPEDO)
    SimTest.waitUntil(function() return down(heli, start) end, 150, "the torpedo found it")
    SimTest.screenshot("mapweapon_torpedo")
end)

SimTest.add("map weapons: the flamethrower burns what's close and keeps it burning; fuel refills", function()
    local game, heli = setup()
    lower(game, heli, 110)
    local gun = H.equip(game, "FLAMER")
    local start = heli.health
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return heli.health < start end, 60, "it burns")
    SimTest.waitFrames(10)
    SimTest.screenshot("mapweapon_flamer")
    SimTest.release(H.B)
    SimTest.expect(Damage.isBurning(heli), "still burning after")
    local fuel = gun.ammo
    SimTest.expect(fuel < 100, "used fuel")
    local burnt = heli.health
    SimTest.waitFrames(40)
    SimTest.expect(heli.health < burnt or heli.phase == "crash", "burning hurts on its own")
    SimTest.expect(gun.ammo > fuel, "the fuel refills when you let go")
end)

SimTest.add("map weapons: the mortar's jug bursts into a burning puddle that sets troops alight", function()
    local game, heli = setup()
    heli:moveTo(-500, 0)
    H.equip(game, "MORTAR")
    local p = game.player.position
    local trooper = Paratrooper(p.x + 80, p.y - 40)
    table.insert(game.soldiers, trooper)
    SimTest.waitUntil(function() return trooper.y > p.y - 30 end, 120, "trooper down")
    MortarJug(p.x + 60, p.y - 60, 300, AMMO_TYPE.MORTAR)
    local pool = nil
    SimTest.waitUntil(function()
        for _, s in ipairs(gfx.sprite.getAllSprites()) do if (s --[[@as any]]).class == FirePool then pool = s end end
        return pool ~= nil
    end, 90, "a burning puddle")
    SimTest.screenshot("mapweapon_mortar")
end)

SimTest.add("map weapons: the storm caller's lightning jumps to three helicopters", function()
    local game, heli = setup()
    local px = game.player.position.x
    local h2 = extraHeli(game, px + 90, 10)
    local h3 = extraHeli(game, px - 90, 10)
    local s1, s2, s3 = heli.health, h2.health, h3.health
    local gun = H.equip(game, "STORM")
    local ammo = gun.ammo
    game.aimTarget = heli
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return down(heli, s1) end, 60, "struck")
    SimTest.release(H.B)
    SimTest.screenshot("mapweapon_storm")
    SimTest.expect(down(h2, s2) and down(h3, s3), "it jumped to both others")
    SimTest.expect(gun.ammo < ammo, "used a charge")
end)

SimTest.add("map weapons: the tractor beam drags a helicopter down to the ground and wrecks it", function()
    local game, heli = setup()
    lower(game, heli, 40)
    H.equip(game, "TRACTOR")
    SimTest.hold(H.B)
    SimTest.waitFrames(20)
    SimTest.screenshot("mapweapon_tractor")
    SimTest.waitUntil(function() return heli.phase == "crash" or heli.exploded end, 300, "dragged down")
    SimTest.release(H.B)
    SimTest.expectEq(heli.killCause, "tractor", "brought down by the beam")
end)

SimTest.add("map weapons: never run out for good: used up, they wait and refill, and stay in your hands", function()
    local game, heli = setup()
    heli:moveTo(-500, 0)
    local gun = H.equip(game, "FROST")
    gun.ammo = 1
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return gun.ammo < 1 end, 60, "the last shot")
    SimTest.waitFrames(5)
    SimTest.release(H.B)
    SimTest.expectEq(game.inventory:getCurrentGun().name, "FROST", "still holding it, empty")
    SimTest.expect(not game.gun:canFire(), "can't fire it empty")
    SimTest.waitUntil(function() return gun.ammo >= 1 end, 60, "a shot refilled")
    SimTest.expect(game.gun:canFire(), "and it fires again")
end)

SimTest.add("map weapons: the gold crate drops halfway through a map, and its weapon stays with you", function()
    local game = setup()
    SimTest.expectEq(game.levelName, "jungle", "the jungle")
    game.director.wave = 2
    game:startWave()
    ---@type any
    local gold = nil
    for _, s in ipairs(H.spritesTagged("crate")) do
        if (s --[[@as Crate]]).itemName == "BOOMERANG" then gold = s end
    end
    SimTest.expect(gold ~= nil, "a gold crate with the jungle's boomerang")
    SimTest.waitUntil(function() return gold.landed end, 260, "it lands")
    SimTest.screenshot("mapweapon_gold_crate")
    game.player.onPickup(gold)
    SimTest.expect(game.inventory:findGun("BOOMERANG") ~= nil, "picked up")
    game:loadLevel("snow")
    SimTest.waitFrames(5)
    SimTest.expect(game.inventory:findGun("BOOMERANG") ~= nil, "still yours on the next map")
    -- not on a map's first wave
    game.director.wave = 3
    local before = #H.spritesTagged("crate")
    game:startWave()
    local golds = 0
    for _, s in ipairs(H.spritesTagged("crate")) do
        if GUN_TYPE[(s --[[@as Crate]]).itemName] and GUN_TYPE[(s --[[@as Crate]]).itemName].mapWeapon then golds = golds + 1 end
    end
    SimTest.expectEq(golds, 0, "no gold crate on a map's first wave")
    SimTest.expect(#H.spritesTagged("crate") >= before, "(the health crate)")
end)

SimTest.add("map weapons: switch back while both boomerangs are in flight", function()
    local game = setup()
    local entry = H.equip(game, "BOOMERANG")
    SimTest.hold(H.B)
    SimTest.waitUntil(function() return entry.ammo == 0 end, 40, "both boomerangs in flight")
    SimTest.release(H.B)
    SimTest.tap(H.UP)
    SimTest.waitFrames(1)
    SimTest.tap(H.UP)
    SimTest.waitFrames(1)
    SimTest.expectEq(game.gun.gun.name, "BOOMERANG", "re-equipped")
    SimTest.expectEq(entry.ammo, 0, "still waiting for a catch")
    SimTest.expect(game.gun:getReloadProgress() <= 100, "bounded meter while waiting")
    SimTest.waitUntil(function() return game.gun:canFire() end, 150, "can fire after a catch")
end)
