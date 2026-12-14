-- Only three events survive a run. No button log, RNG calls or audio files.
Encore = {}
local gfx = playdate.graphics
local moves = {
    turn={title="Turnaround",tip="Build speed, then reverse on foot"},
    catch={title="Air catch",tip="Jump into the descending crate"},
    down={title="First down",tip="Bring down the scout with B"},
    swim={title="Reef swim",tip="Stroke with A through both buoys"}
}
function Encore.item(id) return moves[id] or Mastery.byId[id] end

function Encore.capture(g,id)
    if not g or not g.playing or g.practice then return end
    local take = g.run.recording or {events={}}
    local events = take.events
    local replace
    for i,event in ipairs(events) do
        if event.id==id then
            if moves[id] then return end
            table.remove(events,i)
            break
        end
        if event.id=="down" then replace=i
        elseif not moves[event.id] and not replace then replace=i end
    end
    if #events==3 then
        if id=="down" then return end
        -- Reserve a place for a turn and a catch. Fill unused places
        -- with different duets and keep the most recent answer.
        table.remove(events,replace)
    end
    take.map = g.levelName
    events[#events+1]={id=id,tick=RunClock.frame,map=g.levelName}
    g.run.recording = take
end

local demo={map="jungle",demo=true,events={
    {id="turn",tick=10,map="jungle"},{id="catch",tick=45,map="jungle"},{id="backbeat",tick=96,map="jungle"}}}
local function favorites()
    -- Older saves used the band as the key. Preserve the actual map.
    local byMap={}
    for _,take in pairs(Save.get("encoreFavorites") or {}) do byMap[take.map]=take end
    return byMap
end

function Encore.library()
    local list={(Save.get("stats") or {}).encore or demo}
    local saved=favorites()
    for _,map in ipairs(Director.LEVELS) do
        if saved[map] then list[#list+1]=saved[map] end
    end
    return list
end

function Encore.key(take)
    local key="R"..Records.version..(take.route or "")
    for _,e in ipairs(take.events) do key=key.."/"..e.map.."/"..e.id.."/"..e.tick end
    return key
end

function Encore.save(take,confirm)
    if take.demo or take.route then return end
    local saved=favorites()
    local old=saved[take.map]
    if old and Encore.key(old)~=Encore.key(take) and not confirm then
        local last=old.events[#old.events]
        return ("UP Replace %s / %s %.1fs?"):format(old.map,Encore.item(last.id).title,last.tick/30)
    end
    saved[take.map]=take
    Save.update({encoreFavorites=saved})
end

-- Relative gaps survive quantization. Reserve one slot for each later
-- event, compressing long rests to half a bar.
function Encore.pattern(take)
    local slots={1}
    for i=2,#take.events do
        local gap=take.events[i].tick-take.events[i-1].tick
        local steps=gap<36 and 1 or gap<48 and 2 or gap<90 and 3 or 4
        slots[i]=math.min(8,slots[i-1]+steps)
    end
    return slots
end

-- Quantize the original timing inside each phrase. The second bar
-- answers in the partner's voice. Drawing and audio use the same clock.
local playing, notes, tick
function Encore.stop() playing=nil end
function Encore.listen(take)
    playing,notes,tick=take,{},0
    if not take then return end
    local slots=Encore.pattern(take)
    for i,e in ipairs(take.events) do
        local beat=slots[i]
        notes[beat],notes[beat+8]=e,e
    end
end

function Encore.draw(screen)
    if not playing then return end
    local wide=screen.page=="encores"
    if not wide and screen.page~="result" then Encore.stop() return end
    local step=tick//6+1
    if tick<96 and tick%6==0 then
        local e=notes[step]
        if step%4==1 then Music.accent(1) end
        if e then Music.encoreNote(e,step>8,(step-1)%8+1) end
    end
    local x,y,w=wide and 16 or 14,wide and 144 or 96,wide and 23 or 8
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(x-2,y-5,16*w+4,11)
    gfx.setColor(gfx.kColorWhite)
    for i=1,16 do
        local e=notes[i]
        local h=e and 6 or 1
        local top=y-h//2
        if e and e.id=="catch" then top=top-2 elseif e and e.id=="turn" then top=top+2 end
        if step==i then gfx.drawRect(x-1,y-5,w,11) end
        gfx.fillRect(x+1,top,w-4,h)
        x=x+w
    end
    tick=math.min(96,tick+1)
end
