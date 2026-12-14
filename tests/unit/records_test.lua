---@diagnostic disable-next-line: undefined-global
package.path = "tests/unit/?.lua;" .. package.path
---@diagnostic disable-next-line: undefined-global
local T = require("support")
T.datastore = {bestScore = 9000, records = {version=2,boards={standard={count=42}}}}
T.load("save.lua")
T.load("records.lua")

local function run(score, modifier, date)
    return Records.submit{score = score, modifier = modifier or "standard", date = date, daily = date ~= nil,
        wave = 1, kills = 2, weapon = "UZI"}
end

T.eq(run(10).rank, 1, "first entry")
T.eq(Save.get("records").previous.boards.standard.count, 42, "R2 scores archived")
T.eq(Records.legacy(), 9000, "old high preserved separately")
T.eq(run(20).newBest, true, "new record")
T.eq(run(20).newBest, false, "tie")
T.eq(run(20).rank, 1, "same rank for ties")
T.eq(run(15).rank, 4, "competition rank after ties")
local last = run(8)
T.eq(last.gap, 2, "gap to cutoff")
T.eq(last.placed, false, "outside top five")
T.eq(#Records.read("standard").rows, 5, "capped")
T.eq(Records.read("standard").last.score, 8, "last shown even if outside")
local tied = run(10)
T.eq(tied.gap, 0, "first in wins the last slot at a tie")
T.eq(tied.placed, false, "sixth score stays below the top five")
T.eq(tied.rank, 5, "still tied for fifth")
T.eq(run(5,"glass").newBest, true, "different board")
T.eq(run(10,nil,20261214).rank, 1, "daily separate")
run(11,nil,20261214)
T.eq(Records.read("d20261214").first, 10, "first attempt")
Records.sign("d20261214", 2, "ABC")
T.load("save.lua")
T.eq(Records.read("d20261214").rows[1].initials, "ABC", "signature survives reload")
for day = 15, 22 do run(day,nil,20261200+day) end
T.eq(Records.read("d20261214").count, 0, "old days trimmed")
T.eq(Records.read("d20261216").count, 1, "seventh retained")
T.eq(Records.read("standard").count, 7, "normal retained")
T.eq(Records.code(20261214), "D20261214-R6", "challenge code")
local publish = {score = 100, daily = true, date = 20261214, record = last}
local refreshes = 0
local function refresh() refreshes = refreshes + 1 end
Records.publish(publish, 20261214, refresh)
T.eq(publish.online, nil, "no submission in sideloads")
Records.catalogDailyID = "test"
Records.publish(publish, 20261215, refresh)
T.eq(publish.online, "Closed for today", "reject stale results")
local mock = {addScore = function(_,_,reply) reply({code="OK"}, {}) end,
    getScores = function(_, reply) reply({code="OK"}, {scores={{rank=1,player="AVA",value=42}}}) end}
playdate.scoreboards = mock
Records.publish(publish, 20261214, refresh)
T.eq(publish.online, "Queued", "queued offline result")
Records.fetch(publish, refresh)
T.eq(publish.globalRows[1].value, 42, "reads scores")
T.eq(refreshes, 2, "only valid requests refresh")
T.eq(Records.previousDay(20270101),20261231,"year boundary")
T.eq(Records.previousDay(20240301),20240229,"leap day")
T.eq(Records.previousDay(21000301),21000228,"century boundary")
local date=20261210
T.eq(Records.submitSet(date,{}),1,"idle attempt")
T.eq(Records.submitSet(date,{70}),1,"one beats zero")
T.eq(Records.submitSet(date,{80,105}),1,"two beats one")
T.eq(Records.submitSet(date,{74,105}),1,"tied split")
T.eq(Records.submitSet(date,{75,106}),3,"rank after tie")
T.eq(Records.submitSet(date,{87,110,149}),1,"all three")
T.eq(Records.submitSet(date,{51,107,150}),2,"uses last split")
T.eq(#Records.setBoard(date).rows,5,"five local times")
T.eq(Records.setBoard(date).rows[1].tick,149,"best time")
Records.signSet(date,"SET")
T.eq(Records.setBoard(date).rows[2].initials,"SET","sign by id")
for day=11,17 do Records.submitSet(20261200+day,{50}) end
T.eq(Records.setBoard(date).count,0,"archive bounded")
local function race(seed,first,second)
    Records.submit{score=99,modifier="standard",weapon="UZI",seed=seed,splits={down=first,duet=second}}
end
race(10,60,160)
race(10,62,158)
race(11,50,140)
T.eq(Records.ghost("standard",10,"UZI").down,60,"earlier best survives")
T.eq(Records.ghost("standard",10,"UZI").duet,158,"partial improvement")
T.eq(Records.ghost("standard",10,"RAIL"),nil,"different starter")
T.eq(Records.ghost("glass",10,"UZI"),nil,"different board")
T.eq(Records.submitSet(date,{32}),nil,"old date rejected without pruning a new row")
T.eq(Records.setBoard(date).count,0,"rolled-back day stays practice")
T.eq(Records.setBoard(20261217).count,1,"latest set still present")
Save.set("records",{version=4,boards={standard={count=27}}})
Save.set("sets",{s20261217={count=13}})
Records.submit{score=17,modifier="standard",weapon="UZI",seed=17,manifest={"UZI","RAIL"},splits={down=90}}
T.eq(Save.get("records").previous.boards.standard.count,27,"R4 archive")
T.eq(Save.get("sets").s20261217.count,13,"prior set results untouched")
T.eq(Records.ghost("standard",17,"UZI",{"UZI","RAIL"}).down,90,"matching manifest")
T.eq(Records.ghost("standard",17,"UZI",{"RAIL","UZI"}),nil,"draw order matters")
T.done()
