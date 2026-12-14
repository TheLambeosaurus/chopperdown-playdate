-- Local records never depend on the network. A change to ranked rules
-- starts a new set of boards. Keep the old aggregate high as a legacy mark.
Records = {version = 6, limit = 5, days = 7}
-- Set only for a Catalog build with a provisioned daily board.
Records.catalogDailyID = nil

function Records.key(modifier, date)
    return date and ("d" .. date) or modifier
end

function Records.code(date)
    return ("D%d-R%d"):format(date, Records.version)
end

local function book()
    local saved = Save.get("records")
    if saved and saved.version == Records.version then return saved end
    return {version = Records.version, legacy = Save.get("bestScore") or 0, boards = {},
        previous = saved}
end

function Records.legacy()
    return book().legacy
end

function Records.read(key)
    return book().boards[key] or {count = 0, rows = {}}
end

function Records.rank(board, score)
    local rank, above = 1, nil
    for _, row in ipairs(board.rows) do
        if row.score <= score then break end
        rank, above = rank + 1, row.score
    end
    return rank, above and above - score
end

local function prune(boards)
    local dates = {}
    for key in pairs(boards) do
        if key:match("^d%d+$") then dates[#dates + 1] = key end
    end
    table.sort(dates)
    for i = 1, #dates - Records.days do boards[dates[i]] = nil end
end

-- Splits belong to one ruleset, loadout and seed. Keep the fastest
-- crossing of each milestone, even if the attempt ended early.
local function raceKey(seed, weapon, manifest)
    return tostring(seed) .. "/" .. weapon .. "/" .. table.concat(manifest or {}, ",")
end

function Records.ghost(key, seed, weapon, manifest)
    local races = Records.read(key).races or {}
    return races[raceKey(seed, weapon, manifest)]
end

function Records.split(g, name)
    local run = g.run
    if g.practice or run.splits[name] then return end
    local tick = RunClock.frame
    run.splits[name] = tick
    local before = g.ghost and g.ghost[name]
    if before then
        local delta = tick - before
        run.delta = ("%s  %+.2fs"):format(name, delta / 30)
        if not run.gain or delta < run.gain then run.gain, run.highlight = delta, run.delta end
        run.splitUntil = tick + 32
    end
end

function Records.submit(row, stats)
    local data = book()
    local key = Records.key(row.modifier, row.daily and row.date or nil)
    local board = data.boards[key] or {count = 0, rows = {}, first = row.score}
    data.boards[key] = board
    local rows = board.rows
    local prev = rows[1] and rows[1].score or 0
    board.count = board.count + 1
    row.id, row.initials, row.version = board.count, Save.get("initials") or "YOU", Records.version
    local rank, gap = Records.rank(board, row.score)
    local slot = rank
    while rows[slot] and rows[slot].score == row.score do slot = slot + 1 end
    table.insert(rows, slot, row)
    if #rows > Records.limit then table.remove(rows) end
    if row.seed and row.splits then
        board.races = board.races or {}
        local id = raceKey(row.seed, row.weapon, row.manifest)
        local race = board.races[id] or {}
        for name, tick in pairs(row.splits) do race[name] = math.min(tick, race[name] or tick) end
        board.races[id] = race
        local keep = {[id] = true}
        for _, entry in ipairs(rows) do
            if entry.seed then keep[raceKey(entry.seed, entry.weapon, entry.manifest)] = true end
        end
        for k in pairs(board.races) do if not keep[k] then board.races[k] = nil end end
    end
    board.last = row
    prune(data.boards)
    local save = {records = data, stats = stats}
    if row.daily then
        save.daily = {seed = row.date, best = rows[1].score}
    else
        save.bestScore = math.max(Save.get("bestScore") or 0, row.score)
    end
    Save.update(save)
    if slot > Records.limit then gap = rows[Records.limit].score - row.score end
    return {key = key, id = row.id, rank = rank, gap = gap, placed = slot <= Records.limit,
        best = rows[1].score, newBest = row.score > prev}
end

function Records.sign(key, id, initials)
    local data = book()
    local board = data.boards[key]
    if not board or board.last.id ~= id then return end
    board.last.initials = initials
    for _, row in ipairs(board.rows) do
        if row.id == id then row.initials = initials end
    end
    Save.update({records = data, initials = initials})
end

-- Callbacks carry their originating result. A late reply cannot modify
-- another run. Panic queues offline submissions and can return cached rows.
function Records.publish(result, today, refresh)
    local id = Records.catalogDailyID
    if not id or not result.daily or not result.record or result.score <= 0 then return end
    if result.date ~= today then result.online = "Closed for today" return end
    result.online = "Sending..."
    playdate.scoreboards.addScore(id, result.score, function(status, data)
        if not status or status.code ~= "OK" then
            result.online = "Offline"
        elseif data and data.rank then
            result.online = "Global #" .. data.rank
        else
            result.online = "Queued"
        end
        refresh(result)
    end)
end

function Records.fetch(result, refresh)
    if not Records.catalogDailyID or result.fetching then return end
    result.fetching = true
    playdate.scoreboards.getScores(Records.catalogDailyID, function(status, data)
        result.fetching = false
        if status and status.code == "OK" and data then
            result.globalRows = data.scores or {}
        else
            result.globalRows = nil
        end
        refresh(result)
    end)
end

-- Daily Set is independent of score attack. A failed final phrase costs
-- no time on the board. Equal completions and equal last splits share rank.
function Records.setBoard(date)
    return (Save.get("stageSets") or {})["s"..date] or {rows={}, count=0}
end

local function ahead(a,b)
    if a.done ~= b.done then return a.done > b.done end
    return a.tick < b.tick
end

function Records.canRankSet(date)
    local newer = 0
    for key in pairs(Save.get("stageSets") or {}) do
        if key > "s"..date then newer = newer + 1 end
    end
    return newer < Records.days
end

function Records.submitSet(date, times)
    if not Records.canRankSet(date) then return nil, false end
    local data = Save.get("stageSets") or {}
    local board = Records.setBoard(date)
    local rows = board.rows
    board.count = board.count + 1
    local row = {done=#times,tick=times[#times] or 0,splits=times,initials=Save.get("initials") or "YOU",id=board.count}
    local rank,slot = 1,1
    for _,r in ipairs(rows) do
        if ahead(r,row) then rank = rank + 1 end
        if not ahead(row,r) then slot = slot + 1 end
    end
    table.insert(rows,slot,row)
    if #rows > Records.limit then table.remove(rows) end
    board.last, board.rank = row, rank
    data["s"..date] = board
    local keys = {}
    for k in pairs(data) do keys[#keys+1] = k end
    table.sort(keys)
    for i=1,#keys-Records.days do data[keys[i]]=nil end
    Save.update({stageSets=data})
    return rank,slot == 1
end

function Records.signSet(date,name)
    local data = Save.get("stageSets")
    local b = data and data["s"..date]
    if not b or not b.last then return end
    b.last.initials = name
    for _,r in ipairs(b.rows) do if r.id == b.last.id then r.initials = name end end
    Save.update({stageSets=data,initials=name})
end

function Records.previousDay(date)
    local y,m,d = date//10000,date//100%100,date%100
    if d > 1 then return date-1 end
    m=m-1
    if m == 0 then m,y=12,y-1 end
    local leap = y%4==0 and (y%100~=0 or y%400==0)
    return y*10000+m*100+({31,leap and 29 or 28,31,30,31,30,31,31,30,31,30,31})[m]
end
