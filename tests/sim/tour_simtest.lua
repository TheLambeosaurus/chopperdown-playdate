---@diagnostic disable: need-check-nil
local T=SimTest
local function fresh()
    Save.reset()
    local g=H.freshGame()
    Live.switch(g,"normal")
    T.waitFrames(2)
    return g
end

T.add("tour: all authored sets and optional solo encore",function()
    local g=fresh()
    for day=12,15 do
        g.today=function() return 20261200+day,"test" end
        Live.switch(g,"daily set")
        T.waitFrames(1)
        T.tap(H.A)
        H.finishTour(g)
        local date=g:today()
        local board=Records.setBoard(date)
        T.expectEq(board.rows[1].done,3,"three stages on "..date)
        if day==12 then
            T.tap(H.UP)
            T.tap(H.A)
            H.finishTour(g)
            T.expect(Save.get("stageCodas"),"solo time")
            T.expectEq(Records.setBoard(date).count,1,"separate finale")
        end
    end
    T.expect(not Save.get("stats"),"no career writes")
    for day=16,23 do Records.submitSet(20261200+day,{34}) end
    g.today=function() return 20261212,"stale" end
    Live.switch(g,"daily set")
    T.tap(H.A)
    H.finishTour(g)
    T.expectEq(Records.setBoard(20261212).count,0,"expired clock is practice")
    T.tap(H.DOWN)
end)

T.add("tour: real contacts for all new cards and steam boost",function()
    local g=fresh()
    for _,id in ipairs({"rimshot","strings","floe","pendulum","steam","coldMoon"}) do
        T.releaseAll()
        Live.open(g,"album",id)
        T.waitFrames(1)
        T.tap(H.A)
        for f=1,210 do
            H.playPhrase(g,f)
            if g.livePhase=="result" then break end
        end
        T.expect(g.cleared and g.run.cards[id],id.." played")
        if id=="steam" then T.expect(g.player.tookSteam,"ride the lift") end
        T.releaseAll()
        T.waitFrames(20)
    end
    T.expect(not Save.get("stats"),"no free stamps")
end)

T.add("tour: hold Up 1 through 8 preserves one B edge and 9 cancels",function()
    local g=fresh()
    for frames=1,9 do
        T.releaseAll()
        g:newGame(42)
        g.inventory:addGun("RAIL")
        T.hold(H.UP)
        T.just[H.UP]=true
        T.tap(H.B)
        T.waitFrames(frames-1)
        T.releaseAll()
        T.waitFrames(3)
        T.expectEq(g.gun.gun.name,"RAIL","swap "..frames)
        T.expectEq(g.gun.gun.ammo,GUN_TYPE.RAIL.ammo-(frames<9 and 1 or 0),"single shot "..frames)
    end
end)

T.add("tour: pin precedence, reply recall, ranked encore and favorite",function()
    local g=fresh()
    local h=H.pinHelicopter(g)
    h.health=5000
    T.waitFrames(25)
    for f=1,14 do
        T.releaseAll()
        T.hold(f<12 and H.RIGHT or H.LEFT)
        T.waitFrames(1)
    end
    T.releaseAll()
    g.player.onGround=false
    local c=Crate(g.player.x,"UZI")
    c.drop={}
    g.player.onPickup(c)
    g.previousGun="UZI"
    Mastery.earn("backbeat",nil,h)
    Mastery.flush(g)
    g.player.onPickup(Crate(g.player.x,"RAIL"))
    T.expectEq(g.inventory.guns[g:swapIndex()].name,"UZI","reply protected")
    g.pin={"MACHINE_GUN","RAIL"}
    T.expectEq(g.inventory.guns[g:swapIndex()].name,"RAIL","pin wins")
    g.pin=nil
    T.tap(H.UP)
    T.waitFrames(1)
    T.expect(not g.recall,"recall spent")
    g:gameOver()
    local take=Save.get("stats").encore
    T.expectEq(#take.events,3,"three highlights")
    local s=g.gameOverScreen
    T.waitFrames(3)
    s:moveRow(-1)
    s:moveRow(-1)
    s:cycle(-1)
    s:cycle(-1)
    s:play()
    T.expectEq(s.page,"encores","jukebox")
    s:moveRow(-1)
    T.expectEq(#Encore.library(),2,"favorite")
    s:cycle(1)
    s:moveRow(1)
    T.waitFrames(4)
    s:play()
    T.tap(H.UP) -- free-tempo rehearsal path
    for i,e in ipairs(take.events) do
        T.releaseAll()
        T.waitFrames(1)
        T.tap(H.A)
        T.expectEq(g.lesson,e.id,"leg "..i)
        for f=1,185 do
            H.playPhrase(g,f)
            if g.livePhase=="result" then break end
        end
        T.expect(g.cleared,"recorded phrase "..e.id)
        T.releaseAll()
        T.waitFrames(20)
    end
    T.tap(H.DOWN)
    T.expect(s.showing and s.page=="encores","returns to library")
    T.expectEq(Records.read("standard").count,1,"no extra scores")
    T.expectEq(Save.get("stats").runs,1,"no career changes")
    s:back()
    s:back()
    s:play()
    T.expect(g.playing and not g.practice,"instant retry")
end)

T.add("tour: contact motion, full clean window and late damage",function()
    local g=fresh()
    Save.set("stats",{postcards={bell={map="snow",stamps=1},relay={map="snow",stamps=2}}})
    g:newGame(318)
    local h=H.pinHelicopter(g)
    h.health,g.spawnDelay=5000,math.huge
    g.player.hit=function() end -- only the deliberate late hit below
    g.targetMoving=true
    h:hit({ammo=AMMO_TYPE.FROST})
    h:hit({ammo=AMMO_TYPE.RAIL})
    T.expectEq(g.run.cards.bell.stamps,1,"other motion ignored")
    Mastery.earn("relay",nil,h)
    Mastery.flush(g)
    T.expectEq(g.run.cards.relay.stamps,2,"too soon")
    T.waitFrames(91)
    Mastery.earn("relay",nil,h)
    g.player.onHurt("late")
    Mastery.flush(g)
    T.expectEq(g.run.cards.relay.stamps,2,"same tick veto")
    T.waitFrames(90)
    Mastery.earn("relay",nil,h)
    Mastery.flush(g)
    T.expectEq(g.run.cards.relay.stamps,3,"earned clean")
end)

T.add("tour: rematch freezes draws across crate unlock",function()
    local g=fresh()
    Save.set("stats",{kills=39})
    g:newGame(231)
    local function draw()
        local names={}
        for i=1,8 do names[i]=Crate(100).itemName end
        return table.concat(names,",")
    end
    local before=draw()
    local size=#g.manifest
    g.run.kills=1
    Records.split(g,"Test")
    g:gameOver()
    local s=g.gameOverScreen
    s:moveRow(-1)
    s:moveRow(-1)
    s:cycle(-1)
    s:play()
    T.expectEq(draw(),before,"all eight draws")
    T.expect(g.ghost and g.ghost.Test,"same rules")
    g:newGame(231)
    T.expectEq(#g.manifest,size+1,"fresh unlock")
    T.expect(not g.ghost,"different rules")
end)

T.add("tour: moving take, quick restart and Precision opening",function()
    local g=fresh()
    Live.open(g,"album","bell")
    T.tap(H.UP)
    T.tap(H.A)
    T.waitFrames(16)
    T.hold(H.DOWN)
    T.holdFor(H.B,12)
    T.releaseAll()
    T.waitFrames(4)
    T.expect(g.advanced and g.ghostTrace[3],"ghost after restart")
    T.expect(RunClock.frame<10,"quick restart")
    Live.switch(g,"remix")
    T.tap(H.RIGHT)
    T.tap(H.A)
    T.waitFrames(2)
    T.expectEq(g.arrangement,2,"opening choice")
    local boss=g.helicopter --[[@as Boss]]
    local part=boss.parts[1]
    part.warn=5
    part:hit({ammo=AMMO_TYPE.FROST})
    T.expect(part.dent and not boss.rest,"dent only")
    part:hit({ammo=AMMO_TYPE.RAIL})
    T.waitFrames(1)
    T.expect(g.player.dashUntil>RunClock.frame,"boss reply")
    T.holdFor(H.RIGHT,6)
    T.tap(H.LEFT)
    T.expectEq(g.turns,1,"turn used")
    Live.switch(g,"normal")
end)

T.add("tour: three distinct cues, one favorite per band, muted replay",function()
    local g=fresh()
    for _,id in ipairs({"down","backbeat","relay","bell","catch","turn","rimshot","rimshot"}) do
        Encore.capture(g,id)
        T.waitFrames(2)
    end
    local take=g.run.recording
    T.expectEq(#take.events,3,"bounded highlights")
    T.expectEq(take.events[1].id,"catch","catch retained")
    T.expectEq(take.events[2].id,"turn","reversal retained")
    T.expectEq(take.events[3].id,"rimshot","last duet")
    g:gameOver()
    Encore.save(take)
    Encore.save(take)
    T.expectEq(#Encore.library(),2,"last plus a single favorite")
    local play=Music.encoreNote
    local beats={}
    Music.encoreNote=function(event,answer)
        beats[#beats+1]=event.id..(answer and "+" or "")
        play(event,answer)
    end
    Encore.listen(take)
    T.waitFrames(100)
    Music.encoreNote=play
    T.expectEq(table.concat(beats,","),"catch,turn,rimshot,catch+,turn+,rimshot+","two bars")
    g.gameOverScreen:play()
    T.expect(g.playing,"retry")
end)

T.add("tour: missed flash, declined boosts and one loop per throw",function()
    local g=fresh()
    local p=g.player
    local arc={returning=false,x=165,y=100}
    p.arcs={[arc]=true}
    MapWeapons.crossing(100,100,200,100,true)
    T.expect(not arc.looped,"outbound ignored")
    arc.returning=true
    MapWeapons.crossing(100,135,200,135,true)
    T.expect(not arc.looped,"outside diamond")
    MapWeapons.crossing(100,100,200,100,false)
    T.expect(not arc.looped,"preview ignored")
    MapWeapons.crossing(100,100,200,100,true)
    T.expect(arc.looped and g.run.cards.strings,"one loop")
    arc.orbit=9
    MapWeapons.crossing(100,100,200,100,true)
    T.expectEq(arc.orbit,9,"no restart")
    p.arcs=nil
    g:loadLevel("reef")
    MapWeapons.wake(130,74,true)
    local ring=WakeRing(p.x,p.y-13,g.map.wake,true)
    ring:update()
    T.expect(not g.run.cards.floe and ring.floe,"A required")
    T.just[H.A]=true
    ring:update()
    T.expect(g.run.cards.floe and p.vy<0,"opt-in boost")
    T.releaseAll()
end)
