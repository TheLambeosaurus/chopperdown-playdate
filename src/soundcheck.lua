-- Timed play uses the same world, input and hit recognition as Survival.
Soundcheck = {}
local game, daily, date, offset, locked, boardOpen, letter, initials, ranked, rank
local pd,gfx=playdate,playdate.graphics
local ink,paper=gfx.kColorBlack,gfx.kColorWhite
local mono,bold,large=Hud.FONT,gfx.font.new("fonts/Roobert-11-Bold"),gfx.font.new("fonts/Roobert-24-Medium")
local left,center,right=kTextAlignment.left,kTextAlignment.center,kTextAlignment.right
local acts={
    {"Storm relay","FROST","STORM","relay"},
    {"Glass bell","FROST","RAIL","bell"},
    {"Return duet","BOOMERANG","FROST","returnIce"}
}
local phase,part,tick,age,done,delay,times,best,record,unlockB
local set=acts
-- Each scene borrows the postcard arena and its real contact detector.
-- All routes are replayed with buttons in tour_simtest.
local routes={
    {"backbeat","catch","coldMoon"},
    {"bell","swim","returnIce"},
    {"rimshot","turn","strings"},
    {"relay","catch","floe"},
    {"returnIce","turn","steam"},
    {"bell","catch","pendulum"},
    {"backbeat","swim","strings"},
    {"rimshot","catch","coldMoon"},
    {"relay","swim","returnIce"},
    {"bell","turn","strings"},
    {"returnIce","catch","floe"},
    {"backbeat","turn","steam"},
    {"relay","catch","pendulum"},
    {"rimshot","swim","strings"}
}
-- Gregorian day number, with March first so leap days sit at year's end.
function Soundcheck.route(dateCode)
    local y,m,d=dateCode//10000,dateCode//100%100,dateCode%100
    if m<3 then y,m=y-1,m+12 end
    local day=365*y+y//4-y//100+y//400+(153*(m-3)+2)//5+d
    local index=day%#routes+1
    return routes[index],index
end
local routeIndex,finale
local hard=false
local function tour(ids)
    local parts={}
    for i,id in ipairs(ids) do
        local k=Live.kit(id)
        parts[i]={Encore.item(id).title,k[2],k[3],id}
    end
    return parts
end
local limit=45*30
local splits,recap
local function time(f) return string.format("%.2fs",f/30) end
local function rect(x,y,w,h,c) gfx.setColor(c or paper) gfx.fillRect(x,y,w,h) end
local function label(s,x,y,f,a,black)
    gfx.setImageDrawMode(black and gfx.kDrawModeFillBlack or gfx.kDrawModeFillWhite)
    gfx.setFont(f or mono)
    gfx.drawTextAligned(s,x,y,a or left)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end
local function member(key,i,x,y,scale)
    local img=Creatures.image(Bands.get(key).members[i],3)
    local w,h=img:getSize()
    scale=math.min(scale,38/w,54/h)
    img:drawScaled(x-w*scale/2,y-h*scale,scale)
end
local function icon(id,x,y)
    local img=gunIcon(GUN_TYPE[id])
    local w,h=img:getSize()
    local k=math.min(1.3,46/w,18/h)
    gfx.setImageDrawMode(gfx.kDrawModeInverted)
    img:drawScaled(x-w*k/2,y-h*k/2,k)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end
local card=gfx.image.new(400,240,ink)
local function paint()
    local intro=phase=="title"
    local full=done==3
    gfx.pushContext(card)
    gfx.clear(ink)
    rect(0,0,400,91)
    label(hard and "TOUR ENCORE   /   SOLO" or daily and ("SET  S"..date.."-3   "..(ranked and "LOCAL" or "PRACTICE")) or "CHOPPER DOWN   /   LIVE SET",12,4,mono,left,true)
    label(hard and "20 SEC" or "45 SEC",388,4,mono,right,true)
    label(intro and (hard and "Encore" or daily and "Daily Set" or "Soundcheck") or full and (record and "New best!" or "Full band!") or "Time up",12,23,large,left,true)
    label(intro and (daily and "Clear three stages" or "Play all three duets") or (done.."/3   "..(times[done] and time(times[done]) or "--")),13,66,mono,left,true)
    for i=1,5 do
        local key=({"legends","dragon","swamp","sky","moon"})[i]
        if intro or full or i<=done+1 then member(key,i,220+(i-1)*39,83-5*(i%2),1.55) end
    end
    for i=0,39 do rect(i*10,88,5,3,ink) end
    for i,s in ipairs(set) do
        local y=95+27*(i-1)
        label(i.."  "..s[1],13,y,bold)
        if s[3] then
            icon(s[2],208,y+10)
            label(">",241,y+2)
            icon(s[3],276,y+10)
        else label(s[4]=="turn" and "< >" or "A",238,y+3,mono,center) end
        label(intro and (daily and (hard and "FAST" or ({"OPEN","MOVE","CLOSE"})[i]) or i==3 and "QUICK" or "WAIT") or (times[i] and time(times[i]) or " -- "),387,y+3,mono,right)
    end
    rect(12,176,376,1)
    local info = intro and "B Play   UP Swap   A Jump" or "Splits"
    if daily then
        info = hard and "B Tour" or intro and "< Day >   B Board" or ((rank and "#"..rank.."   " or "").."B Board"..(full and "   UP Encore" or ""))
    end
    if full then info=info.."   > Pass" end
    label(info.."   DOWN Exit",200,182,mono,center)
    rect(12,205,129,27)
    label(intro and "Ⓐ Start" or "Ⓐ Again",76,207,bold,center,true)
    label(best and "BEST  "..time(best) or (daily and "3 STAGES" or "SOLO"),388,212,mono,right)
    gfx.popContext()
end
local function title()
    Music.stop()
    hard,limit=false,1350
    phase,done,tick,times,rank="title",0,0,{},nil
    if daily then
        date = game:today()
        for i=1,offset do date = Records.previousDay(date) end
        ranked = offset == 0 and Records.canRankSet(date)
        local top = Records.setBoard(date).rows[1]
        best = top and top.done==3 and top.tick or nil
        splits = top and top.splits
        local ids
        ids,routeIndex=Soundcheck.route(date)
        set=tour(ids)
        finale={"pendulum",ids[2],ids[3]=="pendulum" and "strings" or ids[3]}
    else
        set,best,splits=acts,Save.get("soundcheckPB"),Save.get("soundcheckSplits")
    end
    paint()
end

function Soundcheck.open(g)
    game,daily,offset,boardOpen,letter=g,g.session=="daily set",0,false,nil
    locked=pd.buttonIsPressed(pd.kButtonA)
    title()
end

local function band(n)
    game.band.members=n
    game.band.waitLeft=99999
    Music.play(n)
end
local function pair()
    local s=set[part]
    if daily then
        game.lesson=s[4]
        Live.stage(game)
        if game.lesson=="catch" then
            game.dropLesson.toss=({0.22,0.44,0.62})[routeIndex%3+1]
        end
        ranked=ranked and not game.assisted
        game.hud:setVisible(false)
        band(2+3*(part-1))
        unlockB=not pd.buttonIsPressed(pd.kButtonB)
        phase,age="play",0
        return
    end
    local inv=game.inventory
    inv.guns,inv.currentIdx={},1
    inv:addGun(s[2])
    inv:addGun(s[3])
    for _,entry in ipairs(inv.guns) do
        if entry.name~="BOOMERANG" then entry.infinite=true end
    end
    game.pin,game.pinAction,game.blockB=nil,nil,false
    game.selector,game.holdUp,game.previousGun,game.pendingGun,game.bufferB=nil,0,nil,nil,nil
    game:equipCurrentGun()
    game.helicopter.chilledLeft=0
    unlockB=not pd.buttonIsPressed(pd.kButtonB)
    age=0
    phase="play"
end
-- The Survival postcard detector owns hit validation. Only accept
-- the requested phrase once, then freeze the race clock for the fill.
function Soundcheck.played(id)
    if phase~="play" or id~=set[part][4] then return end
    done=part
    times[part]=tick
    local delta=splits and splits[part] and tick-splits[part]
    recap=delta and ((delta<0 and "-" or "+")..time(math.abs(delta)).." vs best") or time(tick).." split"
    phase,delay="break",25
    band(2+3*part)
end

local function start()
    part,done,tick,times,record,rank=1,0,0,{},false,nil
    ranked = daily and not hard and offset==0 and date==game:today() and Records.canRankSet(date)
    if daily then pair() return end
    game:newGame(318)
    game.player.hit=function() end
    game.practice,game.cratesEnabled,game.moved,game.fired=true,false,true,true
    game.hud:setVisible(false)
    local h=game.helicopter
    h:stopFlying()
    h.health,h.phase,h.facingLeft,h.gunTarget=50000,"hover",false,nil
    h:showPose("fly")
    h.gun:stopShooting()
    local px=game.player.position.x
    h:moveTo(px-h.width/2+40,33)
    h.pattern={update=function(o)
        local dx=part==1 and 48 or (part==2 and 80 or 35)
        px=px+clamp(game.player.position.x-px,-3,3)
        o:moveTo(px-h.width/2+40+dx*math.sin(age/36),33+9*math.sin(age/23))
    end}
    Music.stop()
    Music.setSong("tico tico")
    band(2)
    pair()
end
local function finish()
    if hard then
        if done==3 and not game.assisted and (not best or tick<best) then
            best,record,splits=tick,true,times
            local codas=Save.get("stageCodas") or {}
            codas["r"..routeIndex]=times
            Save.update({stageCodas=codas})
        end
    elseif daily then
        rank=nil
        if ranked and date==game:today() and not game.assisted then
            rank,record=Records.submitSet(date,times)
            local top=Records.setBoard(date).rows[1]
            if rank and top then
                splits,best=top.splits,top.done==3 and top.tick or nil
            else ranked=false end
        else ranked=false end
    elseif done==3 and not game.assisted and (not best or tick<best) then
        best,record=tick,true
        splits=times
        Save.update({soundcheckPB=best,soundcheckSplits=times})
    end
    phase="result"
    game.playing=false
    paint()
    gfx.setDrawOffset(0,0)
    card:draw(0,0)
end
local function overlay()
    local s,gun=set[part],game.inventory:getCurrentGun()
    gfx.pushContext()
    gfx.setDrawOffset(0,0)
    rect(0,0,400,21,ink)
    rect(0,21,400,1)
    rect(0,20,400*(limit-tick)/limit,2)
    label(part.."/3   "..s[1]:upper(),8,3)
    for i=1,11 do
        local x=201+8*(i-1)
        if i<=game.band.members then rect(x,6,6,8) else rect(x,10,6,1) end
    end
    label(time(limit-tick),392,3,mono,right)
    rect(0,215,400,25,ink)
    rect(0,215,400,1)
    local ice=(game.helicopter.chilledLeft or 0)>0
    local hint
    if phase=="break" then
        rect(0,215,400,25)
        label(s[1].."  +3",12,217,bold,left,true)
        label(recap,388,221,mono,right,true)
    else
        local second=gun.name==s[3]
        if not unlockB then hint="Release B for the next stage"
        elseif daily then hint=Live.hint(game)
        elseif part==3 then
            if second and game.inventory.guns[1].ammo>=2 then hint="UP   Retry the throw"
            elseif second then hint=ice and "Watch for the return" or "B   Chill before the return"
            else hint=gun.ammo<2 and "UP   Swap to Frost now" or "B   Throw, then tap UP" end
        elseif ice then
            hint=second and "B   Play "..s[3].." now!" or "UP   Swap to "..s[3]
        elseif second then hint="UP   Return to Frost"
        else hint="B   Chill, then wait for ice" end
        icon(gun.name,32,228)
        label(hint,64,221)
        if not game.gun:canFire() and not ice then label("...",391,221,mono,right) end
    end
    gfx.popContext()
end
function Soundcheck.blockFire()
    if not pd.buttonIsPressed(pd.kButtonB) then unlockB=true end
    return phase=="break" or not unlockB
end

local function board()
    local b=Records.setBoard(date)
    gfx.pushContext(card)
    gfx.clear(ink)
    rect(0,0,400,32)
    label("DAILY SET   /   S"..date.."-3",12,8,mono,left,true)
    label("LOCAL",388,8,mono,right,true)
    label("RANK       PLAYER      ACTS        LAST SPLIT",200,40,mono,center)
    local place=1
    for i,r in ipairs(b.rows) do
        local prev=b.rows[i-1]
        if prev and (prev.done~=r.done or prev.tick~=r.tick) then place=i end
        local y=60+25*(i-1)
        label("#"..place,26,y,bold)
        label(r.initials,117,y,bold)
        label(r.done.."/3",213,y,bold)
        label(r.done>0 and time(r.tick) or "--",374,y,bold,right)
    end
    if #b.rows==0 then label("No attempts yet",200,104,bold,center) end
    if letter then
        label(initials,200,182,bold,center)
        rect(180+(letter-1)*14,202,12,2)
        label("Arrows edit    A Save    B Cancel",200,214,mono,center)
    else
        if b.last then label("Last  #"..b.rank.."  "..b.last.initials.."   "..b.last.done.."/3",200,186,mono,center) end
        label((rank and "A Initials    " or "").."B Back",200,212,mono,center)
    end
    gfx.popContext()
end

function Soundcheck.help()
    local i=phase=="play" and part or math.min(3,done+1)
    return {hard and "20s / Solo coda" or daily and "45s / Daily Set" or "45s / Soundcheck",
        "B Play    UP Swap", "A Jump / Swim", "Band fills pause time",
        "1 "..set[1][1], "2 "..set[2][1], "3 "..set[3][1],
        "Now  "..set[i][1], "Down exit on result"}
end

function Soundcheck.state() return phase,part,age,done,tick end

function Soundcheck.update()
    local just=pd.buttonJustPressed
    local a,b=just(pd.kButtonA),just(pd.kButtonB)
    local dir=just(pd.kButtonLeft) and -1 or (just(pd.kButtonRight) and 1 or 0)
    local dy=just(pd.kButtonUp) and -1 or (just(pd.kButtonDown) and 1 or 0)
    if locked then
        if not pd.buttonIsPressed(pd.kButtonA) then locked=false end
        a=false
    end
    if phase=="title" or phase=="result" then
        gfx.setDrawOffset(0,0)
        if boardOpen then
            if letter then
                if a then Records.signSet(date,initials) letter=nil
                elseif b then letter=nil
                else
                    letter=(letter-1+dir)%3+1
                    initials=initials:sub(1,letter-1)..string.char(65+(initials:byte(letter)-65-dy)%26)..initials:sub(letter+1)
                end
            elseif b then boardOpen=false paint()
            elseif a and rank then letter,initials=1,Save.get("initials") or "YOU" end
            if boardOpen and (a or b or dy~=0 or dir~=0) then board() end
        elseif dy==1 then Live.exit(game) return
        elseif dir==1 and done==3 then
            local take={events={},mode=game.session,route=daily and ("S"..date.."-3"..(hard and "C" or "")) or "Soundcheck"}
            for i,act in ipairs(set) do
                local id=act[4]
                take.map=Director.LEVELS[(Live.wave(id)-1)//2+1]
                take.events[i]={id=id,map=take.map,tick=times[i]}
            end
            Live.open(game,"encore",nil,take)
            game.show.pass=true
            return
        elseif hard and b then title()
        elseif daily and not hard and dy==-1 and done==3 then
            hard,limit,set,rank=true,600,tour(finale),nil
            splits=(Save.get("stageCodas") or {})["r"..routeIndex]
            best=splits and splits[3]
            phase,done,tick,times="title",0,0,{}
            paint()
        elseif daily and not hard and dir~=0 then offset=clamp(offset-dir,0,6) title()
        elseif daily and not hard and b then boardOpen=true board()
        elseif a then start() end
        card:draw(0,0)
        return
    end
    if phase=="break" then
        delay-=1
        if delay==0 then
            if done==3 then finish() return end
            part+=1
            pair()
            if daily then return end
        end
    end
    if phase=="play" then age,tick=age+1,tick+1 end
    Game.worldFrame(game)
    if daily and phase=="play" then
        if Live.complete(game) then Soundcheck.played(game.lesson)
        elseif (game.lesson=="catch" and (game.dropLesson.landed or game.dropLesson.collected))
            or game.helicopter.exploded or age>=899 then
            pair()
        end
    end
    overlay()
    if tick>=limit and done<3 then finish() end
end
