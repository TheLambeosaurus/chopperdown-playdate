---@diagnostic disable: need-check-nil
local T=SimTest
local function fresh()
    Save.reset()
    local g=H.freshGame()
    Live.switch(g,"normal")
    T.waitFrames(2)
    return g
end

T.add("stage: walking cannot collect air credit",function()
    local g=fresh()
    for _,off in ipairs({-20,-12,0,12,20}) do
        T.releaseAll()
        Live.open(g,"album","catch")
        T.waitFrames(1)
        T.tap(H.A)
        for _=1,200 do
            T.releaseAll()
            local dx=g.dropLesson.x+g.dropLesson.width/2+off-g.player.x
            if math.abs(dx)>4 then T.hold(dx>0 and H.RIGHT or H.LEFT) end
            T.waitFrames(1)
            if g.livePhase=="result" then break end
        end
        T.expect(g.dropLesson.collected and not g.run.caught and not g.cleared,"walk "..off)
    end
    T.releaseAll()
    Live.switch(g,"normal")
end)

T.add("stage: reliable B edges, shared cadence and passive cooling",function()
    local g=fresh()
    local function count(n)
        T.releaseAll()
        g:newGame(55)
        H.pinHelicopter(g).health=50000
        H.crank(0,n)
        local shots={}
        g.gun.spawnShot=function() shots[#shots+1]=RunClock.frame end
        return shots
    end
    for _,n in ipairs({2,3,4,6,8,11,15,30,45}) do
        local shots=count(n)
        T.tap(H.B)
        H.crank(0,0)
        T.waitFrames(10)
        T.expectEq(#shots,1,"one tap "..n)
        T.expectEq(shots[1],1,"ready edge "..n)
        shots=count(n)
        -- At 45 degrees per tick the real starter jams during the second
        -- half of this sample. Check that cadence before the heat limit.
        local ticks=n>30 and 45 or 90
        T.holdFor(H.B,ticks)
        T.expectEq(#shots,1+math.floor((ticks-1)*math.max(10,n)/45),"one cadence "..n)
    end
    Settings.reset()
    for _,swap in ipairs({false,true}) do
        count(48)
        g.inventory:addGun("UZI")
        T.waitUntil(function() return g.gun.jamLeft>0 end,120,"jam")
        Crank.override={docked=true}
        if swap then T.tap(H.UP) end
        T.waitFrames(48)
        if swap then T.tap(H.UP) T.waitFrames(1) end
        T.expectEq(g.gun.gun.name,"MACHINE_GUN","starter")
        T.expectEq(g.gun.jamLeft,0,"cooled")
    end
end)

T.add("stage: all four new replies through world contacts",function()
    local g=fresh()
    for _,id in ipairs({"pickupLine","skipBeat","liveWire","moonBounce"}) do
        T.releaseAll()
        Live.open(g,"album",id)
        T.waitFrames(1)
        T.tap(H.A)
        for f=1,155 do
            H.playPhrase(g,f)
            if g.cleared then break end
        end
        T.expect(g.cleared and g.run.cards[id],id)
        if id=="pickupLine" then T.expect(g.dropLesson.towUntil and not g.run.caught,"tow only") end
        T.releaseAll()
        T.waitFrames(25)
        T.expectEq(g.livePhase,"result","finish "..id)
        T.expectEq(RunClock.frame-g.winTick,25,"payoff outside clock")
    end
    T.expect(not Save.get("stats"),"borrowed gear")
    T.tap(H.DOWN)
end)

local function recording(map,last)
    return {map=map,events={{id="turn",map=map,tick=90},{id="catch",map=map,tick=311},
        {id="backbeat",map=map,tick=last}}}
end
local function play(g)
    T.releaseAll()
    T.waitFrames(2)
    T.tap(H.A)
    local player=g.player
    for _=1,980 do
        if g.livePhase~="play" then break end
        H.playPhrase(g,g.show.age+1)
    end
    T.releaseAll()
    T.waitFrames(3)
    T.expectEq(g.show.row.hits,3,"three completed moves")
    T.expectEq(player,g.player,"same chase")
    T.expect(g.show.clock>120,"total time")
end

T.add("stage: connected chase, signatures and replacement",function()
    local g=fresh()
    local a,b=recording("jungle",359),recording("jungle",335)
    T.expectEq(Encore.pattern(a)[3],8,"delayed answer")
    T.expectEq(Encore.pattern(b)[3],6,"early answer")
    Encore.save(a)
    Encore.save(recording("snow",335))
    Encore.save(recording("reef",359))
    T.expectEq(#Encore.library(),4,"map favorites")
    Live.open(g,"encore",nil,a)
    play(g)
    T.tap(H.RIGHT)
    play(g)
    T.expectEq(g.livePhase,"sign","first initials")
    T.tap(H.A)
    T.expectEq(g.livePhase,"handoff","second call")
    play(g)
    T.tap(H.A)
    T.expectEq(g.livePhase,"match","signed result")
    T.expect(Encore.save(b),"confirmation required")
    Encore.save(b,true)
    local result=Save.get("stageMatches")[1]
    T.expectEq(result.key,Encore.key(a),"original recording")
    T.expect(result.first.name~=result.second.name,"both signatures")
    T.expectEq(Stage.compare({name="JAY",hits=2,errors={false,3,0}},{name="RIN",hits=2,errors={5,1,false}}),"RIN wins","matched only")
    T.expect(not Save.get("stats") and not Save.get("records"),"independent scores")
    T.tap(H.DOWN)
    Live.switch(g,"encore")
    T.tap(H.LEFT)
    T.expectEq(g.livePhase,"history","browse matches")
    T.expectEq(Encore.key(g.take),Encore.key(a),"rematch original")
    T.tap(H.A)
    T.expect(g.show.pass and g.show.seat==1,"one-button rematch")
    Live.switch(g,"normal")
end)

T.add("stage: fourteen routes across new year with all codas",function()
    local g=fresh()
    local date,seen=20270107,{}
    for _=1,14 do
        local _,index=Soundcheck.route(date)
        T.expect(not seen[index],"unique day "..date)
        seen[index]=true
        g.today=function() return date,"test" end
        Live.switch(g,"daily set")
        T.waitFrames(2)
        T.tap(H.A)
        H.finishTour(g)
        T.tap(H.UP)
        T.expectEq(Soundcheck.help()[1],"20s / Solo coda","pause")
        T.tap(H.A)
        H.finishTour(g)
        T.expect(Save.get("stageCodas")["r"..index],"coda "..date)
        date=Records.previousDay(date)
    end
    T.tap(H.RIGHT)
    T.expect(g.show.pass and g.take.route,"pass the set")
    T.tap(H.DOWN)
end)

T.add("stage: one player through every map, and a missed turn continues",function()
    local g=fresh()
    for _,map in ipairs(Director.LEVELS) do
        T.releaseAll()
        Live.open(g,"encore",nil,recording(map,359))
        T.waitFrames(2)
        T.tap(H.A)
        local p=g.player
        for _=1,980 do
            if g.livePhase~="play" then break end
            if g.lesson=="catch" then
                T.releaseAll()
                local c=g.dropLesson
                local dx=c.x+c.width/2-p.x
                if math.abs(dx)>4 then T.hold(dx>0 and H.RIGHT or H.LEFT) end
                if c.y+c.height>p.y-50 then T.hold(H.A) T.just[H.A]=true end
                T.waitFrames(1)
            else H.playPhrase(g,g.show.age+1) end
        end
        T.expectEq(g.show.row.hits,3,map.." completed")
        T.expectEq(g.levelName,map,"map retained")
        T.expectEq(g.player,p,"same player")
    end
    T.releaseAll()
    Live.open(g,"encore",nil,recording("jungle",359))
    T.waitFrames(2)
    T.tap(H.A)
    T.waitFrames(305)
    T.expectEq(g.lesson,"catch","continues")
    T.expectEq(g.show.row.errors[1],false,"miss retained")
    Live.switch(g,"normal")
end)

T.add("stage: choose a full band's request and feature its solo",function()
    local g=fresh()
    g.band:setMembers(11)
    Save.set("stats",{postcards={bell={map="snow",stamps=3},backbeat={map="jungle",stamps=2}}})
    g:newGame(56)
    g:gameOver()
    local screen=g.gameOverScreen
    screen.page="album"
    for i,item in ipairs(Mastery.list) do if item.id=="bell" then screen.cardIndex=i end end
    screen:moveRow(-1)
    T.expectEq(Save.get("request"),"bell","pin")
    screen:play()
    T.expectEq(Music.state.featured,Mastery.part("bell"),"listen")
    screen:back()
    for i,song in ipairs(Music.SONGS) do if song.key=="tico tico" then screen.song=i end end
    screen:play()
    screen:cycle(1)
    T.expectEq(#screen.soloChoices,1,"only clean")
    T.expectEq(Music.state.featured,Mastery.part("bell"),"jukebox")
    screen:back()
    screen:play()
    T.expect(g.playing,"normal retry")
end)

T.add("stage: precision focus, deliberate reversal and expiration",function()
    local g=fresh()
    Live.switch(g,"remix")
    T.tap(H.RIGHT)
    T.tap(H.A)
    T.waitFrames(2)
    local boss=g.helicopter --[[@as Boss]]
    local ice=boss.parts[1]
    ice:hit({ammo=AMMO_TYPE.FROST})
    T.tap(H.UP)
    T.waitFrames(1)
    boss.playerX=boss.parts[2]:center()
    T.expectEq(boss:currentTarget(),ice,"quick Rail")
    g.player.turnedAt=RunClock.frame
    T.expect(boss:currentTarget()~=ice,"turn breaks focus")
    ice.iceUntil=RunClock.frame-1
    T.expect(not boss:iceTarget(),"expired")
    Live.switch(g,"normal")
end)
