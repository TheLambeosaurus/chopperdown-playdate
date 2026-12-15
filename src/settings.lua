-- Experiments: features and tuning values that can be switched on and off
-- from the debug panel and are saved between launches. Every crank feature
-- falls back to the old behavior when the crank is docked.
--
-- Adding one: add an entry to Settings.DEFS (key, label, choices, default)
-- and read it with Settings.get(key). The debug panel builds its rows from
-- this list; {section = "..."} entries are its headers. Labels starting
-- with two spaces tune the feature above them.

Settings = {}

Settings.DEFS = {
    {section = "CRANK SETTINGS (saved)"},
    {key = "gatling", label = "Gatling machine gun", choices = {"off", "crank", "crank+B"}, default = "crank"},
    {key = "gatlingDegreesPerShot", label = "  crank deg per shot", choices = {30, 45, 60, 90}, default = 45},
    {key = "gatlingOverheat", label = "  overheats above", choices = {20, 30, 45, "never"}, default = 30,
        unit = " deg/f"},



    {key = "dig", label = "Dig in (down+crank back)", choices = {"off", "on"}, default = "on"},
    {key = "digDepth", label = "  depth", choices = {4, 8, 12}, default = 8, unit = " px"},
    {key = "digDamage", label = "  damage taken dug in", choices = {0.25, 0.5, 0.75}, default = 0.5, percent = true},

    {key = "jeepRide", label = "Ride the wrecked jeep", choices = {"off", "on"}, default = "on"},
    {key = "jeepSpeed", label = "  top speed", choices = {3, 5, 7}, default = 5, unit = " px/f"},

    {key = "siren", label = "Air-raid siren crate", choices = {"off", "on"}, default = "on"},
    {key = "sirenSeconds", label = "  crank to call strike", choices = {2, 3, 5}, default = 3, unit = " s"},

    {key = "crateSteer", label = "Steer crate chutes", choices = {"off", "on"}, default = "on"},
    {key = "crateSteerStrength", label = "  steer strength", choices = {0.05, 0.1, 0.2}, default = 0.1,
        unit = " px/deg"},


    {key = "hotwire", label = "Hotwire wrecks", choices = {"off", "boss", "any"}, default = "any"},
    {key = "hotwireSeconds", label = "  flight time", choices = {6, 10, 15}, default = 10, unit = " s"},
    -- how many gunship wrecks can be hotwired (they throw off sparks); the
    -- boss's always can, and every general's ride can be taken
    {key = "hotwireChance", label = "  wrecks you can hotwire", choices = {0.25, 0.33, 0.5, 1}, default = 0.33,
        percent = true},

    {section = "VISIBILITY (saved)"},
    -- the helicopter art is outlines only: fill the body in, edge it in white
    {key = "heliFill", label = "Helicopter body", choices = {"see-through", "white", "shaded"}, default = "white"},
    {key = "heliEdge", label = "  white edge", choices = {"off", "on"}, default = "on"},
    {key = "playerOutline", label = "Player outline", choices = {"off", "black", "black+white"},
        default = "black+white"},
    {key = "bullets", label = "Bullets", choices = {"classic", "outlined", "big"}, default = "outlined"},
    {key = "enemyShots", label = "  enemy shots", choices = {"square", "round"}, default = "round"},
    -- the helicopters' bullets: bigger, with a thick white rim, so they show
    {key = "enemyShotSize", label = "  enemy shot size", choices = {3, 5, 7}, default = 5, unit = " px"},

    {section = "HELICOPTERS (saved)"},
    -- hovering gunships: how long they stay over you, and what they do then
    -- hover: they mostly hover over you, now and then flying off or making a
    -- run (strafers, bombers) and coming back; classic: always on the move
    {key = "heliStyle", label = "Helicopters", choices = {"hover", "classic"}, default = "hover"},
    {key = "heliHover", label = "Hover time", choices = {1, 2, 3, 4}, default = 3, unit = "x"},
    {key = "heliLeave", label = "  then", choices = {"fly off", "swing over"}, default = "swing over"},
    -- the helicopters' looks: the new designs drawn in code (helicopter/heliarts),
    -- or the original helicopter art for all of them
    {key = "heliLook", label = "Helicopter look", choices = {"new", "classic"}, default = "new"},
    -- the helicopters' gun: a compact ball turret tucked up under the nose
    -- (gun/minigun.lua), or the classic gun hanging below the skids
    {key = "heliGun", label = "Helicopter gun", choices = {"turret", "classic"}, default = "turret"},

    {section = "VEHICLES (saved)"},
    -- riding a hijacked jeep, snow track, sub or helicopter
    {key = "vehicleGun", label = "Gun damage riding", choices = {1, 1.5, 2, 3}, default = 1.5, unit = "x"},
    {key = "vehicleArmor", label = "Armour riding (less dmg)", choices = {0, 0.15, 0.25, 0.5}, default = 0.25,
        percent = true},
    -- driving a hijacked car, B sprays a gatling (infinite, your only gun)
    {key = "carGatling", label = "Car gatling (B fires)", choices = {"on", "off"}, default = "on"},
    {key = "carGatlingRate", label = "  rounds a frame", choices = {1, 2, 3, 4}, default = 2},
    -- flying a hotwired chopper: its door minigun is your only gun
    {key = "chopperMinigun", label = "Chopper minigun (B fires)", choices = {"on", "off"}, default = "on"},
    {key = "chopperMinigunRate", label = "  rounds a frame", choices = {1, 2, 3}, default = 2},
    -- crates touching the car or chopper you're in are picked up
    {key = "vehicleCrates", label = "Collect crates riding", choices = {"on", "off"}, default = "on"},

    {section = "MOVES (saved)"},
    -- jetpack boots: hold A in the air to fly up, on a gauge of fuel that
    -- fills back up over time (faster on the ground)
    {key = "jetpack", label = "Jetpack boots (hold A)", choices = {"on", "off"}, default = "on"},
    {key = "jetFuel", label = "  fuel", choices = {1, 2, 3, 5}, default = 2, unit = " s"},
    {key = "jetRefill", label = "  refills in", choices = {2, 4, 6, 10}, default = 4, unit = " s"},
    -- hold down and press left/right to crawl (dug in too, more slowly)
    {key = "crawl", label = "Army crawl (down+left/right)", choices = {"on", "off"}, default = "on"},
    {key = "crawlSpeed", label = "  crawl speed", choices = {30, 45, 60, 80}, default = 45, unit = " px/s"},
    {key = "digCrawl", label = "  dug in: crawl at", choices = {0, 0.5, 0.75}, default = 0.5, percent = true},
    {key = "airDuck", label = "Duck in the air (down)", choices = {"off", "on", "fast fall"}, default = "on"},

    {section = "WEAPONS (saved)"},
    -- smart: leads moving targets, sticks with one, prefers what's on screen
    -- and in front of you; nearest: the closest enemy, straight at it
    {key = "autoAim", label = "Auto-aim", choices = {"smart", "nearest"}, default = "smart"},
    -- new art for every gun but the harpoon, its shots and how they fly
    -- (tools/weapon_art.py); classic is the old art
    {key = "weaponLook", label = "Guns and shots", choices = {"new", "classic"}, default = "new"},
    -- new: the rebalanced damage, fire rates and ammo (weaponbalance.lua);
    -- classic: the old numbers
    {key = "weaponBalance", label = "Weapon balance", choices = {"new", "classic"}, default = "new"},
    -- each map's own weapon, in a gold crate once a visit (it never runs out:
    -- its ammo refills, so it stays with you map to map)
    {key = "mapWeapons", label = "Map weapons", choices = {"off", "on"}, default = "on"},
    -- crates and their icons drawn in code (map/crateart.lua), or the old art
    {key = "crateLook", label = "Crates", choices = {"new", "classic"}, default = "new"},

    {section = "HARPOON (saved)"},
    {key = "harpoonLook", label = "Harpoon gun and rope", choices = {"new", "classic"}, default = "new"},

    {section = "PERFORMANCE (saved)"},
    -- ms the garbage collector gets every frame: steady small sweeps instead
    -- of a full collection that freezes the game for a third of a second
    {key = "gcTime", label = "Garbage collect each frame", choices = {1, 2, 3, 5}, default = 1, unit = " ms"},
    -- above this much memory in use the collector also gets the frame's
    -- spare time (and all of it near the top), so it keeps up instead of
    -- stopping the game for a full collection (seconds, on the device)
    {key = "gcScaling", label = "  use spare time above", choices = {0.1, 0.2, 0.3, 0.5}, default = 0.2,
        percent = true},
    -- how Lua collects: in sweeps over everything, or generational (most
    -- garbage dies young, and young collections are quick)
    {key = "gcMode", label = "Collector", choices = {"incremental", "generational"}, default = "incremental"},
    -- above this many MB in use, collect harder every frame (gc.lua)
    {key = "gcCap", label = "Memory cap", choices = {"off", 3, 4, 6}, default = 4, unit = " MB"},

    {section = "MAPS (saved)"},
    -- the jungle's toucans: drawn in code (map/toucanart), or the original sheet
    {key = "toucanLook", label = "Toucans", choices = {"new", "classic"}, default = "new"},

    {section = "CREATURES' BAND (saved)"},
    -- each map's own band and cave (map/bands); off: the legends everywhere
    {key = "bandPerMap", label = "A band for each map", choices = {"on", "off"}, default = "on"},
    -- by map: the map's own songs (Level.songs), taking turns; by wave: every
    -- song in turn; or one song all the time
    {key = "bandSong", label = "Band song", choices = {"by map", "by wave", "sumer", "hidden past", "agincourt", "mountain king", "skaters waltz", "jingle bells", "tico tico", "day o", "elephant", "drunken sailor", "sailors hornpipe", "aquarium", "scotland the brave", "bald mountain", "danse macabre", "saints", "turkey in the straw", "cotton eye joe", "bumblebee", "valkyries", "morning mood", "clair de lune", "zarathustra", "hey diddle diddle"},
        default = "by map"},
    {key = "songWaves", label = "  by wave: switch every", choices = {1, 2, 3, 5}, default = 2, unit = " waves"},
    {key = "bandGap", label = "Time between creatures", choices = {2, 5, 10, 20, 40}, default = 5, unit = " s"},
    {key = "bandSpeed", label = "Creatures walk and climb", choices = {1, 1.5, 2, 3}, default = 2, unit = "x"},
}

local byKey = {}
for _, def in ipairs(Settings.DEFS) do
    if def.key then byKey[def.key] = def end
end

local values = {}

Settings.revision = 0
local function load()
    Settings.revision += 1
    local saved = Save.get("settings") or {}
    values = {}
    for _, def in pairs(byKey) do
        local v = saved[def.key]
        -- only keep saved values that are still one of the choices
        local valid = false
        for _, c in ipairs(def.choices) do
            if c == v then valid = true end
        end
        values[def.key] = valid and v or def.default
    end
end

function Settings.get(key)
    local value = values[key]
    if value == nil and not byKey[key] then error("unknown setting " .. tostring(key)) end
    return value
end

-- true unless the setting is "off" (for the on/off and mode settings)
function Settings.on(key)
    return Settings.get(key) ~= "off"
end

function Settings.set(key, value)
    assert(byKey[key], "unknown setting " .. tostring(key))
    if Debug and Debug.game and Settings.competitive[key] then Debug.game.practice,Debug.game.assisted=true,true end
    Settings.revision += 1
    values[key] = value
    Save.set("settings", table.shallowcopy(values))
    if (key == "gcTime" or key == "gcScaling" or key == "gcMode") and GC then GC.apply() end
    if key == "weaponBalance" and Balance then Balance.apply(value) end
end

-- back to the defaults (tests; "Reset save data" clears them too)
function Settings.reset()
    Settings.revision += 1
    for _, def in pairs(byKey) do values[def.key] = def.default end
    Save.set("settings", nil)
    if Balance then Balance.apply(values.weaponBalance) end
end

function Settings.reload()
    load()
end

-- how a value shows in the debug panel: 0.25 -> "25%", 30 -> "30 deg/f"
function Settings.format(def, value)
    if type(value) ~= "number" then return tostring(value) end
    if def.percent then return math.floor(value * 100 + 0.5) .. "%" end
    return tostring(value) .. (def.unit or "")
end

load()

-- Old development saves can carry tuning into a release. Use stock rules
-- for ranked play without overwriting the preferences on disk.
Settings.competitive = {}
for _, key in ipairs({
    "gatling", "gatlingDegreesPerShot", "gatlingOverheat", "dig", "digDepth", "digDamage",
    "jeepRide", "jeepSpeed", "siren", "sirenSeconds", "crateSteer", "crateSteerStrength",
    "hotwire", "hotwireSeconds", "hotwireChance", "heliStyle", "heliHover", "heliLeave",
    "vehicleGun", "vehicleArmor", "carGatling", "carGatlingRate", "chopperMinigun",
    "chopperMinigunRate", "vehicleCrates", "jetpack", "jetFuel", "jetRefill",
    "crawl", "crawlSpeed", "digCrawl", "airDuck", "autoAim", "weaponBalance", "mapWeapons",
}) do Settings.competitive[key] = true end

function Settings.beginRun()
    local practice = Debug.godMode or Debug.infiniteAmmo or Debug.freezeEnemies or Debug.speed ~= "1x"
        or Debug.sky ~= "auto" or Debug.crateRate ~= "2x" or Debug.showHitboxes
    for key in pairs(Settings.competitive) do
        if DEBUG_PANEL then
            if values[key] ~= byKey[key].default then practice = true end
        else
            values[key] = byKey[key].default
        end
    end
    Balance.apply(values.weaponBalance)
    return practice
end
