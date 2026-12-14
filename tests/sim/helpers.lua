---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- Helpers shared by the simulator tests.

local gfx <const> = playdate.graphics

H = {}

H.LEFT, H.RIGHT, H.UP, H.DOWN = playdate.kButtonLeft, playdate.kButtonRight, playdate.kButtonUp, playdate.kButtonDown
H.A, H.B = playdate.kButtonA, playdate.kButtonB

-- Starts a new round (the Game is created once: it adds system menu items).
function H.freshGame()
    SimTest.releaseAll()
    Crank.override = {docked = true}   -- tests that use the crank set it themselves
    Settings.reset()                   -- crank experiments at their defaults
    -- debug settings last for the session: start every test clean
    Debug.godMode, Debug.infiniteAmmo, Debug.freezeEnemies, Debug.crankDocked = false, false, false, false
    Debug.showFPS, Debug.showHitboxes, Debug.showStats, Debug.sky = false, false, false, "auto"
    Debug.crateRate = "2x"
    Debug.setSpeed("1x")
    if SimTest.game and SimTest.game.debugPanel:isOpen() then SimTest.game.debugPanel:close() end
    Save.set("band", 0)   -- no creatures gathered (tests that want some set it)
    if SimTest.game then
        SimTest.game:newGame(1234)
    else
        SimTest.game = Game()
    end
    SimTest.waitFrames(2)
    return SimTest.game
end

-- Parks the helicopter right above the player, hovering and not leaving,
-- so shots have a fixed target. Optionally stops it shooting.
function H.pinHelicopter(game, keepShooting)
    local heli = game.helicopter
    heli:stopFlying()
    heli.phase = "hover"
    heli.hoverLeft = math.huge
    heli.facingLeft = false
    heli.gunTarget = nil
    heli:showPose("fly")
    local p = game.player.position
    heli:moveTo(p.x - HELICOPTER_WIDTH / 2, 0)
    if keepShooting then
        heli.gun:startShooting()
    else
        heli.gun:stopShooting()
    end
    return heli
end

-- adds a gun and makes it the current one
function H.equip(game, name)
    game.inventory:addGun(name)
    local index = game.inventory:findGun(name)
    game.inventory.currentIdx = index
    SimTest.waitFrames(2)   -- Game swaps the AnimatedGun on its next update
    SimTest.expectEq(game.gun.gun.name, name, "equipped gun")
    return game.gun.gun
end

function H.spritesTagged(tag)
    local found = {}
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if s.tag == tag then found[#found + 1] = s end
    end
    return found
end

function H.countTagged(tag)
    return #H.spritesTagged(tag)
end

function H.countTimers()
    return #playdate.timer.allTimers() + #playdate.frameTimer.allTimers()
end

-- a stand-in for a shot, for calling Helicopter:hit directly
function H.fakeShot(damage)
    return {ammo = {damage = damage}}
end

-- Replaces whatever is flying with one helicopter of the given kind and
-- pattern, and stops new ones arriving, so a test can watch it alone.
function H.spawnOnly(game, kind, pattern)
    for _, heli in ipairs(game.helicopters) do heli:destroy() end
    game.helicopters = {}
    game.spawnDelay = math.huge
    local p = game.player.position
    local level = Level.current or {}
    local heli = Helicopter{kind = kind, pattern = pattern, level = 0, playerX = p.x, playerY = p.y,
        boat = level.boats, lander = level.landers}   -- (the level's craft)
    heli.onDowned = function(h, cause) game:onHelicopterDowned(h, cause) end
    table.insert(game.helicopters, heli)
    game.helicopter = heli
    return heli
end

-- sprite:isa(Class), typed loosely: the Playdate stubs expect a plain table
---@param sprite any
---@param cls any
---@return boolean
function H.isA(sprite, cls)
    return sprite:isa(cls)
end

function H.countClass(cls)
    local n = 0
    for _, s in ipairs(gfx.sprite.getAllSprites()) do
        if H.isA(s, cls) then n += 1 end
    end
    return n
end

-- crank out at `position` degrees, turning `change` degrees per frame
function H.crank(position, change)
    Crank.override = {docked = false, position = position or 0, change = change or 0}
end

-- Input replay, shared by the daily archive and the individual rehearsals.
-- Read visible cues and use ordinary button edges. Never award the move here.
function H.playPhrase(g,f)
    local id,p,h=g.lesson,g.player,g.helicopter
    local function press(k) SimTest.hold(k) SimTest.just[k]=true end
    local hold=SimTest.hold
    local gun=g.inventory:getCurrentGun().name
    SimTest.releaseAll()
    if id=="pickupLine" then
        if f<24 then SimTest.hold(H.B) end
        if gun=="UZI" and Mastery.replyReady(g) and g.holdUp==0 then press(H.UP) end
    elseif id=="liveWire" then
        if f==4 then press(H.B) end
        if p.tether then
            local a=RunClock.frame-p.tether.hookTick
            if a==1 then press(H.UP) end
            if a==7 then press(H.B) end
            SimTest.hold(a<16 and H.RIGHT or H.LEFT)
        end
    elseif id=="skipBeat" then
        if f==5 then press(H.B) end
        if f==9 then press(H.UP) end
        if p.springPad then
            if p.x<p.springPad.x-8 then SimTest.hold(H.RIGHT) end
            if p.springPad.age>21 then SimTest.hold(H.B) end
            if p.springPad.armed and math.abs(p.x-p.springPad.x)<31 then press(H.A) end
        end
    elseif id=="moonBounce" then
        if f<35 then SimTest.hold(H.B) end
        if f==35 then press(H.UP) end
        if f>40 then SimTest.hold(H.B) end
        if p.springPad then press(H.A) end
    elseif id=="turn" then hold(f<12 and H.RIGHT or H.LEFT)
    elseif id=="catch" then
        local drop=g.dropLesson
        if p.x<drop.x+drop.width/2-4 then hold(H.RIGHT) end
        if drop.y>50 then press(H.A) end
    elseif id=="swim" then
        if f>3 then hold(H.RIGHT) end
        if f==4 or f==16 or f==28 then press(H.A) end
    elseif id=="strings" then
        if f==5 or g.guide.diamond:isVisible() then press(H.B) end
        if f==8 then press(H.UP) end
    elseif id=="pendulum" then
        if f==4 or f==19 then press(H.B) end
        if f==7 then press(H.UP) end
        if f==19 then press(H.A) elseif f>19 then hold(H.A) end
        if f>28 then hold(H.RIGHT) end
    elseif id=="returnIce" then
        if f==5 or f==10 then press(H.B) elseif f==7 then press(H.UP) end
    elseif id=="steam" then
        hold(H.B)
        if f==15 then press(H.UP) end
        if p.steamUntil then press(H.A) end
    elseif id=="floe" and g.map.wake then
        for _,s in ipairs(gfx.sprite.getAllSprites()) do
            local ring=s --[[@as any]]
            if H.isA(ring,WakeRing) and ring.floe then
                if p.x<ring.x-5 then hold(H.RIGHT) elseif p.x>ring.x+5 then hold(H.LEFT) end
                if f%10==0 or math.abs(p.x-ring.x)<22 and math.abs(p.y-13-ring.y)<29 then press(H.A) end
            end
        end
    else
        if gun~="TORPEDO" or not g.gun.lastShotMS then hold(H.B) end
        if not g.holdUp or g.holdUp==0 then
            if id=="coldMoon" and (f==1 or f==32 or gun=="FROST" and h.chilledLeft>0)
                or gun=="UZI" and Mastery.replyReady(g)
                or gun=="FROST" and h.chilledLeft>0 then press(H.UP) end
        end
    end
    SimTest.waitFrames(1)
end

function H.finishTour(g)
    for _=1,1460 do
        local phase,_,age,done,tick=Soundcheck.state()
        if phase=="result" then
            SimTest.expectEq(done,3,"full tour through "..g.lesson)
            SimTest.expect(tick<1350,"before timeout")
            return
        elseif phase=="play" then H.playPhrase(g,age+1)
        else SimTest.releaseAll() SimTest.waitFrames(1) end
    end
    SimTest.expect(false,"tour must end")
end
