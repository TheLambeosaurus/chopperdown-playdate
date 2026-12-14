---@diagnostic disable: need-check-nil -- these tests require the staged objects
local T = SimTest
local function fresh()
    Save.reset()
    local g = H.freshGame()
    if g.training then Practice.exit(g,"normal") end
    g.mode = "normal"
    g:newGame(1234)
    T.waitFrames(3)
    return g, H.pinHelicopter(g)
end

T.add("encore: no preview shots and one frame swap buffer", function()
    local g,h = fresh()
    h.health = 5000
    for _,id in ipairs({"RAIL","FROST","STORM","BOOMERANG"}) do g.inventory:addGun(id) end
    g.score.total, g.score.combo = 99999999, 8
    local rail = g.inventory.guns[2]
    local ammo = rail.ammo
    T.hold(H.B)
    T.hold(H.UP)
    T.just[H.UP] = true
    T.waitFrames(8)
    T.expectEq(g.inventory.currentIdx,1,"no early commit")
    T.waitFrames(2)
    T.expectEq(g.selector,2,"initial preview")
    H.crank(0,30)
    for i=1,5 do T.tap(H.RIGHT) end
    T.tap(H.RIGHT)
    T.waitFrames(2)
    T.screenshot("encore_tray")
    T.expectEq(rail.ammo,ammo,"no preview shots")
    T.expectEq(h.health,5000,"no crank shots")
    T.release(H.UP)
    T.waitFrames(1)
    T.expectEq(g.gun.gun.name,"FROST","commit on release")
    T.expect(g.gun.gun.ammo < g.gun.gun.maxAmmo,"held B resumes")
    T.releaseAll()
    T.tap(H.UP)
    T.waitFrames(1)
    T.expectEq(g.inventory.currentIdx,1,"last pair")
    g.quick,g.quickLeft="RAIL",60
    T.just[H.UP]=true
    T.hold(H.UP)
    T.tap(H.B)
    T.release(H.UP)
    T.waitFrames(1)
    T.expectEq(rail.ammo,ammo-1,"buffered tap goes to pickup")
    T.expectEq(g.hud.values.ammo,ammo-1,"same-frame HUD")
end)

T.add("encore: indirect hits preserve frost and storm earns duet", function()
    local g,h = fresh()
    h.health = 5000
    h:hit({ammo=AMMO_TYPE.FROST})
    Damage.burn(h,31,"embers")
    T.waitFrames(12)
    T.expect(h.chilledLeft>0,"burn leaves frost")
    Damage.area(h:centerX(),h.y+10,60,4)
    T.expect(h.chilledLeft>0,"splash leaves frost")
    local x,y = Damage.center(h)
    MapWeapons.storm(x,y+30,270,AMMO_TYPE.STORM,x,y)
    T.expectEq(h.chilledLeft,0,"deliberate shatter")
    T.expect(g.run.cards.relay and g.run.cards.firestorm,"overlapping duets")
    T.expect(not h.frostMark,"no stale hint")
    g:gameOver()
    T.waitFrames(2)
    T.screenshot("encore_result")
    T.expect(Save.get("stats").postcards.relay,"saved recording")
    local s = g.gameOverScreen
    s:moveRow(-1)
    T.waitFrames(2)
    T.screenshot("encore_jukebox")
    s:moveRow(-1)
    s:moveRow(-1)
    s:play()
    T.waitFrames(2)
    T.expectEq(s.page,"album","postcards")
    T.screenshot("encore_album")
    s:back()
    s:back()
    s:moveRow(1)
    s:moveRow(1)
    T.waitFrames(2)
    T.screenshot("encore_loadout")
end)

T.add("encore: four tempos use actual return hits without saving", function()
    local g = fresh()
    g:gameOver()
    local s = g.gameOverScreen
    s:moveRow(-1)
    s:moveRow(-1)
    s:play()
    T.waitFrames(2)
    T.expect(g.training,"practice entered")
    T.screenshot("encore_drill")
    for i=1,4 do
        T.tap(H.A)
        T.tap(H.B)
        T.tap(H.UP)
        T.waitFrames(4)
        T.tap(H.B)
        T.waitFrames(math.ceil(66*30/({15,20,25,30})[i]))
        T.expectEq(g.helicopter.health,4895,"duet at tempo "..i)
        T.expect(g.run.lastDuet,"return recorded")
        T.screenshot("encore_stage"..i)
    end
    T.holdFor(H.UP,4)
    T.screenshot("encore_rewind")
    T.tap(H.DOWN)
    T.expect(not g.training and g.playing,"resume normal")
    T.expectEq(Records.read("standard").count,1,"no practice score")
    T.expectEq(Mastery.count(Save.get("stats")),0,"no practice cards")
end)

T.add("encore: daily rematch details and signed rank", function()
    local g = fresh()
    g.mode="daily"
    for _,points in ipairs({130,400,500,250,180,300}) do
        g:newGame(1234)
        g.score.total=points
        g:gameOver()
    end
    local s=g.gameOverScreen
    s:back()
    s:moveRow(1)
    s:moveRow(1)
    T.expectEq(s.detail,"rematch","rematch page")
    T.waitFrames(2)
    T.screenshot("encore_daily")
    s:moveRow(-1)
    T.expectEq(s.page,"sign","can sign here")
    g.mode="normal"
    g:newGame()
end)

T.add("encore: live return duet and natural cooldowns",function()
    local g,h = fresh()
    T.waitUntil(function() return g.player.onGround end,50,"land")
    h.health=5000
    local boom = H.equip(g,"BOOMERANG")
    g.inventory:addGun("FROST")
    g.quick,g.quickLeft="FROST",60
    T.tap(H.B)
    T.tap(H.UP)
    T.waitFrames(4)
    T.tap(H.B)
    T.waitFrames(22)
    T.screenshot("encore_live")
    T.waitFrames(30)
    T.expectEq(h.health,4895,"105 damage in normal mode")
    T.expectEq(boom.ammo,2,"returned even after switching")
    g:gameOver()
    local duet = Save.get("stats").postcards.returnIce
    T.expectEq(duet.timing[2],6,"timing saved")
    T.expect(duet.timing[3] > 6,"return follows swap")
    T.waitFrames(2)
    T.screenshot("encore_earned")
end)

T.add("encore: branch geometry, range and boss order",function()
    local g,h = fresh()
    local ammo = AMMO_TYPE.STORM
    local x,y=Damage.center(h)
    local function add(dx)
        local other=g:spawnSpec({kind="gunship",pattern="hover"}) --[[@as Helicopter]]
        other:stopFlying()
        other:moveTo(h.x+dx,h.y)
        other.gun:stopShooting()
    end
    add(0.7*ammo.chainRange)
    add(-0.8*ammo.chainRange)
    local path = MapWeapons.chain(x,y,ammo,x,y)
    T.expectEq(#path,3,"three targets")
    T.expectEq(path[3].parent,path[1],"branch rooted at first target")
    T.expectEq(#MapWeapons.chain(x,600,ammo,x,y),0,"out of range")
    MapWeapons.storm(x,y+60,270,ammo,x,y)
    T.expect(g.run.cards.STORM,"triple")
    local boss = g:spawnSpec({kind="boss"}) --[[@as Boss]]
    for _,face in ipairs({true,false}) do
        boss.facingLeft=face
        boss:placeParts()
        local order=boss.bar.order
        for i=2,#order do T.expect(order[i].x>=order[i-1].x,"screen order") end
    end
end)

T.add("encore: a pool pops only one neighbor",function()
    local g = fresh()
    g.director.wave=9
    g:startWave()
    for _,gas in ipairs(g.map.gas) do
        gas.state,gas.t="rest",1
        gas:update()
        gas.state="fat"
    end
    local mid = g.map.gas[2]
    local pool = FirePool(mid.x,mid.surface+14,AMMO_TYPE.MORTAR)
    pool.life=41
    pool:update()
    local remaining = 0
    for _,gas in ipairs(g.map.gas) do if gas.state=="fat" then remaining+=1 end end
    T.expectEq(remaining,1,"one adjacent reaction")
    T.expect(g.run.cards.MORTAR,"jug solo")
end)

T.add("encore: all postcards and starters render",function()
    local g = fresh()
    for _,item in ipairs(Mastery.list) do Mastery.earn(item.id) end
    g:gameOver()
    local s=g.gameOverScreen
    s.page="album"
    for _=1,#Mastery.list do s:cycle(1) s:play() end
    T.expectEq(Mastery.count(s.stats),#Mastery.list,"complete collection")
    s.page,s.row="loadout",2
    for _=1,#Progress.WEAPONS do s:cycle(1) end
    Save.reset()
end)

T.add("encore: late frost, rewind and confirmed practice exit",function()
    local g = fresh()
    g.pendingMode="practice"
    T.tap(H.B)
    T.expect(not g.training and not g.pendingMode,"cancel keeps run")
    g.pendingMode="practice"
    T.tap(H.A)
    T.waitFrames(1)
    T.tap(H.A)
    T.tap(H.B)
    T.tap(H.UP)
    T.waitFrames(26)
    T.tap(H.B)
    T.waitFrames(120)
    T.expectEq(g.helicopter.health,4925,"one tick late scores 75")
    T.expect(not g.run.lastDuet,"late frost gets no duet")
    T.screenshot("encore_late")
    T.tap(H.DOWN)
    T.expect(not g.training and not g.practice,"ranked again")
    T.expectEq(Records.read("standard").count,0,"no abandoned score")
end)

T.add("encore: tractor drift, crater and cold landing",function()
    local g = fresh()
    g.director.wave=13
    g:startWave()
    local h=g:spawnSpec({kind="gunship",pattern="hover"}) --[[@as Helicopter]]
    h:stopFlying()
    h:moveTo(Level.current.landingX-h.width/2-8,125)
    h:hit({ammo=AMMO_TYPE.FROST})
    g.player.vx=140
    local x=h:centerX()
    for i=1,30 do
        h:tractor(5)
        if h:updateTractor() then break end
    end
    T.expect(h:centerX()>x and h:centerX()<=x+36,"bounded steering")
    T.expect(g.run.cards.TRACTOR and g.run.cards.coldMoon,"both postcards")
end)

T.add("encore: repeated hits and cluster feedback",function()
    local g,h = fresh()
    h.health=5000
    H.equip(g,"UZI")
    T.holdFor(H.B,25)
    T.expect(g.run.cards and g.run.cards.UZI,"pair connected")
    local x,y=Damage.center(h)
    local other=g:spawnSpec({kind="gunship",pattern="hover"}) --[[@as Helicopter]]
    other:stopFlying()
    other:moveTo(h.x+15,h.y)
    other.health=5000
    local shot=Projectile(x,y,270,AMMO_TYPE.RPG)
    shot:explode()
    T.expect(g.run.cards.RPG,"cluster")
    RailShot(x,y+90,270,AMMO_TYPE.RAIL,1)
    T.expect(g.run.cards.RAIL,"pierce")
    T.waitFrames(3)
    T.screenshot("encore_pierce")
end)

T.add("encore: curved boat hit emits a capped ribbon",function()
    local g = fresh()
    g.director.wave=5
    g:startWave()
    local h = g:spawnSpec({kind="gunship",pattern="hover"}) --[[@as Helicopter]]
    h:stopFlying()
    h:moveTo(230,20)
    local x,y = Damage.center(h)
    local t = HomingTorpedo(x,y,270,AMMO_TYPE.TORPEDO)
    t.heading=315
    t:update()
    T.expect(g.run.cards and g.run.cards.TORPEDO,"curved hit")
    T.expect(Effects.bubbleCount() <= 12,"reef particle limit")
    for _,s in ipairs(playdate.graphics.sprite.getAllSprites()) do
        if H.isA(s,Bubble) then T.expect(s:getImage(),"valid bubble radius") end
    end
end)
