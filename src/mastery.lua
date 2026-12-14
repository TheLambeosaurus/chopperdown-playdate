-- Postcards are cosmetic. Keep this run's discoveries separate from saved
-- stats until the same transaction as a ranked score.
Mastery = {list = {}, byId = {}}
local function add(id, title, tip, map, partner)
    local item = {id=id, title=title, tip=tip, map=map, partner=partner}
    table.insert(Mastery.list, item)
    Mastery.byId[id] = item
end
add("returnIce", "Return duet", "Chill before the boomerang returns", "jungle", "snow")
add("relay", "Storm relay", "Strike a chilled target with Storm", "snow", "sky")
add("firestorm", "Firestorm", "Call lightning on a burning target", "embers", "sky")
add("jugStorm", "Bottled lightning", "Strike a target burning in a pool", "swamp", "sky")
add("coldMoon", "Cold landing", "Pull to stripe, chill, pull again", "snow", "moon")
add("BOOMERANG", "Crosswind", "Hit a new target on the return", "jungle", "jungle")
add("FROST", "Shatter", "Chill, then land a different hit", "snow")
add("TORPEDO", "Hook turn", "Curve into a tracked boat", "reef")
add("FLAMER", "Ember curl", "Catch a target in an updraft", "embers")
add("MORTAR", "Jug solo", "Pop a fat gas bubble in fire", "swamp")
add("STORM", "Triple spark", "Link three targets with one bolt", "sky")
add("TRACTOR", "Moon landing", "Steer a drop onto the striped X", "moon")
add("MACHINE_GUN", "Redline", "Ride the last heat bar for 6 ticks")
add("UZI", "Backbeat", "Connect with both barrels in a row")
add("SHOTGUN", "Starburst", "Land most pellets on one target")
add("GRENADE", "Bank shot", "Finish a target after a bounce")
add("RPG", "Double bass", "Catch two enemies in one blast")
add("RAIL", "Through line", "Pierce two targets in one line")
add("SPEAR", "High note", "Hook at the top of a jump")
add("ABOMB", "Band break", "Set off a full band finale")
add("jeep", "Switchback", "Reverse under an attacking craft")
add("bail", "Flag drop", "Bail out onto a gold crate")

add("backbeat", "Backbeat reply", "Both Uzis, then starter on same target", "jungle", "jungle")
add("bell", "Glass bell", "Chill a craft, then hit it with Rail", "snow", "moon")
add("skate", "Skate and catch", "Reverse on ice as return hits a new foe", "snow", "jungle")
add("wake", "Wake chorus", "Curve into a boat, swim the 3 rings", "reef", "reef")
add("steam", "Steam lift", "Chill, flame in vent, A for steam", "embers", "snow")
add("skip", "Jug skip", "Return through fire into a fat bubble", "swamp", "jungle")
add("lunar", "Lunar cadence", "Tractor a craft onto the center notch", "moon", "moon")

add("rimshot", "Rimshot", "Both Uzis, then Starburst on the mark", "jungle", "embers")
add("strings", "String section", "Rail through the returning diamond", "jungle", "moon")
add("floe", "Ice floe", "Chill, curve into boat, A in ice ring", "reef", "snow")
add("pendulum", "Pendulum", "Hook, jump, steer at the return apex", "sky", "jungle")

add("pickupLine", "Pickup line", "Mark with Uzis, tow on the return", "jungle", "sky")
add("skipBeat", "Skip beat", "Bank, spread into ripple, A to spring", "snow", "embers")
add("liveWire", "Live wire", "Hook, Storm on knot, then reverse", "sky", "reef")
add("moonBounce", "Moon bounce", "Release at stripe, RPG, A in crater", "moon", "swamp")

function Mastery.replyReady(g)
    local t = g.replyTarget
    return t ~= nil and RunClock.frame <= g.replyUntil and not t.exploded and t.phase ~= "crash"
        and (t.health or 1) > 0 and not g.player.vehicle
end

function Mastery.band(map)
    return Levels[map].band or "legends"
end

-- A postcard chooses the same musician in the cave, album and jukebox.
function Mastery.part(id)
    local i=1
    if id~="backbeat" then
        for j=1,#id do i=(i+id:byte(j))%11+1 end
    end
    return i
end

function Mastery.artist(item,card)
    local map=item.map or (card and card.map) or "jungle"
    local band=Mastery.band(map)
    return Bands.get(band).members[Mastery.part(item.id)],band
end

function Mastery.request()
    local pin=Save.get("request")
    if pin then return Mastery.byId[pin] end
end

function Mastery.pin(item,card)
    local _,band=Mastery.artist(item,card)
    if Bands.count(band)<11 then return end
    if Save.get("request")==item.id then Save.set("request",false)
    else Save.set("request",item.id) end
end

function Mastery.solos(stats,key)
    local list={}
    if Bands.count(key)<11 then return list end
    for _,item in ipairs(Mastery.list) do
        local card=(stats.postcards or {})[item.id]
        if card and card.stamps==3 then
            local _,band=Mastery.artist(item,card)
            if key==band then list[#list+1]=item end
        end
    end
    return list
end

function Mastery.count(stats)
    local n = 0
    for _, item in ipairs(Mastery.list) do
        if stats.postcards and stats.postcards[item.id] then n += 1 end
    end
    return n
end

-- Sample world positions, independently of whichever target wins auto-aim.
function Mastery.track(t, x, y)
    if t.sampleX and (math.abs(x-t.sampleX)+math.abs(y-t.sampleY)) > 0.05 then
        t.movedAt = RunClock.frame
    end
    t.sampleX, t.sampleY = x, y
end

function Mastery.moving(t)
    return t and (t.movedAt or -100) >= RunClock.frame-15
end

-- Damage can arrive from a later sprite in the same update.
function Mastery.finishTick(run)
    if not run.cleanPending then return end
    for id, tick in pairs(run.cleanPending) do
        if tick - (run.lastHurt or 0) >= 90 then
            run.cards[id].stamps = 3
            run.firstCard = run.firstCard or id
        end
    end
    run.cleanPending = nil
end

function Mastery.earn(id, timing, target)
    local g = Debug.game
    if not g or not g.playing or not g.run then return end
    local run, item = g.run, Mastery.byId[id]
    if g.timed then Soundcheck.played(id) end
    run.cards = run.cards or {}
    local fresh = not run.cards[id]
    -- One stamp per card per ranked run. Never promote a held input
    -- three times, and never erase a saved performance on a slower repeat.
    local prior = g.priorCards and g.priorCards[id]
    local old = prior and (prior.stamps or 1) or 0
    local current = run.cards[id] or prior
    if not fresh and not item.partner and not timing and current.stamps > old
        and RunClock.frame < (run.replyUntil or 0) then return end
    local moving = target == nil and g.targetMoving or Mastery.moving(target)
    if target and target.chillMotion and target.chillMotion >= RunClock.frame
        and (id=="FROST" or id=="bell" or id=="returnIce" or id=="relay" or id=="coldMoon") then
        moving = true
    end
    if id == "jeep" or id == "bail" or id == "wake" or id == "MACHINE_GUN"
        or id == "MORTAR" or id == "skip" or id == "ABOMB" or id == "skate" or id == "steam" or id == "pendulum" or id == "floe" or id == "strings"
        or id == "skipBeat" or id == "liveWire" or id == "moonBounce" or id == "pickupLine" then
        moving = Mastery.moving(g.player)
    end
    local count = current and (current.stamps or 1) or 0
    if count == 2 and old == 2 and RunClock.frame - (run.lastHurt or 0) >= 90 then
        run.cleanPending = run.cleanPending or {}
        run.cleanPending[id] = RunClock.frame
    end
    local advance = count == old and (old == 0 or old == 1 and moving)
    local take = current and current.timing
    if timing and (not take or timing[3] < take[3]) then take = timing end
    local record = {map = item.map or (current and current.map) or g.levelName, timing = take, stamps = advance and old + 1 or count}
    if item.partner then
        run.lastPhrase = item.title
        Encore.capture(g,id)
        Records.split(g, "Duet")
        if run.duetTick ~= RunClock.frame then
            run.duets = (run.duets or 0) + 1
            run.duetTick = RunClock.frame
        end
    end
    run.cards[id] = record
    if timing then run.lastDuet = record end
    if advance then
        if not run.firstCard or item.partner and not Mastery.byId[run.firstCard].partner then
            run.firstCard = id
        end
    end
    if g.training then return end
    local frame = RunClock.frame
    if not fresh and frame < (run.replyUntil or 0) then return end
    if frame < (run.duetUntil or 0) and not item.partner and id ~= "ABOMB" then return end
    -- A shatter and a duet can land on the very same tick. Record both,
    -- but let the duet play the response, once all sprites have updated.
    local highlight = id=="returnIce" or id=="skate" or id=="lunar" or id=="steam" or id=="skip"
    local priority = id=="ABOMB" and 4 or (highlight and 3 or (item.partner and 2 or 1))
    if priority > (run.priority or 0) then run.pending, run.priority = id, priority end
end

function Mastery.flush(g)
    local run = g.run
    if not run then return end
    Mastery.finishTick(run)
    if not g.playing or not run.pending then return end
    local id = run.pending
    local record, item = run.cards[id], Mastery.byId[id]
    run.pending, run.priority = nil, nil
    run.replyUntil = RunClock.frame + 90
    if item.partner then
        run.duetUntil = RunClock.frame + 36
        local previous = g.previousGun
        if previous and not g:pinnedIndex() and g.inventory:findGun(previous) and not g.player.vehicle then
            g.recall = {name=previous, untilTick=RunClock.frame+75}
            g.quickLeft = 0
        end
        BeatMark(g.player.x,g.player.y-30,"double",12)
    end
    Music.reply(record.map, item.partner, id, record.timing)
    if g.band and not g.session then g.band:respond(id) end
    if g.guide and (not g.session or g.session=="remix") then
        g.guide:notice(item.title:upper() .. (g.practice and "" or "  " .. record.stamps .. "/3"), 45)
        g.guide.skill = true
    end
end

function Mastery.merge(stats, run)
    if run.recording then stats.encore = run.recording end
    if not run.cards then return end
    stats.postcards = table.shallowcopy(stats.postcards or {})
    for id, record in pairs(run.cards) do stats.postcards[id] = record end
end
