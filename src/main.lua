import 'CoreLibs/object'
import 'CoreLibs/graphics'
import 'CoreLibs/sprites'
import 'CoreLibs/timer'
import 'CoreLibs/frameTimer'
import 'CoreLibs/easing'

-- load order matters: these define globals the rest of the game uses
import 'utils'
import 'constants'
import 'save'
import 'sfx'
import 'game'

playdate.display.setRefreshRate(30)
math.randomseed(playdate.getSecondsSinceEpoch())

-- Device profiling is opt-in. The debug panel and test harness retain
-- their full timing history without charging every release frame for it.
Debug.perfLogging = DEBUG_PANEL or DEBUG
local game = Game()
-- the garbage collector works a little every frame (Settings "gcTime")
GC.apply()

-- The hardware watchdog covers the entire launch, including asset loading.
-- Yield between batches. Only start the simulation once every cache is ready.
local function warmup()
    local yield = coroutine.yield
    PlayerHeliArt.frames()
    ToucanArt.imagetable()
    yield(1)
    for i, scale in ipairs({1, 0.6}) do
        if Settings.get("heliLook")=="classic" then HeliArt.imagetable(scale) end
        BoatArt.imagetable(scale)
        LanderArt.imagetable(scale)
        for _, design in ipairs(HeliArts.DESIGNS) do HeliArts.imagetable(design, scale) end
        yield(1+i)
    end
    HeliArts.imagetable("drone", 0.45)
    HindArt.imagetable(1)
    MiniGun.prepare()
    yield(4)
    for _, name in ipairs(GunArt.NAMES) do
        GunArt.sheet(name)
        GunArt.icon(name)
    end
    yield(5)
    MapWeapons.prepare()
    for _, size in ipairs({10,18,26}) do Assets.imagetable('baked/blast'..size) end
    yield(6)
    local function crate(item)
        CrateArt.parachute(item)
        CrateArt.crate(item)
    end
    crate("SIREN")
    for _, name in ipairs(GunArt.NAMES) do crate(name) end
    yield(7)
    for name in pairs(GUN_TYPE) do crate(name) end
    yield(8)
    for name in pairs(PERK_NAMES) do crate(name) end
end

---@type thread?
local loader = coroutine.create(warmup)
local card = playdate.graphics.image.new("assets/card")
local function loading()
    if not loader then return false end
    local ok, progress = coroutine.resume(loader)
    if not ok then error(tostring(progress)) end
    if coroutine.status(loader)=="dead" then
        loader,card = nil,nil
        return false
    end
    local gfx = playdate.graphics
    gfx.pushContext()
    gfx.setDrawOffset(0,0)
    gfx.clear(gfx.kColorWhite)
    if card then card:draw(25,33) end
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(25,198,350*progress//9,4)
    gfx.popContext()
    return true
end

function playdate.update()
    if loading() then return end
    Game.frame(game)
end

-- the system menu opening: a good moment to save the performance log
function playdate.gameWillPause()
    Guidance.menu(game)
    if Debug.perfLogging then Perf.save() end
end
