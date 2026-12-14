-- One conductor per performance. Arena changes can reset RunClock and
-- world sprites without losing the recording, beat or total elapsed time.
Stage = {}
local pd,gfx=playdate,playdate.graphics
local just=pd.buttonJustPressed
local white,black=gfx.kColorWhite,gfx.kColorBlack
local bold=gfx.font.new("fonts/Roobert-11-Bold")
local large=gfx.font.new("fonts/Roobert-24-Medium")
local waves={jungle=1,snow=4,reef=6,embers=8,swamp=9,sky=12,moon=14}
local function line(str,y,font,x)
    gfx.setFont(font or Hud.FONT)
    gfx.drawTextAligned(str,x or 200,y,kTextAlignment.center)
end
local function signed(n)
    if not n then return "MISS" end
    return n==0 and "SYNC" or ("%+d"):format(n)
end
local function direction(a,b)
    return just(a) and -1 or just(b) and 1 or 0
end

function Stage.open(g)
    g.show={slots=Encore.pattern(g.take),clock=0,seat=1,source=g.take}
    Encore.listen(g.take)
end

local function home(g)
    if g.returnAlbum then
        g.gameOverScreen.replace=nil
        Live.exit(g)
    elseif g.take.route then Live.switch(g,g.take.mode)
    else
        Live.open(g,"encore")
        g.livePhase="library"
        g.show.takes,g.show.index=Encore.library(),1
    end
end

-- The common turn/catch/reply sequence shares a target and the actual
-- player. Gear changes happen at contact, even if the catch was missed.
local function cue(g,link)
    local s=g.show
    local event=g.take.events[g.leg]
    local id=event.id
    local simple=id=="turn" or id=="catch" or id=="backbeat" or id=="down"
    local wave=simple and waves[event.map] or nil
    local chain=link and wave and g.levelName==event.map and
        ((g.lesson=="turn" and id=="catch") or (g.lesson=="catch" and id=="backbeat"))
    g.lesson,g.stageWave=id,wave or nil
    if chain then
        if id=="catch" then
            local x=g.player.x
            local dir=x>WORLD_MAX_X-200 and -1 or 1
            g.dropLesson=Crate(x+dir*45,"UZI")
            g.dropLesson.drop,g.dropLesson.toss={},dir*0.35
        else
            Live.equip(g,"UZI","MACHINE_GUN")
            g.inventory:getCurrentGun().infinite=true
            g.replyTarget=nil
        end
    else
        Live.stage(g)
        g.hud:setVisible(false)
    end
    if id=="catch" then
        -- Put the descending box in reach on the next answering bar.
        local beat=(s.slots[g.leg]-1)*6
        local reach=96+(beat-s.beat)%48
        local c=g.dropLesson
        c.fallTimer:remove()
        c.fallTimer=pd.frameTimer.new(math.floor(reach*1.74),-50,DISPLAY_HEIGHT,pd.easingFunctions.inSine)
    end
    s.assisted=s.assisted or g.assisted
    s.age,s.tail,s.lock=0,nil,pd.buttonIsPressed(pd.kButtonB)
    g.guide:notice(Live.hint(g),10)
end

local function start(g)
    local s=g.show
    Encore.stop()
    g.leg,g.cleared=1,false
    s.running,s.clock,s.retry,s.message=true,0,0,nil
    s.beat=-12
    s.row={hits=0,errors={},sync=0}
    Music.setSong("tico tico")
    cue(g,false)
    Music.play(11)
end

-- Compare only cues both players cleared. Missing different moves cannot
-- confer a timing advantage. Zero is a valid on-beat error.
function Stage.compare(a,b)
    local x,y=0,0
    for i,e in ipairs(a.errors) do
        local other=b.errors[i]
        if e and other then x,y=x+math.abs(e),y+math.abs(other) end
    end
    local d=a.hits-b.hits
    if d==0 then d=y-x end
    return d==0 and "Draw" or (d>0 and a.name or b.name).." wins",x,y
end

local function saveMatch(g)
    local s=g.show
    if s.assisted then return end
    local matches=Save.get("stageMatches") or {}
    local key=Encore.key(g.take)
    for i,m in ipairs(matches) do
        if m.key==key then table.remove(matches,i) break end
    end
    table.insert(matches,1,{key=key,take=g.take,first=s.first,second=s.row})
    matches[25]=nil
    Save.update({stageMatches=matches})
end

local function sign(g)
    local s=g.show
    s.row.name=s.name
    if s.seat==1 then
        s.first,s.seat,g.livePhase=s.row,2,"handoff"
        Encore.listen(g.take)
    else
        saveMatch(g)
        g.livePhase="match"
    end
end

local function finish(g)
    local s=g.show
    g.playing,g.cleared,s.running=false,s.row.hits==#g.take.events,false
    Music.stop()
    g.livePhase=s.pass and "sign" or "result"
    s.name,s.letter=s.seat==1 and (Save.get("initials") or "YOU") or "PAL",1
    g.waitA=pd.buttonIsPressed(pd.kButtonA)
end

local function overlay(g)
    local s=g.show
    gfx.pushContext()
    gfx.setDrawOffset(0,0)
    gfx.setColor(black)
    gfx.fillRect(0,0,400,23)
    gfx.setColor(white)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.setFont(Hud.FONT)
    gfx.drawText(g.leg.."/"..#s.slots.." "..Encore.item(g.lesson).title,6,3)
    gfx.drawTextAligned(("%.1fs"):format(s.clock/30),393,3,kTextAlignment.right)
    local x=173
    for i=1,8 do gfx.fillRect(x+(i-1)*21,11,14,1) end
    for i,slot in ipairs(s.slots) do
        local left=x+(slot-1)*21
        if i==g.leg then gfx.fillRoundRect(left,6,14,10,3)
        else gfx.drawRoundRect(left,8,14,6,2) end
    end
    local pos=x+(s.beat%48)*21/6+7
    gfx.fillTriangle(pos-3,1,pos+3,1,pos,5)
    gfx.drawLine(pos,16,pos,20)
    gfx.fillRect(0,22,400*math.max(0,300-s.age)/300,1)
    gfx.popContext()
end

local function perform(g)
    local s=g.show
    if not s.pass then
        local reset=pd.buttonIsPressed(pd.kButtonDown) and pd.buttonIsPressed(pd.kButtonB)
        s.retry=reset and s.retry+1 or 0
        if not reset then s.retryLocked=false end
        if s.retry==12 and not s.retryLocked then start(g) s.retryLocked=true return end
    end
    if not pd.buttonIsPressed(pd.kButtonB) then s.lock=false end
    if s.lock then g.blockB=true end
    s.beat=s.beat+1
    local beat=s.beat%48
    if beat%12==0 then Music.accent(1) end
    for i,slot in ipairs(s.slots) do
        if beat==(slot-1)*6 then Music.encoreNote(g.take.events[i],false,slot) end
    end
    if not s.tail then
        s.clock,s.age=s.clock+1,s.age+1
        if s.age%6==1 then
            g.guide:notice(s.lock and "Release B" or Live.hint(g),8)
        end
    end
    Game.worldFrame(g)
    overlay(g)
    s.assisted=s.assisted or g.assisted
    if s.tail then
        s.tail=s.tail-1
        if s.tail==0 then
            if g.leg==#s.slots then finish(g)
            else
                g.leg=g.leg+1
                cue(g,false)
            end
        end
        return
    end
    local hit=Live.complete(g)
    local missed=(g.lesson=="catch" or g.lesson=="pickupLine") and (g.dropLesson.landed or g.dropLesson.collected)
        or g.helicopter.exploded and not g.player.springPad
    if not hit and not missed and s.age<300 then return end
    local i,row=g.leg,s.row
    local error=(s.beat-6*(s.slots[i]-1)+24)%48-24
    row.errors[i]=hit and error or false
    if hit then
        row.hits=row.hits+1
        if math.abs(error)<=3 then
            row.sync=row.sync+1
            Music.encoreNote(g.take.events[i],true,s.slots[i])
            BeatMark(g.player.x,g.player.y-24,"double",12)
        end
    end
    local id=g.lesson
    if i<#s.slots and (id=="turn" or id=="catch" or id=="down" or id=="swim") then
        g.leg=i+1
        cue(g,true)
    else
        if hit and id=="rimshot" then Live.rimshotDrop(g.player) end
        g.guide:notice(hit and (math.abs(error)<=3 and "In sync!" or "Played!") or "Miss",26)
        s.tail=hit and 24 or 10
    end
end

local function extremes(row)
    local best,worst
    for i,e in ipairs(row.errors) do
        if e and (not best or math.abs(e)<math.abs(row.errors[best])) then best=i end
        if not worst or not e or row.errors[worst] and math.abs(e)>math.abs(row.errors[worst]) then worst=i end
    end
    return "Best "..(best and ("#"..best.." "..signed(row.errors[best])) or "--").."   Widest #"..worst.." "..signed(row.errors[worst])
end

local function panel(g)
    local s,phase=g.show,g.livePhase
    local intro=phase=="title" or phase=="library" or phase=="handoff"
    local signing=phase=="sign"
    local history=phase=="history"
    local match=phase=="match" or history
    gfx.setDrawOffset(0,0)
    gfx.clear(black)
    gfx.setColor(white)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    local banner=history and ("MATCHES  < "..s.index.." / "..#s.matches.." >") or s.pass and "PASS THE PLAYDATE" or phase=="library" and ("TAKES   < "..s.index.." / "..#s.takes.." >") or "MY ENCORE"
    line(banner.."    /    "..g.take.map:upper().."    /    LOCAL",7)
    gfx.drawLine(12,29,388,29)
    local action=s.pass and "Ⓐ Play     Ⓑ Back     DOWN Exit" or "Ⓐ Play     Ⓑ Library     DOWN Exit"
    if intro then
        local hand=phase=="handoff"
        line(hand and "Player two" or s.pass and "Player one" or "Play the call",33,large)
        for i,e in ipairs(g.take.events) do line(i.."     "..Encore.item(e.id).title,54+21*i,bold) end
        Encore.draw({page="encores"})
        line(phase=="library" and (s.index==1 and "Latest" or "Map favorite") or hand and "Same moves. Listen, then answer." or s.pass and "Most moves wins. Timing breaks ties." or "UP  Free drills    RIGHT  Pass & play",157)
        if phase=="library" then
            line("LEFT / RIGHT Browse     A Choose",177)
            action="Ⓐ Choose     Ⓑ Exit"
        else
            local historyHint=(Save.get("stageMatches") or {})[1] and "LEFT Matches   /   Hit the beat" or "Hit the marked beat for harmony"
            line(s.pass and "LEFT Solo   /   A Start" or historyHint,177)
        end
        if g.take.route then action="Ⓐ Play     Ⓑ Set     DOWN Exit" end
    elseif match then
        local verdict,x,y=Stage.compare(s.first,s.row)
        line(verdict,30,large)
        for i,row in ipairs({s.first,s.row}) do
            line(row.name.."     "..row.hits.." played     "..(i==1 and x or y).." ticks",73+(i-1)*49,bold)
            line(extremes(row),95+(i-1)*49)
        end
        local caption=s.assisted and "Practice only" or "Saved locally  /  Matched beats only"
        if history then
            local names={}
            for i,event in ipairs(g.take.events) do names[i]=Encore.item(event.id).title end
            caption=table.concat(names," / ")
            if Hud.FONT:getTextWidth(caption)>376 then caption=names[1].." to "..names[#names] end
        end
        line(caption,178)
        action="Ⓐ Rematch     Ⓑ Back     DOWN Exit"
    else
        local row=s.row
        line(row.hits.."/"..#s.slots.." played     "..("%.2fs"):format(s.clock/30).."     "..row.sync.." in sync",36,bold)
        for i,e in ipairs(g.take.events) do
            line(Encore.item(e.id).title,40+i*22,nil,138)
            line(signed(row.errors[i]),40+i*22,bold,319)
        end
        if signing then
            line("Player "..s.seat.."     "..s.name:sub(1,s.letter-1).."["..s.name:sub(s.letter,s.letter).."]"..s.name:sub(s.letter+1),139,bold)
            line("LEFT / RIGHT  Letter     UP / DOWN  Edit",171)
            action="Ⓐ Sign     Ⓑ Leave match"
        else
            line(extremes(row),133)
            line(s.message or (g.take.demo and "RIGHT  Pass the Playdate" or "UP Favorite    RIGHT Pass & play"),164)
            action="Ⓐ Replay     Ⓑ Library     DOWN Exit"
        end
    end
    gfx.fillRoundRect(10,200,380,32,5)
    gfx.setImageDrawMode(gfx.kDrawModeFillBlack)
    line(action,205,bold)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
end

local function history(g,dir)
    local s=g.show
    local matches=Save.get("stageMatches") or {}
    if #matches==0 then return end
    s.matches=matches
    s.index=((s.index or 1)-1+dir)%#matches+1
    local m=matches[s.index]
    g.take,g.livePhase=m.take,"history"
    s.first,s.row,s.pass,s.slots=m.first,m.second,true,Encore.pattern(m.take)
    Encore.stop()
end

function Stage.update(g)
    local s,phase=g.show,g.livePhase
    if phase=="play" then perform(g) return end
    local x,y=direction(pd.kButtonLeft,pd.kButtonRight),direction(pd.kButtonUp,pd.kButtonDown)
    if not pd.buttonIsPressed(pd.kButtonA) then g.waitA=false end
    local a=just(pd.kButtonA) and not g.waitA
    if just(pd.kButtonB) then
        if phase=="library" then Live.exit(g)
        elseif phase=="history" then Live.open(g,"encore",nil,s.source)
        else home(g) end
        return
    end
    if phase=="sign" then
        if a then sign(g)
        else
            local i=(s.letter-1+x)%3+1
            s.letter=i
            s.name=s.name:sub(1,i-1)..string.char(65+(s.name:byte(i)-65-y)%26)..s.name:sub(i+1)
        end
    elseif y==1 then Live.exit(g) return
    elseif phase=="history" and x~=0 then history(g,x)
    elseif phase=="title" and not s.pass and x==-1 then history(g,0)
    elseif phase=="library" and x~=0 then
        s.index=(s.index-1+x)%#s.takes+1
        g.take=s.takes[s.index]
        s.slots=Encore.pattern(g.take)
        Encore.listen(g.take)
    elseif phase=="library" and a then Live.open(g,"encore",nil,g.take) return
    elseif a then
        if phase~="handoff" then s.seat,s.first,s.assisted=1,nil,false end
        start(g)
        return
    elseif x==1 then
        s.pass,s.seat,g.livePhase=true,1,"title"
        Encore.listen(g.take)
    elseif x==-1 and s.pass then
        s.pass,s.seat,g.livePhase=false,1,"title"
    elseif y==-1 and phase=="title" and not s.pass then
        Encore.stop()
        g.show,g.free,g.stageWave=nil,true,nil
        g.leg,g.lesson=1,g.take.events[1].id
        return
    elseif y==-1 and phase=="result" and not g.take.demo then
        s.message=Encore.save(g.take,s.message) or ("Saved for "..g.take.map)
    end
    panel(g)
end
