import 'gc'
import 'perf'
import 'player/player'
import 'map/map'
import 'levels/levels'
import 'levels/jungle'
import 'levels/snow'
import 'levels/reef'
import 'levels/embers'
import 'levels/swamp'
import 'levels/sky'
import 'levels/moon'
import 'map/crate'
import 'map/band'
import 'map/dragonband'
import 'map/swampband'
import 'map/skyband'
import 'map/moonband'
import 'helicopter/helicopter'
import 'inventory'
import 'gun/animatedgun'
import 'weapons/balance'
import 'weapons/damage'
import 'records'
import 'mastery'
import 'ui/guidance'
import 'ui/hud'
import 'ui/gameover'
import 'progress'
import 'rng'
import 'score'
import 'director'
import 'sky'
import 'crank'
import 'enemies/paratrooper'
import 'enemies/boss'
import 'enemies/battleship'
import 'enemies/jeep'
import 'settings'
import 'vehicles/ridejeep'
import 'vehicles/hotwire'
import 'map/siren'
import 'debug'
import 'ui/debugpanel'
import 'practice'
import 'soundcheck'
import 'live'
import 'encore'
import 'duets'
import 'stage'

local gfx <const> = playdate.graphics
local floor <const>, abs <const> = math.floor, math.abs
local isPressed <const>, justPressed <const> = playdate.buttonIsPressed, playdate.buttonJustPressed

local SPAWN_GAP_FRAMES <const> = 45        -- breather between a kill and the next arrival
local MAX_SOLDIERS <const> = 3
local TROOPS_FROM_WAVE <const> = 2
local JEEPS_FROM_WAVE <const> = 3
local JEEP_GAP_MIN <const>, JEEP_GAP_MAX <const> = 20 * 30, 40 * 30   -- frames between jeeps
local WAVE_PAUSE_FRAMES <const> = 75       -- longer pause while the wave banner shows

-- Owns one round of play and wires the pieces together. Not a sprite:
-- Game.frame (below) runs it once per frame before the sprites update.
class("Game").extends()

function Game:init()
    -- The camera scrolls nearly every frame. Avoid splitting every layer into
    -- dirty regions (especially custom draws like weather and smoke).
    gfx.sprite.setAlwaysRedraw(true)
    Game.super.init(self)
    Debug.game = self
    self.debugPanel = DebugPanel()

    self.slowReturn,self.turns,self.advanced,self.ghostTrace,self.take=false,0,false,nil,nil
    self.dropLesson,self.winTick=nil,nil
    self.stageWave,self.show,self.free=nil,nil,false
    self.session, self.training, self.timed = nil, false, false
    self.lesson, self.returnAlbum, self.livePhase, self.waitA = nil, false, nil, false
    self.arrangement, self.catches, self.choice, self.remixDuets, self.cleared = nil, 0, 1, 0, false
    self.replyUntil = -1
    self.mode = "normal"   -- or "daily"
    self.gameOverScreen = GameOverScreen(function(loadout)
        if self.mode == "normal" then Save.set("loadout", loadout) end
        self:newGame()
    end)

    self:setupSystemMenu()
    self:newGame()
end

function Game:setupSystemMenu()
    local menu = playdate.getSystemMenu()
    -- (the system menu holds 3 items, so music and effects share one)
    local function applyAudio(audio)
        Sfx.setEnabled(audio == "all", audio == "cues")
        Music.setEnabled(audio ~= "off")
    end
    applyAudio(Save.get("audio"))
    menu:addOptionsMenuItem("sound", {"off", "music", "cues", "all"}, Save.get("audio"), function(audio)
        Save.set("audio", audio)
        applyAudio(audio)
    end)
    if DEBUG_PANEL then
        menu:addMenuItem("debug", function() self.debugPanel:show() end)
    else
        menu:addMenuItem("restart", function()
            if self.session then Live.open(self,self.session,self.lesson,self.take)
            elseif self.training then Practice.start(self) else self:newGame() end
        end)
    end
    -- The SDK returns a menu item here, despite older stubs declaring nil.
    self.modeMenu = (menu --[[@as any]]):addOptionsMenuItem("mode", Live.modes, self.mode, function(mode)
        if self.debugPanel:isOpen() then self.debugPanel:close() end
        if self.training or self.session or not self.playing then
            Live.switch(self,mode)
            return
        end
        if self.mode == mode then self.pendingMode = nil return end
        self.modeMenu:setValue(self.mode)
        self.pendingMode = mode
    end)
end

-- today's date as the daily challenge's seed, and "12/04" for display
function Game:today()
    local t = playdate.getGMTTime()
    return Progress.dailySeed(t.year, t.month, t.day), ("%d/%02d"):format(t.month, t.day)
end

-- the modifier and starting weapon for the next run (daily: fixed)
function Game:currentLoadout()
    if self.session or self.training or self.mode == "daily" then
        return {modifier = "standard", weapon = "MACHINE_GUN"}
    end
    local saved = Save.get("loadout") or {}
    local stats = Save.get("stats") or {}
    local loadout = {modifier = saved.modifier or "standard", weapon = saved.weapon or "MACHINE_GUN"}
    if not Progress.isUnlocked(loadout.modifier, stats) then loadout.modifier = "standard" end
    if not Progress.isUnlocked(loadout.weapon, stats) then loadout.weapon = "MACHINE_GUN" end
    return loadout
end

-- Clears everything from the previous round and starts fresh. `seed`
-- (optional) fixes the helicopter and crate sequences.
function Game:newGame(seed, replay)
    Encore.stop()
    if not self.session then self.slowReturn=false end
    self.gameOverScreen:dismiss()
    self.pendingMode, self.outOfAmmo, self.quick, self.selector = nil, false, nil, nil
    self.aimTarget, self.aimLastTarget, self.aimX, self.aimY = nil, nil, nil, nil
    self.holdUp, self.quickLeft, self.waveAge, self.jeepsThisWave = 0, 0, 0, 0
    self.moved, self.fired, self.firstDrop = false, false, true
    self.assisted = Settings.beginRun()
    self.practice = self.assisted
    self.visited = {}
    RunClock.frame = 0
    self.busy, self.busyUntil = false, -1
    Crank.reset()

    -- timers belong to sprites that are about to be removed
    for _, t in ipairs(table.shallowcopy(playdate.timer.allTimers())) do t:remove() end
    for _, t in ipairs(table.shallowcopy(playdate.frameTimer.allTimers())) do t:remove() end
    gfx.sprite.removeAll()
    Bullet.resetStream()
    Effects.resetBubbles()
    Damage.reset()
    Debug.overlay = nil   -- removed with everything else; re-added if still on
    resetPerks()
    Effects.stopShake()

    local dailySeed
    dailySeed, self.dailyLabel = self:today()
    self.runDate = dailySeed
    self.runSeed = seed or (self.mode == "daily" and dailySeed) or playdate.getSecondsSinceEpoch()
    seedRngs(self.runSeed)
    self.loadout = replay and {weapon=replay.weapon, modifier=replay.modifier} or self:currentLoadout()
    self.modifier = Progress.modifier(self.loadout.modifier)
    RunModifier.damage = self.modifier.damage or 1
    self.cratesEnabled = self.modifier.crates ~= false
    Crate.daily = self.mode == "daily" or self.session ~= nil
    self.manifest = Crate.beginRun(replay and replay.manifest)
    self.recall, self.nudgeUntil = nil, nil
    self.run = Progress.newRun()
    self.priorCards = (Save.get("stats") or {}).postcards
    self.previousGun, self.pendingGun, self.bufferB = nil, nil, nil
    self.practice = self.session ~= nil or self.training or self.practice
    self.pin, self.pinAction, self.blockB = nil, nil, false
    self.replyTarget, self.targetMoving, self.tracked = nil, false, nil
    self.run.splits = {}
    self.ghost = Records.ghost(Records.key(self.loadout.modifier, self.mode == "daily" and dailySeed or nil),
        self.runSeed, self.loadout.weapon, self.manifest)

    self.director = Director.new(Rngs.helis)
    self.director.wave = self.modifier.startWave or 1
    if self.session == "remix" then
        self.director.wave, self.director.kills = 15, 62
    elseif self.session == "album" or self.session == "encore" or self.session == "daily set" then
        self.director.wave = self.stageWave or Live.wave(self.lesson)
    end
    self.score = Score.new(self.modifier.score)
    self.playing = true
    self.helisDestroyed = 0
    self.cameraX, self.offsetX, self.offsetY = nil, nil, nil
    self.groundY = nil
    self.helicopters = {}
    self.helicopter = nil        -- the newest one (handy for tests and debugging)
    self.soldiers = {}
    self.jeeps = {}
    self.jeepDelay = Rngs.rides:random(JEEP_GAP_MIN, JEEP_GAP_MAX)
    self.spawnDelay = 0

    self.levelName = self.director:level()
    self.map = Map(Levels[self.levelName])
    self.band = Band(self.director.wave)   -- (its sprites went with removeAll; progress is saved)
    self.sky = Sky()
    self.hud = Hud()
    self.guide = Guidance()
    self.inventory = Inventory()
    if self.loadout.weapon ~= "MACHINE_GUN" then
        self.inventory:addGun(self.loadout.weapon)
        self.inventory.currentIdx = #self.inventory.guns
    end
    self.player = Player()
    self.guide:visit(self)
    if self.modifier.maxHealth then self.player:setMaxHealth(self.modifier.maxHealth) end
    self.player.onPickup = function(crate)
        if crate.collected then return end
        crate.collected = true
        if crate.tough and (self.player.bailUntil or -1) >= RunClock.frame and not self.player.vehicle then
            self.player.bailUntil = nil
            Mastery.earn("bail")
        end
        local pair = crate.drop
        if pair and not pair.caught and not crate.landed and not self.player.onGround
            and not self.player.vehicle and self:aliveHelicopters() > 0 then
            pair.caught = true
            self.run.caught = (self.run.caught or 0) + 1
            Encore.capture(self,"catch")
            local points = floor(250 * self.score.mult)
            self.score.total += points
            self.guide:notice("+" .. points .. " AIR CATCH", 34)
            if self.arrangement == 1 then
                self.catches += 1
                if self.catches%2==0 then Music.reply(self.levelName,"sky","harmony") end
                self.player.airStep = true
            end
        end
        if crate.itemName == "SIREN" then
            -- planted right here; crank it to call in an airstrike
            local p = self.player.position
            SirenPost(p.x + (self.player.facingLeft and -14 or 14), p.y, function() Airstrike(self) end)
        else
            -- a gun you've got already: its ammo, and says so
            local name = crate.itemName
            if GUN_TYPE[name] and self.inventory:findGun(name) then
                Popup(self.player.position.x, self.player.position.y - 50,
                    {("+%d %s AMMO"):format(GUN_TYPE[name].ammo, GUN_TYPE[name].label:upper())})
            end
            self.inventory:addItem(name, self.player)
            if GUN_TYPE[name] and self.inventory:getCurrentGun().name ~= name then
                ---@type integer?
                local recall = self:recallIndex()
                if recall and self.recall.saved then self.recall, recall = nil, nil end
                if recall then self.recall.saved = true end
                self.quick, self.quickLeft = name, (self:pinnedIndex() or recall) and 0 or 60
                self.guide.pickup = self.quickLeft > 0 and ("UP  Equip " .. GUN_TYPE[name].label) or nil
            end
        end
        Sfx.pickup()
        crate:pickUp()
    end
    self.player.onBoard = function(message)
        self.recall, self.bufferB = nil, nil
        self.guide:notice(message, 54)
        self.guide:show(message, 32)
    end
    self.player.onHurt = function(source)
        self.run.lastHurt, self.run.lastHit = RunClock.frame, source
        if self.score.combo > 1 then self.guide:notice("Chain lost  /  " .. source, 28) end
        self.score:playerHurt()
    end
    self.gun = nil
    self:equipCurrentGun()
    if self.session and (self.lesson=="liveWire" or self.lesson=="skipBeat") then
        self:spawnSpec{kind="scout",pattern="hover"}
    else self:spawnHelicopter() end
end

function Game:equipCurrentGun()
    if self.gun then
        self.gun:remove()
    end
    self.gun = AnimatedGun(self.inventory:getCurrentGun())
    -- The gun spends ammo during sprite update, after the normal HUD pass.
    self.gun.onSpend = function()
        local h = self.hudArgs
        if not self.training and h and h.gun == self.gun.gun then
            h.reload = self.gun:getReloadProgress()
            self.hud:show(h)
        end
    end
    self.gun:setOutOfAmmoCallback(function()
        -- swap on the next frame, not in the middle of the sprite update
        self.outOfAmmo = true
    end)
end

-- ------------------------------------------------------------ helicopters

function Game:spawnHelicopter()
    local spec = self.director:nextHelicopter()
    if self.director.wave == 1 and self.director.waveKills == 2 then
        spec.pattern, spec.openingPass = "strafe", true
        self.guide.lowPass = 42
    end
    return self:spawnSpec(spec)
end

-- spawns a helicopter from {kind, pattern} (kind "boss" for the boss)
function Game:spawnSpec(spec)
    local p = self.player.position
    local heli
    if spec.kind == "boss" then
        -- on the water, a battleship
        local design = Level.current and Level.current.boats and BossDesigns.battleship or nil
        heli = Boss{playerX = p.x, playerY = p.y, design = design}
    else
        local boat = Level.current and Level.current.boats or false
        local lander = Level.current and Level.current.landers or false
        heli = Helicopter{
            kind = spec.kind, pattern = spec.pattern, introductory = self.director.wave == 1,
            level = self.director.kills, playerX = p.x, playerY = p.y,
            boat = boat,       -- on the water, patrol boats come instead
            lander = lander,   -- on the moon, landers
            swarmIndex = spec.swarmIndex, openingPass = spec.openingPass,
        }
        if spec.kind == "gunship" and not boat and not lander then   -- (no parachutes without air)
            heli.onDropTrooper = function(h) self:dropTrooper(h) end
        end
        -- a drone swarm: two more come with this one
        if spec.kind == "drone" and not spec.swarmIndex then
            heli.swarmIndex = 0
            for i = 1, 2 do self:spawnSpec({kind = "drone", pattern = spec.pattern, swarmIndex = i}) end
        end
    end
    heli.onDowned = function(h, cause) self:onHelicopterDowned(h, cause) end
    table.insert(self.helicopters, heli)
    self.helicopter = heli
    return heli
end

function Game:aliveHelicopters()
    local n = 0
    for _, heli in ipairs(self.helicopters) do
        if heli.phase ~= "crash" and not heli.exploded then
            n += 1
        end
    end
    return n
end

-- ------------------------------------------------------------- soldiers

-- force: skip the wave and count limits (debug panel)
function Game:dropTrooper(heli, force)
    if not force and (self.director.wave < TROOPS_FROM_WAVE or #self.soldiers >= MAX_SOLDIERS) then return end
    return self:spawnTrooper(heli:centerX(), heli.y + heli.height * 0.9)
end

function Game:spawnTrooper(x, y)
    local soldier = Paratrooper(x, y)
    soldier.onKilled = function(s)
        self.run.soldiers += 1
        local _, lines = self.score:kill("paratrooper", {})
        Popup(s.x, s.y - 30, lines)
    end
    table.insert(self.soldiers, soldier)
    return soldier
end

-- ------------------------------------------------------------------ jeeps

-- Drops the general's jeep (or the level's ride: Level.general) onto the
-- ground a little way from the player.
-- The pit under the bridge splits the ground in two, so it lands on the
-- player's side of it (it can't cross, and neither can bullets).
function Game:spawnJeep(side)
    local p = self.player.position
    side = side or (Rngs.rides:random(2) == 1 and 1 or -1)
    local lo, hi = self:groundStretch(p.x)
    for _, pit in ipairs(Level.current.pits or {}) do
        if p.x > pit[1] and p.x < pit[2] then   -- standing over a pit (on the bridge): pick a side
            if side > 0 then lo, hi = self:groundStretch(pit[2] + 1) else lo, hi = self:groundStretch(pit[1] - 1) end
        end
    end
    local x = clamp(p.x + side * 200, lo, hi)
    local jeep = Jeep(x, 120, p.x, Level.current.general)
    jeep.onKilled = function(j)
        local _, lines = self.score:kill("jeep", {})
        Popup(j.x, j.y - 40, lines)
        -- what's left of it can be driven (Settings "jeepRide")
        if RideJeep.enabled() then RideJeep(j.x, j.y, j.facingLeft, j.modelName) end
    end
    jeep.onGunnerKilled = function(g)
        local _, lines = self.score:kill("gunner", {})
        lines[1] = lines[1] .. " GUNNER"
        Popup(g.x, g.y - 30, lines)
    end
    table.insert(self.jeeps, jeep)
    return jeep
end

function Game:updateJeeps(px, py)
    for i = #self.jeeps, 1, -1 do
        if self.jeeps[i].removed then table.remove(self.jeeps, i) else self.jeeps[i]:setTarget(px, py) end
    end
    if self.director.wave >= JEEPS_FROM_WAVE and self.jeepsThisWave < 1 and #self.jeeps == 0 and Level.current.jeeps ~= false then
        self.jeepDelay -= 1
        if self.jeepDelay <= 0 then
            self.jeepDelay = Rngs.rides:random(JEEP_GAP_MIN, JEEP_GAP_MAX)
            self.jeepsThisWave += 1
            self:spawnJeep()
        end
    end
end

function Game:updateSoldiers(px, py)
    for i = #self.soldiers, 1, -1 do
        local s = self.soldiers[i]
        if s.removed then
            table.remove(self.soldiers, i)
        else
            s:setTarget(px, py)
        end
    end
end

-- ---------------------------------------------------------------- aim

local AIM_STICK <const> = 0.6       -- another target must be this much closer (squared) to switch
local AIM_OFFSCREEN <const> = 4     -- off-screen targets count as this much farther (squared)
local AIM_BEHIND <const> = 1.6      -- ...and ones behind you this much
local AIM_LEAD_MAX <const> = 40     -- frames of lead at most

-- every enemy that can still be hurt, with its aim point (one list,
-- refilled each frame: a new table every frame is garbage)
local candidates = {}
function Game:aimCandidates()
    local list = candidates
    for i = #list, 1, -1 do list[i] = nil end
    for _, heli in ipairs(self.helicopters) do
        if heli.phase ~= "crash" and not heli.exploded then list[#list + 1] = heli end
    end
    for _, s in ipairs(self.soldiers) do
        if s:isAlive() then list[#list + 1] = s end
    end
    for _, j in ipairs(self.jeeps) do
        if j:isAlive() then list[#list + 1] = j end
        if j.gunner and j.gunner:isAlive() then list[#list + 1] = j.gunner end
    end
    return list
end

-- The auto-aim (Settings "autoAim"). Smart: the target is the best scored
-- enemy, distance mostly, but on screen and in front of you count for more,
-- and it sticks with the one it has unless another's clearly better; then
-- it aims where that target will be when the shot gets there (its speed
-- over the last frame times the shot's flight time). Nearest: straight at
-- the closest.
function Game:updateAim(px, py)
    local gx, gy = self.gun.x, self.gun.y
    self.aimPart = nil
    if Settings.get("autoAim") ~= "smart" then
        for _,t in ipairs(self:aimCandidates()) do Mastery.track(t,t.x,t.y) end
        local target = self:nearestTarget(gx, gy)
        self.aimTarget = target
        if target then self.aimX, self.aimY, self.aimPart = target:aimPoint() end
        return
    end
    local camX = -gfx.getDrawOffset()
    local facing = self.player.facingLeft and -1 or 1
    local best, bestScore, bestX, bestY
    for _, t in ipairs(self:aimCandidates()) do
        Mastery.track(t,t.x,t.y)
        local tx, ty, part = t:aimPoint()
        local dx, dy = tx - gx, ty - gy
        local score = dx * dx + dy * dy
        if tx < camX - 10 or tx > camX + DISPLAY_WIDTH + 10 then score *= AIM_OFFSCREEN end
        if dx * facing < -20 then score *= AIM_BEHIND end
        if t == self.aimTarget then score *= AIM_STICK end
        if not bestScore or score < bestScore then
            best, bestScore, bestX, bestY, self.aimPart = t, score, tx, ty, part
        end
    end
    self.aimTarget = best
    if not best then return end

    -- lead it: where it'll be when the shot arrives
    local tx, ty = bestX, bestY
    local vx, vy = 0, 0
    if self.aimLastTarget == best then vx, vy = tx - self.aimLastX, ty - self.aimLastY end
    self.aimLastTarget, self.aimLastX, self.aimLastY = best, tx, ty
    local ammo = AMMO_TYPE[self.gun.gun.ammoType]
    local speed = ammo and (ammo.maxSpeed or ammo.speed) or 0
    if speed > 0 and (vx ~= 0 or vy ~= 0) then
        local dist = math.sqrt((tx - gx) ^ 2 + (ty - gy) ^ 2)
        local frames = math.min(dist / speed, AIM_LEAD_MAX)
        tx, ty = tx + vx * frames, ty + vy * frames
    end
    self.aimX, self.aimY = tx, ty
end

-- The auto-aim target: the closest helicopter or soldier that can still
-- be hurt.
function Game:nearestTarget(x, y)
    local best, bestDist = self:nearestHelicopter(x, y)
    local function consider(s)
        if s:isAlive() then
            local sx, sy = s:aimPoint()
            local d = (sx - x) ^ 2 + (sy - y) ^ 2
            if not bestDist or d < bestDist then best, bestDist = s, d end
        end
    end
    for _, s in ipairs(self.soldiers) do consider(s) end
    for _, j in ipairs(self.jeeps) do
        consider(j)
        consider(j.gunner)
    end
    return best
end

-- the closest helicopter that isn't already going down
function Game:nearestHelicopter(x, y)
    local best, bestDist
    for _, heli in ipairs(self.helicopters) do
        if heli.phase ~= "crash" and not heli.exploded then
            local hx, hy = heli:aimPoint()
            local d = (hx - x) ^ 2 + (hy - y) ^ 2
            if not bestDist or d < bestDist then best, bestDist = heli, d end
        end
    end
    return best, bestDist
end

-- Scores a helicopter the moment it starts going down.
function Game:onHelicopterDowned(heli, cause)
    local bonuses = {}
    if heli.ageFrames < Score.FAST_FRAMES then bonuses[#bonuses + 1] = "FAST" end
    if not self.player.onGround then bonuses[#bonuses + 1] = "AIRBORNE" end
    if cause == "harpoon" then bonuses[#bonuses + 1] = "HARPOON" end
    if cause == "crash" then bonuses[#bonuses + 1] = "CRASH" end
    if cause == "tractor" then bonuses[#bonuses + 1] = "BEAMED DOWN" end
    local points = self.score:kill(heli.kind, bonuses)
    local reason = bonuses[#bonuses]
    if reason == "AIRBORNE" then reason = "AIR" end
    Popup(heli:centerX(), heli.y + heli.height / 2, {"+" .. points .. (reason and " " .. reason or "")})
    heli.firstWreck = self.mode == "normal" and self.director.wave == 1 and self.helisDestroyed == 0

    local run = self.run
    run.kills += 1
    Encore.capture(self,"down")
    Records.split(self, "First down")
    if heli.kind == "boss" then Records.split(self, "Boss") end
    if cause == "harpoon" then run.harpoonKills += 1 end
    if not self.player.onGround then run.airborneKills += 1 end
    if heli.kind == "boss" then run.bossKills += 1 end

    self.helisDestroyed += 1
    self.spawnDelay = SPAWN_GAP_FRAMES
    if self.director:onKill(heli.kind) then
        self:startWave()
    end
end

function Game:startWave()
    local d = self.director
    local level = d:level()
    if d.wave == 2 then Records.split(self, "Wave 2") end
    local subtitle = d:isBossWave() and "BOSS INCOMING" or nil
    if level ~= self.levelName then
        self:loadLevel(level)
        subtitle = Levels[level].title .. (subtitle and (" - " .. subtitle) or "")
    end
    if self.session == "remix" and (d.wave == 16 or d.wave > 16 and (d.wave-1)%Director.WAVES_PER_LEVEL == 0) then
        Live.choose(self)
    end
    self.waveAge, self.jeepsThisWave = 0, 0
    if d.wave == 5 and self.player:getHealth() >= 40 then self.run.reef = true end
    if d.wave == 15 and self.modifier.id ~= "latestart" then self.run.loop = true end
    Banner("WAVE " .. d.wave, subtitle)
    self.guide:visit(self)
    self.sky:set(Debug.sky == "auto" and d:sky(Level.current.skies) or Debug.sky)
    -- a health crate to celebrate, dropped near the player
    if self.cratesEnabled then
        Crate(self.player.position.x + Rngs.drops:random(-80, 80), PERK_NAMES.ADD_HEALTH)
    end
    -- halfway through a map (its second wave): its own weapon, in a gold crate
    if level == self.levelName and self:mapWeaponDue() then
        self:dropMapWeapon()
    end
    self.spawnDelay = WAVE_PAUSE_FRAMES
    if d.wave == 5 then self.spawnDelay = 135 end
    if d.wave == 9 then
        -- The first bubble matures as the parachutist lands just beyond it.
        local gas = self.map.gas[1]
        gas.t = 40
        self:spawnTrooper(gas.x + 32, 55)
    end
end

-- Settings "mapWeapons": the wave halfway through this visit to the map
-- (each map lasts Director.WAVES_PER_LEVEL waves; this is the second)
function Game:mapWeaponDue()
    if not self.cratesEnabled or not Settings.on("mapWeapons") or not MAP_WEAPON[self.levelName] then return false end
    return (self.director.wave - 1) % Director.WAVES_PER_LEVEL == 1
end

-- the map's own weapon in a gold crate, dropped a little way off so you
-- have to go for it
function Game:dropMapWeapon()
    local name = MAP_WEAPON[self.levelName]
    if not name then return end
    local side = Rngs.drops:random(2) == 1 and -1 or 1
    local px = self.player.position.x
    local x = px + side * Rngs.drops:random(60, 140)
    if self.levelName == "jungle" and px < 290 then x = 350 end
    if self.levelName == "embers" and px < 300 then x = 355 end
    local crate = Crate(x, name)
    self.guide.gold = crate
    self.guide.goldLabel = "GOLD  " .. GUN_TYPE[name].label
    return crate
end

-- Swaps in another level mid-game: the terrain changes, so everything
-- standing on it goes (crates, wrecks, ground troops); helicopters stay.
function Game:loadLevel(name)
    if self.player.springPad then self.player.springPad:remove() self.player.springPad=nil end
    if self.player.vehicle then self.player.vehicle:eject() end
    self.map:destroy()
    Crank.reset()
    self.guide.gold, self.guide.goldLabel, self.guide.firstRide = nil, nil, nil
    for _, s in ipairs(self.soldiers) do s:destroy() end
    self.soldiers = {}
    for _, j in ipairs(self.jeeps) do j:destroy() end
    self.jeeps = {}
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        local prop = s --[[@as any]]   -- wrecks, siren posts, rideable jeeps...
        local incoming = s.tag == "bomb" or s.tag == "bossrocket" or (s.tag == "bullet" and not prop:isPlayerShooting())
        if incoming or s.tag == "crate" or prop.isWreck or prop.clearsOnLevelChange then
            if s.tag == "crate" then prop:pickUp()
            elseif prop.destroy then prop:destroy() else s:remove() end
        end
    end
    -- helicopters stay, but boats don't fly (and helicopters give way to
    -- boats on the water): they go, and the next ones fit the level
    local level = Levels[name]
    local craft = level.boats and "boat" or (level.landers and "lander" or "helicopter")
    for i = #self.helicopters, 1, -1 do
        local heli = self.helicopters[i]
        if heli.kind ~= "boss" and heli.craft ~= craft then
            heli:destroy()
            table.remove(self.helicopters, i)
        end
    end
    self.levelName = name
    self.map = Map(Levels[name])
    local p = self.player
    p.position.x, p.position.y = PLAYER_START_X, PLAYER_START_Y
    p.vx, p.vy = 0, 0
    p:moveTo(p.position.x, p.position.y)
end

-- Where a downed helicopter's crate lands: usually right there, sometimes
-- far away or up on a high platform, so going for it is a choice.
function Game:dropCrate(heli)
    if not self.cratesEnabled then return end
    -- how many: the crate rate (debug panel; 2 by default), the fraction
    -- as a chance of one more. Extras land a little apart.
    local rate = Debug.crateRateValue()
    local count = floor(rate)
    if Rngs.crates:chance(rate - count) then count += 1 end
    local pair = {}
    for i = 1, count do
        local crate
        if self.firstDrop and self.director.wave == 1 and self.mode == "normal" then
            self.firstDrop = false
            local x = self.player.position.x
            crate = Crate(x + (x > WORLD_MAX_X - 100 and -70 or 70), "UZI")
        else
            crate = self:dropOneCrate(heli:centerX() + (i - 1) * (i % 2 == 0 and -50 or 50))
        end
        crate.drop = pair
    end
end

function Game:dropOneCrate(x)
    local roll = Rngs.drops:random()
    local bridge = Level.current.bridge
    local px = self.player.position.x
    if roll < 0.25 then
        -- somewhere else within a dash (the jungle's too long for anywhere)
        local side = Rngs.drops:random(2) == 1 and 1 or -1
        x = px + side * Rngs.drops:random(200, 420)
        if x < TILE_SIZE * 2 or x > WORLD_MAX_X - TILE_SIZE * 3 then x = px - side * Rngs.drops:random(200, 420) end
        x = clamp(x, TILE_SIZE * 2, WORLD_MAX_X - TILE_SIZE * 3)
    elseif roll < 0.45 and bridge and abs((bridge[1] + bridge[2]) / 2 - px) < 500 then
        x = Rngs.drops:random(bridge[1], bridge[2])
    end
    return Crate(x)
end

-- the ground stretch (x range) containing x: between the level's pits
function Game:groundStretch(x)
    local lo, hi = 40, WORLD_MAX_X - 40
    for _, pit in ipairs(Level.current.pits or {}) do
        if x <= pit[1] then
            hi = math.min(hi, pit[1] - 30)
        elseif x >= pit[2] then
            lo = math.max(lo, pit[2] + 30)
        end
    end
    return lo, hi
end

function Game:updateHelicopters(px, py)
    for i = #self.helicopters, 1, -1 do
        local heli = self.helicopters[i]
        if heli.exploded then
            if heli.firstWreck then
                -- A crash over a pit or beyond the world still leaves a ride.
                local w = heli.wreck
                if not w or w.x < 20 or w.x > WORLD_MAX_X - 20 or w.y >= DISPLAY_HEIGHT then
                    if w then w:destroy() end
                    local x = clamp(px, 30, WORLD_MAX_X - 30)
                    if self.map:groundY(x) >= DISPLAY_HEIGHT then x = PLAYER_START_X end
                    w = Wreck(x, self.map:groundY(x), "gunship", true)
                end
                self.guide.firstRide = w
            end
            self:dropCrate(heli)
            table.remove(self.helicopters, i)
        else
            heli:setTarget(px, py)
        end
    end

    if self.spawnDelay > 0 then
        self.spawnDelay -= 1
    elseif self:aliveHelicopters() < self.director:maxHelicopters() then
        self:spawnHelicopter()
        self.spawnDelay = self.director.wave == 3 and self.director.waveKills == 0 and 105 or SPAWN_GAP_FRAMES
    end
end

-- ------------------------------------------------------------------ frame

-- A safety net: the player has been seen (rarely, on the Playdate) to drop
-- through the ground and keep falling below the level, still alive but
-- off the screen. Fallen below the level, they're put back on the ground
-- where they are. (Game.fallRescues counts it, for the logs and tests.)
Game.fallRescues = 0
-- (well below Cloud Isles' own catch at DISPLAY_HEIGHT + 40: falling off
-- the isles is meant to happen, and a cloud catches you first)
local FALL_LIMIT <const> = DISPLAY_HEIGHT + 120
function Game:rescueFallen(player)
    local pos = player.position
    if pos.y <= FALL_LIMIT or player.vehicle then return end
    Game.fallRescues += 1
    local x = clamp(pos.x, 8, WORLD_MAX_X - 8)
    local _, by, _, bh = player:getBounds()
    local feet = by + bh - player.y   -- (feet below the sprite's position)
    pos.x, pos.y = x, self.map:groundY(x) - feet - 2
    player.vy = 0
    player:moveTo(pos.x, pos.y)
    print(("RESCUED the player from falling through the ground at x %.0f"):format(x))
end

function Game:update()
    local timing = Debug.perfLogging
    Crank.update()   -- once per frame; everything else reads Crank.*
    if not self.playing then return end

    RunClock.frame += 1
    self.waveAge += 1
    if self.director.wave == 5 and self.levelName == "reef" and self.waveAge <= 100 and self.waveAge % 10 == 0 then
        Effects.bubble(PLAYER_START_X + self.waveAge * 2, 188 - self.waveAge, 2)
    end
    if Debug.godMode or Debug.infiniteAmmo or Debug.freezeEnemies or Debug.showHitboxes
        or Debug.crateRate ~= "2x" or Debug.speed ~= "1x" or Debug.sky ~= "auto" then self.practice, self.assisted = true, true end
    if self.player:isDead() then self:gameOver() return end
    Crank.choose(self.player)
    self:updateGun()
    self.inventory:update()
    Damage.update()
    if timing then Perf.lap("gun") end

    local player = self.player
    player.bossWave = self.director:isBossWave()
    player.selecting = self.selector ~= nil
    player:step()
    Mastery.track(player,player.position.x,player.position.y)
    if player.onGround or player.vehicle then player.bailUntil = nil end
    self:rescueFallen(player)
    if timing then Perf.lap("player") end
    local px, py = player.position.x, player.position.y
    self:updateHelicopters(px, py)
    if timing then Perf.lap("helicopters") end
    self:updateSoldiers(px, py)
    self:updateJeeps(px, py)

    self:updateAim(px, py)
    self.targetMoving = Mastery.moving(self.aimTarget)
    self.gun:track(px, py, self.aimX or px, self.aimY or 0)
    if timing then Perf.lap("enemies+aim") end

    -- the ground under the player: searchlights aim there (steady while jumping)
    if player.onGround or not self.groundY then self.groundY = py end
    if self.sky.overlay then
        local first = self.helicopters[1]
        self.sky:update(self.busy and (player.vehicle ~= nil or player.bossWave or (first ~= nil and first.kind == "boss")))
    end
    if timing then Perf.lap("sky") end
    self:updateCamera(px)
    if timing then Perf.lap("camera") end
    if self.training then return end
    if self.timed then
        if self.session=="daily set" then self.guide:indicators(self) end
        self.band.tick += 1
        self.band:show()
        return
    end
    local was = self.band.members
    self.band:update(self.director.wave)
    if self.band.members == was + 1 then
        self.guide.bandNews = Bands.get(self.band.key).title .. "  " .. self.band.members .. "/11"
    end
    if timing then Perf.lap("band") end
    self.guide:step(self)
    if timing then Perf.lap("guide") end
    local h = self.hudArgs
    -- Distribute secondary readouts when under pressure. Damage, scoring,
    -- weapon swaps, ammo changes and input feedback stay immediate.
    if not h or not self.busy or RunClock.frame % (player.vehicle and 6 or 3) == 1 or self.selector
        or player.health ~= h.health or h.wave ~= self.director.wave or h.score ~= self.score.total
        or h.gun ~= self.gun.gun or h.ammo ~= floor(self.gun.gun.ammo or 0)
        or self.gun.queueUntil or h.queued or self.gun.beatUntil == RunClock.frame then
        self:refreshHud(player)
    end
    if timing then Perf.lap("hud") end
    if player:isDead() then self:gameOver() end
end

function Game:refreshHud(player)
    -- (one table, refilled each frame)
    local h = self.hudArgs or {}
    self.hudArgs = h
    h.health, h.maxHealth = player:getHealth(), player.maxHealth
    h.gun, h.reload = self.gun.gun, self.gun:getReloadProgress()
    h.ammo = floor(h.gun.ammo or 0)
    h.wave, h.score, h.combo = self.director.wave, self.score.total, self.score.combo
    h.ticks, h.heat = self.director.waveKills, self.gun:gatling() or self.gun.heat>0
    h.mode = self.practice and "P" or (self.mode == "daily" and "D" or "W")
    local inv = self.inventory
    local pinned = self:pinnedIndex()
    local recall = not pinned and self:recallIndex() or nil
    local nextIndex = self.selector or pinned or recall or self:unpinnedIndex()
    h.quick, h.sparks, h.kind = self.quickLeft, self.guide.sparks, h.gun.fire
    h.queued, h.pinned = self.gun.queueUntil ~= nil, pinned == nextIndex
    h.recall, h.wing = recall ~= nil, player.airStep
    h.reply = Mastery.replyReady(self) and (h.gun.name=="UZI" or h.gun.name=="BOOMERANG" or h.gun.name=="MACHINE_GUN" or h.gun.name=="SHOTGUN")
    h.beats = self.gun.beatUntil>=RunClock.frame and self.gun.turns or 0
    h.duet = (self.run.duetUntil or -1)>=RunClock.frame
    h.side = (self.gun.pairUntil or -1) >= RunClock.frame and 2 or self.gun.lastSide
    h.nextGun = not player.vehicle and #inv.guns > 1 and inv.guns[nextIndex] or nil
    self.hud:show(h)
end

-- driving a hijacked car with Settings "carGatling" on: the car's gatling
-- is the only gun
function Game:drivingCar()
    local v = self.player.vehicle
    return v ~= nil and v.tag == "ridejeep" and Settings.on("carGatling")
end

-- flying a hotwired chopper with Settings "chopperMinigun" on
function Game:flyingChopper()
    local v = self.player.vehicle
    return v ~= nil and v.tag == "playerheli" and Settings.on("chopperMinigun")
end

-- the gun bolted to whatever you're riding, if it has one: its definition,
-- rate (rounds a frame)
function Game:vehicleGun()
    if self:drivingCar() then return VEHICLE_GATLING, Settings.get("carGatlingRate") end
    if self:flyingChopper() then return CHOPPER_MINIGUN, Settings.get("chopperMinigunRate") end
end

function Game:updateGun()
    if self.training then Practice.trigger(self) return end
    if self.timed and Soundcheck.blockFire() then
        self.gun:setTriggerHeld(false)
        self.gun.queueUntil, Crank.focus = nil, nil
        return
    end
    if self.outOfAmmo then
        self.outOfAmmo = false
        if self.inventory:getCurrentGun().ammo <= 0 then self.inventory:removeCurrentGun() end
    end
    local buffered
    local fire = isPressed(playdate.kButtonB)
    if not fire then self.blockB = false end
    fire = fire and not self.blockB
    if self.player.vehicle then
        self.pinAction, self.gun.queueUntil, self.pendingGun, self.bufferB = nil, nil, nil, nil
    end
    local def, rate
    if self.player.vehicle then def, rate = self:vehicleGun() end
    if def then
        self.selector, self.holdUp = nil, 0
        if self.gun.gun.label ~= def.label or not self.gun.gun.vehicleOnly then
            self.gun:remove()
            local gun = table.shallowcopy(def)
            gun.shotsPerFrame = rate
            self.gun = AnimatedGun(gun)
        end
        self.gun:setTriggerHeld(fire)
        return
    end
    local inv = self.inventory
    local press = justPressed(playdate.kButtonUp)
    if self.player.vehicle then
        self.selector, self.holdUp, self.bufferB, self.pendingGun = nil, 0, nil, nil
    else
        -- Commit only on release. Inventory entries retain their cooldowns.
        if self.holdUp > 0 and (press or not isPressed(playdate.kButtonUp)) then
            ---@type integer?
            local i = self.selector or inv:findGun(self.pendingGun)
            if self.pinAction or (self.selector and self.selector == inv.currentIdx) then
                if fire then self.blockB = true end
                Crank.focus = nil
                i, self.pinAction, fire, self.bufferB = nil, nil, false, nil
            end
            if i and inv.guns[i] and i ~= inv.currentIdx then
                self.previousGun = inv:getCurrentGun().name
                inv.currentIdx = i
            end
            buffered = i and self.bufferB
            self.recall = nil
            fire = fire or buffered or false
            self.selector, self.holdUp, self.pendingGun, self.bufferB = nil, 0, nil, nil
            self.quickLeft = 0
        end
        if press and #inv.guns > 1 then
            self.holdUp = 1
            self.pendingGun = inv.guns[self:swapIndex()].name
        elseif self.holdUp > 0 then
            self.holdUp += 1
            if self.holdUp == 9 then
                self.recall = nil
                self.selector = inv:findGun(self.pendingGun) or inv.currentIdx
            end
        end
        if self.selector then
            local step = justPressed(playdate.kButtonRight) and 1 or (justPressed(playdate.kButtonLeft) and -1 or 0)
            self.selector = (self.selector - 1 + step) % #inv.guns + 1
            if justPressed(playdate.kButtonB) and self.selector ~= inv.currentIdx then
                if self:pinnedIndex() == self.selector then
                    self.pin, self.pinAction = nil, "Unpinned"
                else
                    self.pin = {inv:getCurrentGun().name, inv.guns[self.selector].name}
                    self.pinAction = "Pinned"
                end
                self.quickLeft, self.blockB = 0, true
                self.guide:notice(self.pinAction, 24)
            end
        end
    end
    if self.quickLeft > 0 then self.quickLeft -= 1 end
    if self.gun.gun.vehicleOnly or inv:getCurrentGun() ~= self.gun.gun then self:equipCurrentGun() end
    if self.blockB then Crank.focus, self.gun.spinShots = nil, 0 end
    if self.holdUp > 0 then
        Crank.focus = nil
        self.gun.queueUntil, self.gun.spinShots = nil, 0
        self.bufferB = not self.selector and not self.blockB and (self.bufferB or justPressed(playdate.kButtonB))
        fire = false
    elseif not self.player.vehicle and not self.blockB then
        local gun, now = self.gun, RunClock.frame
        if fire and (buffered or justPressed(playdate.kButtonB)) and not gun:canFire() then gun.queueUntil = now + 2 end
        if gun.queueUntil then
            if now > gun.queueUntil then gun.queueUntil = nil
            elseif gun:canFire() then fire = true end
        end
    end
    self.gun:setTriggerHeld(fire or false)
end

function Game:pinnedIndex()
    local pair, inv = self.pin, self.inventory
    if not pair then return end
    local a, b = inv:findGun(pair[1]), inv:findGun(pair[2])
    if not a or not b then self.pin = nil return end
    if inv.currentIdx == a then return b end
    if inv.currentIdx == b then return a end
end

function Game:recallIndex()
    local r = self.recall
    if r and r.untilTick >= RunClock.frame and not self:pinnedIndex() then
        local i = self.inventory:findGun(r.name)
        if i ~= self.inventory.currentIdx then return i end
    end
end

function Game:swapIndex()
    return self:pinnedIndex() or self:recallIndex() or self:unpinnedIndex()
end

function Game:unpinnedIndex()
    local inv = self.inventory
    if #inv.guns == 1 then return 1 end
    local idx = (self.quickLeft > 0 and inv:findGun(self.quick)) or (self.previousGun and inv:findGun(self.previousGun))
    return idx and idx ~= inv.currentIdx and idx or inv.currentIdx % #inv.guns + 1
end

function Game:gameOver()
    if not self.playing then return end
    self.playing = false
    if self.session then Live.ended(self) return end
    if Debug.perfLogging then Perf.save() end
    if self.player.vehicle then self.player.vehicle:eject() end
    for _, heli in ipairs(self.helicopters) do heli:destroy() end
    self.helicopters = {}
    for _, s in ipairs(self.soldiers) do s:destroy() end
    self.soldiers = {}
    for _, j in ipairs(self.jeeps) do j:destroy() end
    self.jeeps = {}
    self.gun:remove()
    self.player:remove()
    Sfx.gameOver()

    local total = self.score.total
    local run = self.run
    run.score, run.wave = total, self.director.wave

    local before = Save.get("stats") or {}
    local after, record = before, nil
    local daily = self.mode == "daily"
    if not self.practice then
        after = Progress.merge(before, run)
        Mastery.finishTick(run)
        Mastery.merge(after, run)
        record = Records.submit({score = total, date = self.runDate, daily = daily, seed = self.runSeed, manifest = self.manifest, splits = run.splits,
            wave = run.wave, kills = run.kills, modifier = self.loadout.modifier, weapon = self.loadout.weapon}, after)
    end

    self.gameOverScreen:show{
        score = total, best = record and record.best or 0, newBest = record and record.newBest,
        reef = not before.reef and run.reef, record = record, date = self.runDate, lastHit = run.lastHit, loop = run.loop, level = self.levelName,
        wave = self.director.wave, kills = self.helisDestroyed, combo = self.score.bestCombo,
        seed = self.runSeed, manifest = self.manifest, recording = run.recording,
        phrase = run.lastPhrase, catches = run.caught, highlight = run.highlight, splits = run.splits,
        firstCard = record and run.firstCard, stats = after, newUnlocks = Progress.newlyUnlocked(before, after),
        daily = self.mode == "daily", dailyLabel = self.dailyLabel,
        modifier = self.loadout.modifier, weapon = self.loadout.weapon,
    }
end

-- scrolls horizontally to keep the player a little left of center
-- (plus any explosion shake)
function Game:updateCamera(playerX)
    local x = floor(clamp(playerX - DISPLAY_WIDTH_HALF + 60, CAMERA_MIN_X, CAMERA_MAX_X))
    if x ~= self.cameraX or not self.map.focusX then self.map:focus(x) end
    local ox, oy = -x + Effects.shakeX, Effects.shakeY
    if x ~= self.cameraX or ox ~= self.offsetX or oy ~= self.offsetY then
        self.cameraX, self.offsetX, self.offsetY = x, ox, oy
        gfx.setDrawOffset(ox, oy)
        -- Always-redraw already covers the full screen on camera motion.
    end
end

-- ------------------------------------------------------------------ frame

local spriteUpdate <const> = gfx.sprite.update
local frameTimerUpdate <const> = playdate.frameTimer.updateTimers
local timerUpdate <const> = playdate.timer.updateTimers

-- One frame of the whole game, shared by main.lua, the Simulator tests and
-- autoplay. While the debug panel is open the game is paused: only the
-- panel draws.
function Game.frame(game)
    Music.stepReply()
    if game.debugPanel:isOpen() then
        game.debugPanel:draw()
        return
    end
    if game.training then Practice.update() return end
    if game.session then Live.update(game) return end
    if game.pendingMode then
        if justPressed(playdate.kButtonA) then
            Live.switch(game, game.pendingMode)
        elseif justPressed(playdate.kButtonB) then
            game.pendingMode = nil
            gfx.sprite.addDirtyRect(-gfx.getDrawOffset(), 0, 400, 240)
        else
            Guidance.confirm(game.pendingMode)
        end
        return
    end
    if not game.playing then
        -- The result is opaque. Leave the world frozen until the next run.
        gfx.pushContext()
        gfx.setDrawOffset(0, 0)
        game.gameOverScreen.image:draw(0, 0)
        Encore.draw(game.gameOverScreen)
        gfx.popContext()
        return
    end
    Game.worldFrame(game)
end

-- Leave a few milliseconds for the mixer, GC and display transfer.
-- Hold the cheaper presentation for a second after a costly tick.
local elapsed <const> = playdate.getElapsedTime
function Game.worldFrame(game)
    local start = elapsed()
    game.busy = (game.busyUntil or -1) >= RunClock.frame
    local timing = Debug.perfLogging
    if timing then Perf.beginFrame() end
    game:update()
    Debug.updateOverlay()
    spriteUpdate()            -- every sprite's update, then drawing what changed
    Mastery.flush(game)
    if timing then Perf.lap("sprites+draw") end
    Crate.tick += 1
    frameTimerUpdate()
    timerUpdate()
    if timing then Perf.lap("timers") end
    GC.guard()
    if elapsed() - start > 0.026 then game.busyUntil = RunClock.frame + 30 end
    if timing then Perf.lap("gc guard") end
    if timing then Perf.endFrame(game.levelName, game.director and game.director.wave) end
    if DEBUG or Debug.showFPS then
        -- below the stats line when that's showing too
        playdate.drawFPS(DISPLAY_WIDTH - 18, Debug.showStats and 16 or 0)
    end
    if Debug.perfGraph then
        Perf.drawGraph()
        Perf.graphShown = true
    elseif Perf.graphShown then
        Perf.clearGraph()
        Perf.graphShown = false
    end
end
