-- Game rules that don't need the Simulator: perks, inventory, difficulty.
--   lua tests/unit/rules_test.lua   (from the repo root)

---@diagnostic disable-next-line: undefined-global -- desktop Lua
package.path = "tests/unit/?.lua;" .. package.path
---@diagnostic disable-next-line: undefined-global -- desktop Lua
local T = require("support")

T.load("utils.lua")
T.load("gun_ammo_types.lua")
T.load("perk_types.lua")
T.load("inventory.lua")
T.load("difficulty.lua")

-- ------------------------------------------------------------------ perks

T.clockMS = 1000
local perk = PERKS.X3_DAMAGE
T.eq(perk:isActive(), false, "perk starts inactive")
T.eq(perk:secondsLeft(), 0, "inactive perk has no time left")
perk:activate()
T.eq(perk:isActive(), true, "perk active after activate")
T.eq(perk:secondsLeft(), 15, "full duration left")
T.clockMS = 1000 + 14200
T.eq(perk:isActive(), true, "still active at 14.2s")
T.eq(perk:secondsLeft(), 1, "rounds remaining time up")
T.clockMS = 1000 + 15000
T.eq(perk:isActive(), false, "expires at 15s")

-- activePerk picks the one with the least time left
T.clockMS = 50000
PERKS.TIME_SLOW:activate()
T.clockMS = 55000
PERKS.INFINITE_AMMO:activate()
T.eq(activePerk(), PERKS.TIME_SLOW, "activePerk expires first")
resetPerks()
T.eq(activePerk(), nil, "resetPerks clears everything")
for name in pairs(PERK_NAMES) do
    T.check(PERKS[name] ~= nil, "PERKS has an entry for " .. name)
end

-- -------------------------------------------------------------- inventory

local inv = Inventory()
T.eq(#inv.guns, 1, "start with one gun")
T.eq(inv:getCurrentGun().name, "MACHINE_GUN", "start with the machine gun")
T.eq(inv:getCurrentGun().infinite, true, "machine gun is infinite")

inv:addGun("SHOTGUN")
T.eq(#inv.guns, 2, "picking up a new gun adds it")
T.eq(inv:getCurrentGun().name, "MACHINE_GUN", "picking up doesn't switch guns")
local _, shotgun = inv:findGun("SHOTGUN")
T.eq(shotgun.ammo, GUN_TYPE.SHOTGUN.ammo, "new gun has full ammo")
inv:addGun("SHOTGUN")
T.eq(#inv.guns, 2, "same gun again doesn't add a second copy")
T.eq(shotgun.ammo, GUN_TYPE.SHOTGUN.ammo * 2, "same gun again adds ammo")
T.eq(GUN_TYPE.SHOTGUN.ammo, 10, "shared gun definition isn't modified")

inv:addGun("UZI")
inv:nextGun()
T.eq(inv:getCurrentGun().name, "SHOTGUN", "nextGun")
inv:nextGun()
inv:nextGun()
T.eq(inv:getCurrentGun().name, "MACHINE_GUN", "nextGun wraps around")
inv:prevGun()
T.eq(inv:getCurrentGun().name, "UZI", "prevGun wraps around")

inv:removeCurrentGun()
T.eq(inv:findGun("UZI"), nil, "removeCurrentGun removes it")
T.eq(inv:getCurrentGun().name, "MACHINE_GUN", "index wraps after removing the last slot")
inv:nextGun()
inv:removeCurrentGun()
T.eq(#inv.guns, 1, "removed the shotgun")
inv:removeCurrentGun()
T.eq(#inv.guns, 1, "never removes the last gun")

-- addItem routes guns to the inventory and perks to PERKS
local healed = 0
local fakePlayer = {heal = function(_, amount) healed = healed + amount end}
inv:addItem("RPG", fakePlayer)
T.check(inv:findGun("RPG") ~= nil, "addItem gun")
inv:addItem("ADD_HEALTH", fakePlayer)
T.eq(healed, PERKS.ADD_HEALTH.value, "addItem health heals the player")
inv:addItem("TIME_SLOW", fakePlayer)
T.eq(PERKS.TIME_SLOW:isActive(), true, "addItem perk activates it")

inv:reset()
T.eq(#inv.guns, 1, "reset back to one gun")

-- ------------------------------------------------------------- difficulty

local first = Difficulty.forLevel(0)
T.eq(first.health, 100, "first helicopter health")
T.eq(first.fireIntervalMS, 500, "first helicopter fire rate")
T.eq(first.hoverMS, 2000, "first helicopter hovers 2 s over the player")
local prev = first
for level = 1, 40 do
    local d = Difficulty.forLevel(level)
    T.check(d.health >= prev.health, "health never drops (level " .. level .. ")")
    T.check(d.fireIntervalMS <= prev.fireIntervalMS, "fires no slower (level " .. level .. ")")
    T.check(d.bulletSpeed >= prev.bulletSpeed, "bullets no slower (level " .. level .. ")")
    T.check(d.hoverMS >= prev.hoverMS, "hovers no shorter (level " .. level .. ")")
    prev = d
end
T.eq(prev.health, 400, "health is capped")
T.eq(prev.fireIntervalMS, 180, "fire rate is capped")
T.eq(prev.bulletSpeed, 4.5, "bullet speed is capped")
T.eq(prev.hoverMS, 5000, "hover time is capped")

T.done()
