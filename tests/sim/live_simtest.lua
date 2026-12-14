---@diagnostic disable: need-check-nil -- each test requires its staged game
local T=SimTest
local function boot()
    Save.reset()
    local g=H.freshGame()
    Live.switch(g,"normal")
    T.waitFrames(2)
    return g
end
T.add("live: early press window across four kits",function()
    Save.reset()
    local g=H.freshGame()
    for _,id in ipairs({"RAIL","BOOMERANG","FROST","RPG"}) do
        for _,early in ipairs({3,2,1,0}) do
            T.releaseAll()
            g:newGame(1234)
            local h=H.pinHelicopter(g)
            h.health=5000
            local w=H.equip(g,id)
            local gap=math.ceil(w.reloadTime*30)
            T.tap(H.B)
            local shot=g.gun.lastShotMS
            T.waitFrames(gap-early-1)
            T.tap(H.B)
            T.waitFrames(6)
            T.expectEq(shot~=g.gun.lastShotMS,early<=2,id.." early "..early)
        end
    end
end)
T.add("live: pin, cancel, hold and quick swap",function()
    local g=boot()
    g.inventory:addGun("UZI")
    g.inventory:addGun("RAIL")
    T.hold(H.UP)
    T.just[H.UP]=true
    T.waitFrames(10)
    T.tap(H.RIGHT)
    T.hold(H.B)
    T.just[H.B]=true
    T.waitFrames(2)
    T.screenshot("live_pin")
    T.release(H.UP)
    T.waitFrames(3)
    T.expectEq(g.inventory.currentIdx,1,"no equip on pin")
    T.expect(not g.gun.lastShotMS,"no shot on release")
    T.releaseAll()
    g.quick,g.quickLeft="UZI",20
    T.tap(H.UP)
    T.waitFrames(1)
    T.expectEq(g.inventory:getCurrentGun().name,"RAIL","pin wins")
    T.tap(H.UP)
    T.waitFrames(1)
    T.expectEq(g.inventory.currentIdx,1,"paired return")
end)

local function playSet(g,mode)
    Live.switch(g,mode)
    T.waitFrames(2)
    T.screenshot("live_"..(mode=="soundcheck" and "solo" or "set"))
    T.tap(H.A)
    if mode=="daily set" then H.finishTour(g) return end
    for i=1,1400 do
        local phase,part,age,done,tick=Soundcheck.state()
        if phase=="result" then
            T.expectEq(done,3,"three real duets "..mode)
            T.expect(tick<1350,"before timeout")
            return
        end
        if phase=="play" and part==3 and age%70==6 then T.tap(H.UP)
        elseif phase=="play" and part==3 and (age%70==4 or age%70==9) then T.tap(H.B)
        elseif phase=="play" and part~=3 and (age%107==31 or age%107==80) then T.tap(H.UP)
        elseif phase=="play" and part~=3 and (age%107==3 or age%107==33) then T.tap(H.B)
        else T.waitFrames(1) end
    end
    T.expect(false,"must finish")
end

T.add("live: timed solo and daily, archive, initials, timeout and isolation",function()
    local g=boot()
    playSet(g,"soundcheck")
    T.expect(Save.get("soundcheckPB")~=nil,"best time")
    T.expect(g.run.cards.bell,"Glass bell played")
    T.tap(H.A)
    T.waitFrames(1352)
    T.expectEq(Soundcheck.state(),"result","times out")
    playSet(g,"daily set")
    local today=g:today()
    T.expectEq(Records.setBoard(today).last.done,3,"daily saved")
    T.tap(H.B)
    T.waitFrames(2)
    T.screenshot("live_board")
    T.tap(H.A)
    T.tap(H.UP)
    T.tap(H.A)
    T.expectEq(Records.setBoard(today).last.initials,"ZOU","signed")
    T.tap(H.B)
    T.tap(H.LEFT)
    T.tap(H.A)
    T.waitFrames(1352)
    T.expectEq(Records.setBoard(Records.previousDay(today)).count,0,"archive is practice")
    T.tap(H.DOWN)
    T.expect(not g.practice and not g.session and g.playing,"survival restored")
    T.expect(not Save.get("stats") and not Save.get("records"),"no crossover")
end)

T.add("live: every postcard loads its real kit and arena",function()
    local g=boot()
    g:gameOver()
    local s=g.gameOverScreen
    s.page="album"
    for i,item in ipairs(Mastery.list) do
        s.cardIndex=i
        s:play()
        T.waitFrames(2)
        T.tap(H.A)
        T.waitFrames(5)
        T.expectEq(g.lesson,item.id,"selected card")
        T.expect(g.playing and g.practice,"free rehearsal "..item.id)
        T.expectEq(g.director.wave,Live.wave(item.id),"arena")
        T.holdFor(H.B,10)
        T.waitFrames(6)
        if g.livePhase=="play" then Live.ended(g) end
        T.tap(H.DOWN)
        T.expect(s.showing and s.page=="album","back to album")
    end
    T.expectEq(Records.read("standard").count,1,"only the original result")
    T.expectEq(Mastery.count(Save.get("stats")),0,"drills give no stamps")
end)

T.add("live: remix boss and arrangement transitions",function()
    local g=boot()
    Live.switch(g,"remix")
    T.tap(H.A)
    T.waitFrames(4)
    T.expectEq(g.helicopter.kind,"boss","opening boss")
    g:onHelicopterDowned(g.helicopter,"shot")
    T.waitFrames(2)
    T.expectEq(g.livePhase,"choose","arrangement after boss")
    T.screenshot("live_choose")
    T.tap(H.A)
    T.expect(g.player.airStep,"jump borrowed")
    g.director.wave=17
    g:startWave()
    T.tap(H.RIGHT)
    T.tap(H.A)
    Mastery.earn("bell")
    T.waitFrames(2)
    T.expect(g.player.dashUntil>RunClock.frame,"duet dash")
    g:gameOver()
    T.tap(H.DOWN)
    T.expect(not g.practice and not g.session,"back to Survival")
    T.expect(not Save.get("records"),"no ranked submission")
end)

T.add("live: stamps persist once per run and time races stay in their seed",function()
    local g=boot()
    Save.set("stats",{postcards={bell={map="snow"}}})
    g:newGame(42)
    Mastery.earn("bell")
    T.expectEq(g.run.cards.bell.stamps,1,"legacy card")
    g.targetMoving=true
    Mastery.earn("bell")
    Mastery.earn("bell")
    T.expectEq(g.run.cards.bell.stamps,2,"one promotion only")
    T.waitFrames(10)
    Records.split(g,"First down")
    g:gameOver()
    local s=g.gameOverScreen
    s:moveRow(-1)
    s:moveRow(-1)
    s:cycle(-1)
    s:play()
    T.expectEq(g.runSeed,42,"same seed")
    T.waitFrames(8)
    Records.split(g,"First down")
    T.expect(g.run.delta:find("-",1,true),"signed improvement")
    g.player.onHurt("Test")
    Mastery.earn("bell")
    T.expectEq(g.run.cards.bell.stamps,2,"hurt blocks mastery")
    T.waitFrames(90)
    Mastery.earn("bell")
    g:gameOver()
    T.expectEq(Save.get("stats").postcards.bell.stamps,3,"clean stamp")
    T.waitFrames(2)
    T.screenshot("live_split")
    s:moveRow(-1)
    s:moveRow(-1)
    s:moveRow(-1)
    s:play()
    T.waitFrames(2)
    T.screenshot("live_album")
    s:back()
    s:moveRow(1)
    s:cycle(1)
    T.waitFrames(2)
    T.screenshot("live_modes")
end)

T.add("live: opening reply recognizes real alternating hits and starter",function()
    local g=boot()
    local h=H.pinHelicopter(g)
    h.health=5000
    H.equip(g,"UZI")
    T.holdFor(H.B,6)
    T.waitUntil(function() return Mastery.replyReady(g) end,36,"both sides connect")
    T.waitFrames(2)
    T.screenshot("live_reply")
    T.tap(H.UP)
    T.waitFrames(2)
    T.tap(H.B)
    T.waitUntil(function() return g.run.cards.backbeat end,40,"starter finishes")
    T.waitFrames(3)
    T.screenshot("live_stamp")
    T.expectEq(g.run.cards.backbeat.stamps,1,"real first stamp")
end)

T.add("live: band rotation, walking, favorite opener and featured musician",function()
    local g=boot()
    local names={}
    for w=1,85,14 do names[Band.songFor(w)]=true end
    for _,song in ipairs(Levels.jungle.songs) do T.expect(names[song],song) end
    local b=g.band
    b:appear()
    local walker=b:current()
    b:switchTo("swamp")
    b:switchTo("legends")
    T.expect(b:current()==walker,"walk resumes")
    b:setMembers(11)
    b:respond("bell")
    b:update(15)
    T.expect(Music.state.featured,"featured part")
    g:gameOver()
    local s=g.gameOverScreen
    s:moveRow(-1)
    for i,song in ipairs(Music.SONGS) do if song.key=="sumer" then s.song=i end end
    s:play()
    s:play()
    T.expectEq(Save.get("openers").jungle,"sumer","opener saved")
    g:newGame(1)
    T.expectEq(Music.state.song,"sumer","Normal opener")
    g.mode="daily"
    g:newGame(1)
    T.expectEq(Music.state.song,"tico tico","daily standard")
end)

T.add("live: boss final beat interrupts exactly one attack",function()
    local g=boot()
    local b=g:spawnSpec({kind="boss"}) --[[@as Boss]]
    local p=b.parts[1]
    p.warn=6
    b:hitPart(p,{ammo={damage=999}})
    T.expect(b.rest,"rest earned")
    local second=b.parts[2]
    b:fire(second,150,90)
    T.expect(not b.rest,"rest consumed")
    T.expectEq(H.countTagged("bossrocket"),0,"canceled")
    b:fire(second,150,90)
    T.expect(H.countTagged("bossrocket")>0,"next attack proceeds")
end)

T.add("live: reef trail, bayou ember, steam opt-in and lunar center",function()
    local g=boot()
    g:loadLevel("reef")
    MapWeapons.wake(220,80)
    local trail=g.map.wake
    MapWeapons.wake(215,60)
    T.expect(g.map.wake==trail,"no wake spam")
    for _,s in ipairs(playdate.graphics.sprite.getAllSprites()) do
        if H.isA(s,WakeRing) then
            g.player:moveTo(s.x,s.y+13)
            s:update()
        end
    end
    T.expect(g.run.cards.wake,"all rings")
    g:loadLevel("swamp")
    local gas=g.map.gas
    for _,v in ipairs(gas) do v.state="fat" end
    local pool=FirePool(gas[2].x-60,gas[2].surface,AMMO_TYPE.MORTAR)
    local shot={age=1}
    MapWeapons.ember(shot,pool.x,pool.y-5)
    MapWeapons.ember(shot,gas[2].x,gas[2].y-10)
    T.expect(shot.spent and g.run.cards.skip,"one ember")
    T.expect(gas[1].state=="fat" or gas[3].state=="fat","no cascade")
    Live.open(g,"album","steam")
    T.tap(H.A)
    T.waitFrames(20)
    local p,h=g.player,g.helicopter --[[@as Helicopter]]
    h:hit({ammo=AMMO_TYPE.FROST})
    local vent=g.map.vents[1]
    H.equip(g,"FLAMER")
    local jet=FlameJet(g.gun)
    local x,y=Damage.center(h)
    jet:tick(x,y+40,270,AMMO_TYPE.FLAME)
    T.expect(g.run.cards.steam,"chilled into rising flame")
    p:moveTo(vent.x,vent.y-30)
    vent:update()
    T.expect(p.steamUntil,"optional lift waits")
    T.hold(H.A)
    vent:update()
    T.releaseAll()
    T.expect(not p.steamUntil,"lift taken")
    Live.open(g,"album","lunar")
    T.tap(H.A)
    T.waitFrames(4)
    h=g.helicopter --[[@as Helicopter]]
    h:moveTo(Level.current.landingX-h.width/2,g.map:groundY(Level.current.landingX)-h.height/2)
    h:tractor(4)
    h:updateTractor()
    T.expect(g.run.cards.TRACTOR and g.run.cards.lunar,"both landing awards")
    Live.exit(g)
end)

T.add("live: debug defaults and confirmation follow selection",function()
    local g=boot()
    local d=g.debugPanel
    d:show()
    d:select("God mode")
    d:activate()
    d:select("Reset assists")
    d:activate()
    T.expect(not Debug.godMode and g.practice,"assists off but unranked")
    d:select("Reset tuning")
    d:activate()
    d:move(1)
    T.expect(not d.confirming and d.message=="","no stale prompt")
    d:select("Reset save data")
    d:activate()
    T.waitFrames(2)
    T.screenshot("live_debug")
    d:close()
end)

T.add("live: play alternate order and repeat the same daily route",function()
    local g=boot()
    local today=g.today
    g.today=function() return 20261213,"12/13" end
    playSet(g,"daily set")
    local first=Records.setBoard(20261213).last.tick
    playSet(g,"daily set")
    T.expectEq(Records.setBoard(20261213).last.tick,first,"fixed split")
    T.expectEq(Records.setBoard(20261213).rank,1,"shared place")
    g.today=today
    Live.exit(g)
end)

T.add("live: snow reversal, second contact and contextual Storm hint",function()
    local g=boot()
    g:loadLevel("snow")
    local h=H.pinHelicopter(g)
    local p=g.player
    T.waitFrames(20)
    p.vx,p.onGround=120,true
    T.tap(H.LEFT)
    T.expect(p.skidUntil>=RunClock.frame,"skid armed")
    local gun=H.equip(g,"BOOMERANG")
    h:moveTo(p.x-h.width/2,55)
    local x,y=Damage.center(h)
    local shot=Boomerang(gun,x,y,270,AMMO_TYPE.BOOMERANG,140)
    shot.first,shot.age,shot.returning=g:spawnSpec{kind="scout",pattern="hover"},1,true
    shot:update()
    T.expect(g.run.cards and g.run.cards.skate,"second contact on skid")
    g.inventory:addGun("FROST")
    g.inventory:addGun("STORM")
    g.inventory:addGun("FLAMER")
    g.aimTarget=h
    h:hit({ammo=AMMO_TYPE.FROST})
    g.guide:drawTray(g.inventory.guns,4,g)
    T.expectEq(g.guide.partner,"FROST","chilled first")
    h.chilledLeft=0
    Damage.burn(h,30,"embers")
    g.guide:drawTray(g.inventory.guns,4,g)
    T.expectEq(g.guide.partner,"FLAMER","burning")
end)

T.add("live: three crank turns and canceled tray stay separate",function()
    local g=boot()
    local h=H.pinHelicopter(g)
    h.health=5000
    H.crank(0,20)
    T.waitFrames(54)
    T.expectEq(g.gun.turns,3,"rhythm meter")
    g.inventory:addGun("BOOMERANG")
    g.inventory.guns[2].ammo=0
    T.just[H.UP]=true
    T.hold(H.UP)
    T.waitFrames(10)
    T.tap(H.LEFT)
    T.hold(H.B)
    local last=g.gun.lastShotMS
    T.release(H.UP)
    T.waitFrames(1)
    T.expectEq(g.gun.lastShotMS,last,"no queued shot on cancel")
    T.releaseAll()
end)
