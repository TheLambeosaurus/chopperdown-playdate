-- Session boundaries. Borrowed gear and rehearsals never submit a run.
Live = {modes={"normal","daily","practice","soundcheck","daily set","album","remix","encore"}}
local pd,gfx=playdate,playdate.graphics
local just=pd.buttonJustPressed
local bold=gfx.font.new("fonts/Roobert-11-Bold")
local large=gfx.font.new("fonts/Roobert-24-Medium")
local kits={
    pickupLine={2,"UZI","BOOMERANG"},skipBeat={4,"GRENADE","SHOTGUN"},
    liveWire={12,"SPEAR","STORM"},moonBounce={14,"TRACTOR","RPG"},
    turn={1,"MACHINE_GUN"},catch={1,"MACHINE_GUN"},down={1,"MACHINE_GUN"},swim={6,"TORPEDO"},
    rimshot={1,"UZI","SHOTGUN"},strings={2,"BOOMERANG","RAIL"},
    floe={6,"FROST","TORPEDO"},pendulum={2,"BOOMERANG","SPEAR"},
    returnIce={2,"BOOMERANG","FROST"}, relay={12,"FROST","STORM"},
    firestorm={8,"FLAMER","STORM"}, jugStorm={9,"MORTAR","STORM"},
    coldMoon={14,"FROST","TRACTOR"}, BOOMERANG={2,"BOOMERANG"},
    FROST={4,"FROST","MACHINE_GUN"}, TORPEDO={6,"TORPEDO"}, FLAMER={8,"FLAMER"},
    MORTAR={9,"MORTAR"}, STORM={12,"STORM"}, TRACTOR={14,"TRACTOR"},
    jeep={1,"MACHINE_GUN"}, bail={2,"MACHINE_GUN"},
    backbeat={1,"UZI","MACHINE_GUN"}, bell={4,"FROST","RAIL"},
    skate={4,"BOOMERANG"}, wake={6,"TORPEDO"}, steam={8,"FROST","FLAMER"},
    skip={9,"MORTAR","BOOMERANG"}, lunar={14,"TRACTOR"}
}
local function kit(id) return kits[id] or {1,id} end
function Live.wave(id) return kit(id)[1] end
Live.kit=kit

function Live.switch(g,mode)
    g.stageWave,g.show,g.free=nil,nil,false
    g.slowReturn,g.take,g.trace,g.ghostTrace,g.advanced=nil,nil,nil,nil,false
    g.session,g.timed,g.training,g.pendingMode,g.arrangement=nil,nil,false,nil,nil
    g.lesson,g.returnAlbum,g.player.airStep=nil,nil,nil
    pd.display.setRefreshRate(30)
    if mode=="practice" then Practice.start(g)
    elseif mode=="normal" or mode=="daily" then
        g.mode=mode
        g.modeMenu:setValue(mode)
        g:newGame()
    else Live.open(g,mode) end
end

function Live.exit(g)
    g.slowReturn,g.freeze,g.ghostTrace,g.trace,g.take=false,nil,nil,nil,nil
    g.stageWave,g.show,g.free=nil,nil,false
    if g.returnAlbum then
        local s=g.gameOverScreen
        if s.page=="encores" then s.takes=Encore.library() end
        g.returnAlbum,g.session,g.lesson,g.playing=nil,nil,nil,false
        Music.stop()
        g.modeMenu:setValue(g.mode)
        s.showing=true
        pd.inputHandlers.push(s.inputHandler)
        if s.page=="encores" then Encore.listen(s.takes[s.take]) end
        s:refresh()
    else Live.switch(g,g.mode) end
end

function Live.open(g,mode,id,take)
    Encore.stop()
    g.stageWave,g.show,g.free=nil,nil,false
    g.choice,g.advanced,g.trace,g.ghostTrace,g.showGhost,g.retryLocked=1,false,nil,nil,true,false
    g.take,g.leg,g.slowReturn,g.cleared,g.freeze=nil,1,nil,false,nil
    if mode=="encore" then
        g.take=take or Encore.library()[1]
        id=g.take.events[1].id
    end
    local s=g.gameOverScreen
    if s.showing and ((mode=="album" and s.page=="album") or (mode=="encore" and s.page=="encores")) then g.returnAlbum=true end
    s:dismiss()
    g.session,g.lesson,g.pendingMode,g.training=mode,id or "backbeat",nil,false
    g.timed=mode=="soundcheck" or mode=="daily set"
    g.modeMenu:setValue(mode)
    g.playing,g.arrangement,g.catches=false,nil,0
    g.livePhase,g.waitA="title",pd.buttonIsPressed(pd.kButtonA)
    Music.stop()
    gfx.setDrawOffset(0,0)
    if mode=="encore" then Stage.open(g) end
    if g.timed then Soundcheck.open(g) end
end

local function equip(g,a,b)
    local inv=g.inventory
    inv:addGun(a)
    if b then inv:addGun(b) end
    inv.currentIdx=inv:findGun(a)
    g.pin=b and {a,b} or nil
    g.quickLeft,g.selector,g.holdUp,g.outOfAmmo=0,nil,0,false
    g:equipCurrentGun()
end

Live.equip=equip

-- Use real targets, status durations, terrain and hit callbacks. Park
-- extra craft along a lane for piercing, splash and return exercises.
function Live.stage(g)
    g.winTick,g.skipReady=nil,false
    g.retry,g.cleared,g.freeze,g.miss=0,false,nil,nil
    g.heardIce,g.heardPair,g.heardReturn,g.heardTether,g.heardSteam=false,false,false,false,false
    g.dropLesson,g.poolTarget=nil,nil
    g.slowReturn=g.lesson=="pendulum" and not g.advanced
    if not g.timed then
        g.ghostTrace,g.trace=g.trace,{}
    end
    local id=g.lesson
    g:newGame(318)
    g.livePhase="play"
    local k,p,h=kit(id),g.player,g.helicopter
    g.cratesEnabled,g.moved,g.fired=false,true,true
    g.spawnDelay,g.jeepDelay=10000,10000
    p.hit=function() end
    equip(g,k[2],k[3])
    for _,entry in ipairs(g.inventory.guns) do
        if not entry.maxAmmo then entry.infinite=true end
    end
    local px,dx,y=p.position.x,35,38
    if id=="pickupLine" then dx,y=92,46 end
    if id=="liveWire" then dx,y=45,14 end
    if id=="skipBeat" then dx,y=182,204 end
    if id=="rimshot" then dx,y=14,107 end
    if id=="pendulum" then dx,y=10,68 end
    if g.stageWave then
        dx,y=38,46
        -- Stay on the flat approach before the first ledge.
        if g.stageWave==8 or g.stageWave==9 then px=84 end
    elseif k[1]==14 then px,dx,y=Level.current.landingX-24,24,58
    elseif id=="steam" or id=="FLAMER" then
        local vent=g.map.vents[1]
        px,dx,y,vent.t=vent.x,15,vent.y-107,61
    elseif k[1]==9 then
        local gas=g.map.gas[1]
        px,dx,y=gas.x-50,110,gas.y-63
        gas.t=1
        if id=="jugStorm" then
            local s=g:spawnTrooper(px+29,120)
            s.health=2000
            g.poolTarget=s
        elseif id=="skip" then FirePool(gas.x+37,gas.y,AMMO_TYPE.MORTAR) end
    elseif k[1]==6 then dx,y=106,Levels.REEF_SURFACE_Y-h.height+8
    elseif id=="firestorm" then dx,y=27,96
    elseif id=="jeep" then dx=0
    elseif id=="GRENADE" then dx,y=130,110 end
    if g.advanced then dx=dx+16 end
    p.position.x,p.position.y=px,g.map:groundY(px)-12
    p:moveTo(px,p.position.y)
    local function park(t,x,top,range)
        if g.advanced then range=math.min(110,range*1.5+7) end
        t:stopFlying()
        t.health,t.phase,t.facingLeft,t.gunTarget=5000,"hover",false,nil
        t:showPose("fly")
        t.gun:stopShooting()
        t:moveTo(x-t.width/2,top)
        t.pattern={update=function(o)
            if o.tractorDrop==0 and o.tractorLeft==0 then
                o:moveTo(x-o.width/2+range*math.sin(o.ageFrames/(g.advanced and 15 or 22)),top)
            end
        end}
    end
    park(h,px+dx,y,k[1]==6 and 94 or (k[1]==14 and 4 or 15))
    if id=="pickupLine" then
        local c=Crate(px+58,"UZI")
        c.fallTimer:remove()
        c.fallTimer=playdate.frameTimer.new(155,-108,160,playdate.easingFunctions.linear)
        c.drop={}
        g.dropLesson=c
    elseif id=="catch" then
        g.dropLesson=Crate(px+(g.advanced and 100 or 45),"UZI")
        g.dropLesson.drop={}
        g.dropLesson.toss=g.advanced and 1.1 or 0.35
    elseif id=="down" then h.health=25
    elseif id=="swim" then
        local trail={count=0,expires=900}
        g.map.wake=trail
        WakeRing(px+60,151,trail)
        WakeRing(px+(g.advanced and 165 or 123),g.advanced and 69 or 93,trail)
    elseif id=="jeep" then
        h.phase="aim"
        RideJeep(px,g.map:groundY(px),false):board(p)
    elseif id=="bail" then
        PlayerHeli(px,g.map:groundY(px),p)
        g.guide.gold=Crate(px+68,"BOOMERANG")
        g.guide.goldLabel="A   Bail onto flag"
    elseif id=="GRENADE" then h.health=1
    elseif id=="RAIL" or id=="RPG" or id=="STORM" or id=="skate" or id=="BOOMERANG" then
        park(g:spawnSpec{kind="scout",pattern="hover"},px+20,y+47,15)
        if id=="STORM" then park(g:spawnSpec{kind="scout",pattern="hover"},px+85,y+20,10) end
    end
    g.guide.tip=nil
    g.guide:notice(Encore.item(id).tip,110)
    g.band.members=11
    Music.play(11,g.session=="album" and Mastery.part(id) or nil)
end

function Live.choose(g)
    g.livePhase,g.choice="choose",1
    g.arrangement,g.player.airStep,g.player.dashUntil,g.player.dashLeft=nil,false,-1,0
end

local function arrange(g)
    g.livePhase,g.arrangement="play",g.choice
    g.band.members=11
    if g.choice==1 then
        equip(g,"BOOMERANG","FROST")
        g.player.airStep=true
        if g.director.wave==15 then
            for i=1,2 do
                local crate=Crate(g.player.position.x+70*i,i==1 and "UZI" or "RAIL")
                crate.drop,crate.toss={},i==1 and 0.55 or -0.45
                crate.fallTimer.delay=(i-1)*55
            end
        end
        g.guide:notice("A again in air   /   Catch to refill",90)
        Music.play(11,2)
    else
        equip(g,"FROST","RAIL")
        g.guide:notice("Duet   /   Restore ammo and dash",90)
        Music.play(11,7)
    end
    g.remixDuets=g.run.duets or 0
end

function Live.ended(g)
    Music.stop()
    g.livePhase,g.playing="result",false
    if g.session=="remix" and not g.assisted and g.score.total > (Save.get("remixPB") or 0) then
        Save.set("remixPB",g.score.total)
    end
end

local function text(s,y,font)
    gfx.setFont(font or Hud.FONT)
    gfx.drawTextAligned(s,200,y,kTextAlignment.center)
end

local function panel(g)
    gfx.setDrawOffset(0,0)
    gfx.clear(gfx.kColorBlack)
    gfx.setColor(gfx.kColorWhite)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    local result=g.livePhase=="result"
    local album=g.session=="album"
    local encore=g.session=="encore"
    local done=encore and g.cleared and g.leg==#g.take.events
    local action=result and "Again" or "Play"
    text(album and "POSTCARD REHEARSAL   /   UNRANKED" or encore and
        ("MY ENCORE   /   "..g.leg.." OF "..#g.take.events.."   /   UNRANKED") or "SECOND CIRCUIT   /   UNRANKED",9)
    gfx.drawLine(14,31,386,31)
    if album or encore then
        local item,k=Encore.item(g.lesson),kit(g.lesson)
        text(done and "Full encore!" or item.title,37,large)
        text(result and (g.cleared and ("Played!   "..("%.2fs"):format((g.winTick or RunClock.frame)/30)) or g.miss or "Time up") or item.tip,81)
        if done then
            for i,e in ipairs(g.take.events) do text(i.."   "..Encore.item(e.id).title,81+25*i,bold) end
        else
            if encore and g.cleared then action="Next" end
            text(GUN_TYPE[k[2]].label..(k[3] and ("  >  "..GUN_TYPE[k[3]].label) or ""),103,bold)
            text(album and ("< Card >    UP  "..(g.advanced and "Moving" or "First take")) or "B Play   /   UP Swap",134)
            text("Hold DOWN + B to restart",153)
            if g.trace then text("B   Ghost "..(g.showGhost and "on" or "off"),172) end
        end
    elseif result then
        text(Score.format(g.score.total),40,large)
        text("Wave "..g.director.wave.."    Catches "..g.catches.."    Dashes "..g.turns,98,bold)
        text("Duets "..(g.run.duets or 0).."      Best "..Score.format(Save.get("remixPB") or 0),132)
        text("<  "..(g.choice==1 and "Air catches" or "Precision").."  >",164)
    else
        text(g.livePhase=="choose" and "New arrangement" or "Remix",40,large)
        text(g.choice==1 and "<  Air catches  >" or "<  Precision  >",86,bold)
        text(g.choice==1 and "Jump twice. Catch to refill." or "Chill a part, Rail it, turn to dash.",117)
        text(g.choice==1 and "Boomerang + Frost" or "Frost + Rail",140)
        text("LEFT / RIGHT   Audition",166)
    end
    gfx.fillRect(14,194,372,33)
    gfx.setImageDrawMode(gfx.kDrawModeFillBlack)
    text("Ⓐ "..action.."      DOWN Exit",199,bold)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

function Live.complete(g)
    local id=g.lesson
    if id=="turn" then return g.player.turnedAt~=nil end
    if id=="catch" then return g.run.caught~=nil end
    if id=="down" then return g.run.kills>0 end
    if id=="swim" then return g.map.wake.count>=2 end
    if id=="steam" then return g.player.tookSteam end
    return g.run.cards and g.run.cards[id]~=nil
end

function Live.hint(g)
    local id,p,h=g.lesson,g.player,g.helicopter
    local ice=(h.chilledLeft or 0)>0
    local gun=g.inventory:getCurrentGun().name
    if id=="pickupLine" then
        if gun=="BOOMERANG" then return "Throw through mark toward crate" end
        return Mastery.replyReady(g) and "UP   Throw through the mark" or "B   Connect both Uzis"
    elseif id=="skipBeat" or id=="moonBounce" then
        if p.springPad then return p.springPad.armed and "A   Jump on the ring" or "UP   Spread into the ripple" end
        if id=="skipBeat" then return "B   Bank into floor" end
        if h.rising then return "RPG now while it rises" end
        return g.guide.stripe:isVisible() and "Release, then switch to RPG" or "B   Pull to stripe"
    elseif id=="liveWire" then
        if p.tether then return p.tether.live and "Reverse when note reaches you" or "UP   Storm on bright knot" end
        return "B   Hook first"
    elseif id=="backbeat" or id=="rimshot" then
        if not Mastery.replyReady(g) then return "B   Connect both Uzis" end
        return id=="rimshot" and "Swap to Shotgun   /   Close in" or "Swap to starter   /   B"
    elseif id=="coldMoon" then
        if ice then return "Resume Tractor before thaw" end
        if g.map:groundY(h:centerX())-h.y-h.height*0.75<=68 then return "Stripe!   Chill now" end
        return "Pull first with Tractor"
    elseif id=="steam" and (p.steamUntil or -1)>=RunClock.frame then return "A   Ride the steam"
    elseif id=="steam" and not g.map.vents[1]:blowing() then return "Wait for vent before flame"
    elseif id=="bell" or id=="relay" or id=="steam" or id=="floe" then
        if id=="floe" and g.map.wake then return "Swim to A ring, tap A" end
        return ice and ("Swap to "..kit(id)[3].." now") or "B   Chill with Frost first"
    elseif id=="strings" then
        if p.arcs and next(p.arcs) then return "Rail when diamond appears" end
        return "Throw first, switch to Rail"
    elseif id=="pendulum" then
        if p.tether then return "At apex hold left or right" end
        return "Throw, then jump and hook"
    elseif id=="returnIce" and gun=="FROST" then return "Chill before the arc returns"
    elseif id=="jugStorm" then
        if g.poolTarget and Damage.isBurning(g.poolTarget) then return "Swap to Storm now" end
        return "Mortar first, Storm in fire"
    elseif id=="firestorm" then return "Flame first, Storm while burning"
    elseif id=="skate" then return "Reverse on ice as arc returns"
    elseif id=="wake" and g.map.wake then return "Swim all three rings"
    elseif id=="SPEAR" then return "Hook as the jump levels out" end
    return Encore.item(id).tip
end

function Live.rimshotDrop(p)
    local c=Crate(p.x+78,"UZI")
    c.drop={}
    c.fallTimer:remove()
    c.fallTimer=pd.frameTimer.new(29,-50,151,pd.easingFunctions.inSine)
end

local function rehearsal(g)
    local t,p=RunClock.frame,g.player
    local i=t//3+1
    if t%3==0 then g.trace[i]=math.floor(p.x)*256+clamp(math.floor(p.y),0,255) end
    local sample=g.showGhost and g.ghostTrace and g.ghostTrace[i]
    gfx.pushContext()
    gfx.setDrawOffset(0,0)
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(0,0,400,3)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(0,0,math.max(0,(900-t)*400/900),2)
    if sample then
        local x,y=sample//256-g.cameraX,sample%256-12
        gfx.setLineWidth(3)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawRoundRect(x-5,y-11,11,22,5)
        gfx.setLineWidth(1)
        gfx.setColor(gfx.kColorWhite)
        gfx.drawRoundRect(x-5,y-11,11,22,5)
        gfx.sprite.addDirtyRect(x-8,y-14,17,28)
    end
    gfx.popContext()
    local h=g.helicopter
    g.heardIce=g.heardIce or (h.chilledLeft or 0)>0
    g.heardPair=g.heardPair or Mastery.replyReady(g)
    g.heardTether=g.heardTether or p.tether~=nil
    g.heardSteam=g.heardSteam or p.steamUntil~=nil
    if p.arcs and next(p.arcs) then g.heardReturn=true end
    if not g.winTick and t%6==0 then g.guide:notice(Live.hint(g),8) end
    g.cleared=g.cleared or Live.complete(g) or false
    if g.cleared then
        if not g.winTick then
            g.winTick=t
            if g.lesson=="rimshot" then Live.rimshotDrop(p) end
            g.guide:notice(Encore.item(g.lesson).title.."!    A  Skip",28)
        end
        if not pd.buttonIsPressed(pd.kButtonA) then g.skipReady=true end
        if t-g.winTick<25 and not (g.skipReady and just(pd.kButtonA)) then return end
    end
    local lost=(g.lesson=="catch" and (g.dropLesson.landed or g.dropLesson.collected))
        or (g.lesson=="pendulum" or g.lesson=="coldMoon" or g.lesson=="lunar"
            or g.lesson=="liveWire" or g.lesson=="moonBounce" or g.lesson=="SPEAR" or g.lesson=="TRACTOR") and g.helicopter.exploded
    if g.lesson=="pickupLine" and g.dropLesson.landed then lost=true end
    if g.cleared or lost or t>=900 then
        local miss={
            pickupLine="Return through the falling box",
            liveWire="Reverse as the note reaches you",moonBounce="Release before landing",
            catch="Jump before the crate lands",pendulum="Catch at apex while hooked",
            coldMoon="Landed after thaw. Pull first",lunar="Missed the center notch",
            SPEAR="Hook closer to jump apex",TRACTOR="Steer onto the striped X"
        }
        local id=g.lesson
        g.miss=lost and miss[id] or Live.hint(g)
        if not g.cleared then
            if id=="pendulum" and not g.heardTether then g.miss="Hook before the arc returns"
            elseif id=="pendulum" and not g.heardReturn then g.miss="Throw before the hook"
            elseif id=="strings" and g.heardReturn then g.miss="Rail missed the return diamond"
            elseif id=="backbeat" and g.heardPair then g.miss="Starter missed the marked target"
            elseif id=="rimshot" and g.heardPair then g.miss="Land most pellets on the mark"
            elseif id=="steam" and g.heardSteam then g.miss="Press A before steam clears"
            elseif id=="coldMoon" and not g.heardIce then g.miss="Chill before touchdown"
            elseif id=="returnIce" and g.heardIce then g.miss="Chill after throw, before return"
            elseif id=="floe" and g.map.wake then g.miss="Press A inside the first ring"
            elseif g.heardIce and (id=="bell" or id=="relay" or id=="floe") then g.miss="Ice expired before "..kit(id)[3] end
        end
        g.freeze=gfx.getWorkingImage():copy()
        g.holdResult=g.cleared and 0 or 16
        Live.ended(g)
    end
end

function Live.update(g)
    if g.timed then Soundcheck.update() return end
    if g.session=="encore" and not g.free then Stage.update(g) return end
    local album,encore=g.session=="album",g.session=="encore"
    if g.livePhase=="play" then
        if album or encore then
            local retrying=pd.buttonIsPressed(pd.kButtonDown) and pd.buttonIsPressed(pd.kButtonB)
            if not retrying then g.retryLocked=false end
            g.retry=retrying and not g.retryLocked and g.retry+1 or 0
            if g.retry>=12 then
                g.retryLocked=true
                Live.stage(g)
                return
            end
        end
        Game.worldFrame(g)
        if album or encore then rehearsal(g)
        elseif g.livePhase=="play" and g.arrangement==2 and (g.run.duets or 0)>g.remixDuets then
            g.remixDuets=g.run.duets
            local _,rail=g.inventory:findGun("RAIL")
            if rail then rail.ammo=math.min(rail.ammo+1,4) else g.inventory:addGun("RAIL") end
            if not g.pin then g.pin={"FROST","RAIL"} end
            g.player.dashUntil=RunClock.frame+45
            g.guide:notice("DASH READY   /   Turn now",45)
        end
        return
    end
    if not pd.buttonIsPressed(pd.kButtonA) then g.waitA=false end
    if just(pd.kButtonDown) then Live.exit(g) return end
    local dir=just(pd.kButtonLeft) and -1 or (just(pd.kButtonRight) and 1 or 0)
    if dir~=0 then
        g.freeze=nil
        if album then
            local list=Mastery.list
            for i,item in ipairs(list) do
                if item.id==g.lesson then g.lesson=list[(i-1+dir)%#list+1].id break end
            end
            g.livePhase,g.trace="title",nil
        elseif not encore then
            g.choice=3-g.choice
            Music.play(11,g.choice==1 and 2 or 7)
            Music.reply(g.choice==1 and "jungle" or "snow",g.choice==1 and "snow" or "moon",g.choice==1 and "returnIce" or "bell")
        end
    end
    if album and just(pd.kButtonUp) then g.freeze,g.advanced=nil,not g.advanced end
    if (album or encore) and just(pd.kButtonB) then g.freeze,g.showGhost=nil,not g.showGhost end
    if just(pd.kButtonA) and not g.waitA then
        if album or encore then
            if encore and g.cleared then
                g.leg=g.leg%#g.take.events+1
                g.lesson,g.trace=g.take.events[g.leg].id,nil
            end
            Live.stage(g)
        elseif g.livePhase=="choose" then arrange(g)
        else
            g:newGame(1515)
            g.catches,g.turns=0,0
            arrange(g)
        end
        gfx.setDrawOffset(g.offsetX or 0,g.offsetY or 0)
        gfx.sprite.addDirtyRect(g.cameraX or 0,0,400,240)
    elseif g.freeze and g.holdResult>0 then
        gfx.setDrawOffset(0,0)
        g.freeze:draw(0,0)
        g.holdResult-=1
    else panel(g) end
end
