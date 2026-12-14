import 'progress'
import 'score'

local gfx <const> = playdate.graphics

local TITLE_FONT <const> = gfx.font.new("fonts/Roobert-24-Medium")
local BOLD_FONT <const> = gfx.font.new("fonts/Roobert-11-Bold")
local BODY_FONT <const> = gfx.font.new("fonts/Roobert-11-Medium")
local SMALL_FONT <const> = gfx.font.new("fonts/Roobert-9-Mono-Condensed")

local W <const>, H <const> = DISPLAY_WIDTH, DISPLAY_HEIGHT
local L, C, R = kTextAlignment.left, kTextAlignment.center, kTextAlignment.right
local small, bold, body, big = SMALL_FONT, BOLD_FONT, BODY_FONT, TITLE_FONT
local value = Score.format

-- The result owns one input handler for all pages. B always backs out
-- except on the result itself, where it opens the high scores.
class("GameOverScreen").extends(gfx.sprite)

function GameOverScreen:init(onPlay)
    GameOverScreen.super.init(self)
    self.onPlay = onPlay
    self.showing = false
    self.row = 1   -- 1 = modifier, 2 = weapon
    self.inputHandler = {
        BButtonDown = function() self:back() end,
        AButtonDown = function() self:play() end,
        upButtonDown = function() self:moveRow(-1) end,
        downButtonDown = function() self:moveRow(1) end,
        leftButtonDown = function() self:cycle(-1) end,
        rightButtonDown = function() self:cycle(1) end,
    }
    self:setIgnoresDrawOffset(true)
    self:setCenter(0, 0)
    -- drawn into an image when something on it changes (refresh), not on
    -- every redraw. Drawing this text costs 6-35 ms on Playdate.
    self.image = gfx.image.new(W, H, gfx.kColorBlack)
    self:setImage(self.image)
    self:setOpaque(true)
    self:moveTo(0, 0)
    self:setZIndex(Z.DIALOG)
end

-- r: {score, best, newBest, wave, kills, combo, stats, newUnlocks, daily,
--     dailyLabel, modifier, weapon}
function GameOverScreen:show(r)
    self.r = r
    Encore.listen(r.recording)
    self.stats = r.stats or {}
    self.replace=nil
    self.modIndex = self:indexOf(Progress.MODIFIERS, r.modifier, function(m) return m.id end)
    self.weaponIndex = self:indexOf(Progress.WEAPONS, r.weapon, function(w) return w end)
    self.row, self.page, self.detail = 1, "result", false
    self.boardIndex = r.daily and #Progress.MODIFIERS + 1 or self.modIndex
    self.song, self.option, self.activity = 1, 1, 1
    self.cardIndex = self:indexOf(Mastery.list, r.firstCard, function(item) return item.id end)
    self.refreshOnline = function(result)
        if self.showing and self.r == result then self:refresh() end
    end
    Records.publish(r, Debug.game:today(), self.refreshOnline)
    -- plain-text version for tests and logs
    self.summary = ("Score %s . Best %s%s . Wave %d . %d helicopters"):format(
        Score.format(r.score), Score.format(r.best), r.newBest and " . New best!" or "", r.wave, r.kills)
    if not self.showing then
        self.showing = true
        self:add()
        playdate.inputHandlers.push(self.inputHandler)
    end
    self:refresh()
end

function GameOverScreen:indexOf(list, value, key)
    for i, v in ipairs(list) do
        if key(v) == value then return i end
    end
    return 1
end

function GameOverScreen:isShowing()
    return self.showing
end

function GameOverScreen:dismiss()
    if not self.showing then return end
    self:stopPreview()
    Encore.stop()
    self.showing = false
    self:remove()
    playdate.inputHandlers.pop()
end

function GameOverScreen:modifier()
    return Progress.MODIFIERS[self.modIndex]
end

function GameOverScreen:weapon()
    return Progress.WEAPONS[self.weaponIndex]
end

function GameOverScreen:selectionUnlocked()
    return Progress.isUnlocked(self:modifier().id, self.stats) and Progress.isUnlocked(self:weapon(), self.stats)
end

local function wrap(i, delta, size)
    return (i - 1 + delta) % size + 1
end

function GameOverScreen:stopPreview()
    if not self.restore then return end
    self.soloChoices,self.soloIndex=nil,nil
    local old = self.restore
    self.restore = nil
    Music.stop()
    Music.setSong(old.song)
    if old.playing then Music.play(old.members, old.featured, old.loops) end
end

local function track(i)
    local song = Music.SONGS[i]
    for _, key in ipairs(Director.LEVELS) do
        local level = Levels[key]
        for _, name in ipairs(level.songs) do
            if name == song.key then return song, level.band or "legends", key end
        end
    end
    return song, "legends"
end

function GameOverScreen:preview()
    local song, key = track(self.song)
    if Bands.count(key) < 11 then return end
    if not self.restore then self.restore = table.shallowcopy(Music.state) end
    Music.stop()
    Music.setSong(song.key)
    self.soloChoices,self.soloIndex=Mastery.solos(self.stats,key),0
    Music.play(11)
end

function GameOverScreen:back()
    if self.page == "result" then
        self.page, self.detail = "scores", false
    elseif self.page == "album" or self.page=="encores" then
        self:stopPreview()
        self.page = "extras"
    elseif self.page == "sign" then
        self.page = "scores"
    else
        self:stopPreview()
        self.page, self.row = "result", 1
        self.modIndex = self:indexOf(Progress.MODIFIERS, self.r.modifier, function(m) return m.id end)
        self.weaponIndex = self:indexOf(Progress.WEAPONS, self.r.weapon, function(w) return w end)
    end
    self:refresh()
end

local activities = {"practice", "soundcheck", "daily set", "remix", "encore", "rematch"}
function GameOverScreen:moveRow(d)
    if self.page=="encores" then
        local take=self.takes[self.take]
        if d<0 and not take.demo then
            self.replace=Encore.save(take,self.replace)
            self.takes,self.saved=Encore.library(),not self.replace
        else self.replace=nil Encore.listen(take) end
    elseif self.page == "result" then
        if d < 0 then
            self.page, self.option = "extras", 1
        elseif self.r.daily then
            self.page = "awards"
        else
            self.page = "loadout"
        end
    elseif self.page == "scores" then
        if d < 0 and self:canSign() then
            self.initials, self.letter, self.page = Save.get("initials") or "YOU", 1, "sign"
        elseif self.boardIndex == #Progress.MODIFIERS + 1 then
            if self.detail == "rematch" then self.detail = false
            elseif self.detail then self.detail = "rematch"
            else self.detail = true end
        else
            self.detail = not self.detail
        end
    elseif self.page == "sign" then
        local i = self.letter
        self.initials = self.initials:sub(1, i-1) .. string.char(65 + (self.initials:byte(i)-65-d)%26)
            .. self.initials:sub(i+1)
    elseif self.page == "extras" then
        self:stopPreview()
        self.option = wrap(self.option, d, 5)
    elseif self.page == "album" then
        local item=Mastery.list[self.cardIndex]
        self:stopPreview()
        if d == 1 then Live.open(Debug.game,"album",item.id) return end
        Mastery.pin(item,(self.stats.postcards or {})[item.id])
    elseif self.page == "loadout" then
        self.row = wrap(self.row, d, 2)
    end
    self:refresh()
end

function GameOverScreen:cycle(d)
    if self.page=="encores" then
        self.replace=nil
        self.take,self.saved=wrap(self.take,d,#self.takes),false
        Encore.listen(self.takes[self.take])
    end
    if self.page == "result" and not self.r.daily then self.page = "loadout" end
    if self.page == "scores" then
        local size = #Progress.MODIFIERS + 1
        if Records.catalogDailyID then size += 1 end
        self.boardIndex = wrap(self.boardIndex, d, size)
        self.detail = false
        if self.boardIndex == #Progress.MODIFIERS + 2 then Records.fetch(self.r, self.refreshOnline) end
    elseif self.page == "sign" then
        self.letter = wrap(self.letter, d, 3)
    elseif self.page == "album" then
        self:stopPreview()
        self.cardIndex = wrap(self.cardIndex,d,#Mastery.list)
    elseif self.page == "extras" then
        if self.option == 5 then
            self.activity = wrap(self.activity,d,#activities)
        elseif self.option == 1 then
            if self.restore and self.soloChoices and #self.soloChoices>0 then
                self.soloIndex=(self.soloIndex+d)%(#self.soloChoices+1)
                local item=self.soloChoices[self.soloIndex]
                Music.play(11,item and Mastery.part(item.id))
                if item then Music.reply(self.stats.postcards[item.id].map,item.partner,item.id,nil,true) end
            else
                self:stopPreview()
                self.song = wrap(self.song, d, #Music.SONGS)
            end
        elseif self.option == 2 then
            Save.set("reduceShake", not Save.get("reduceShake"))
        end
    elseif self.page == "loadout" then
        if self.row == 1 then self.modIndex = wrap(self.modIndex, d, #Progress.MODIFIERS)
        else self.weaponIndex = wrap(self.weaponIndex, d, #Progress.WEAPONS) end
    end
    self:refresh()
end

function GameOverScreen:play()
    if self.page=="encores" then
        Live.open(Debug.game,"encore",nil,self.takes[self.take])
        return
    elseif self.page == "sign" then
        local record = self.r.record
        Records.sign(record.key, record.id, self.initials)
        self.page = "scores"
    elseif self.page == "extras" then
        if self.option == 1 then
            if self.restore then
                local song,_,level = track(self.song)
                if level then
                    local favorites = Save.get("openers") or {}
                    if favorites[level] == song.key then favorites[level]=nil else favorites[level]=song.key end
                    Save.update({openers=favorites})
                end
                self:stopPreview()
            else self:preview() end
        elseif self.option == 2 then
            Save.set("reduceShake", not Save.get("reduceShake"))
        elseif self.option == 3 then
            self:stopPreview()
            self.page = "awards"
        elseif self.option == 4 then
            self:stopPreview()
            self.page = "album"
        else
            local choice,g = activities[self.activity],assert(Debug.game)
            if choice=="encore" then
                self:stopPreview()
                self.replace=nil
                self.page,self.takes,self.take,self.saved="encores",Encore.library(),1,false
                Encore.listen(self.takes[1])
                self:refresh()
            elseif choice == "rematch" then
                if self.r.daily and self.r.date ~= g:today() then Sfx.playerHurt() return end
                g:newGame(self.r.seed, self.r)
            else Live.switch(g,choice) end
            return
        end
    elseif self.page == "album" then
        local item = Mastery.list[self.cardIndex]
        local card = (self.stats.postcards or {})[item.id]
        if card then
            local _,key=Mastery.artist(item,card)
            if Bands.count(key)==11 and card.stamps==3 then
                if not self.restore then self.restore=table.shallowcopy(Music.state) end
                Music.setSong(Levels[card.map].songs[1])
                Music.play(11,Mastery.part(item.id))
            end
            Music.reply(card.map,item.partner,item.id,card.timing,(card.stamps or 1)>=2)
        else Live.open(Debug.game,"album",item.id) return end
    else
        if not self.r.daily and not self:selectionUnlocked() then Sfx.playerHurt() return end
        self.onPlay({modifier = self:modifier().id, weapon = self:weapon()})
        return
    end
    self:refresh()
end

-- the weapon's display name ("Machine gun"), from its unlock or its label
local function weaponLabel(id)
    for _, u in ipairs(Progress.UNLOCKS) do
        if u.id == id then return u.label end
    end
    local label = GUN_TYPE[id] and GUN_TYPE[id].label or id
    return label:sub(1, 1):upper() .. label:sub(2)
end

-- "(locked: 3 harpoon kills 2/3)" or nil when available
local function lockText(id, stats)
    for _, u in ipairs(Progress.UNLOCKS) do
        if u.id == id and not Progress.isUnlocked(id, stats) then
            return "Locked  " .. u.goal .. "  " .. Progress.progressText(u, stats)
        end
    end
end

function GameOverScreen:refresh()
    self:render()
    self:markDirty()
end

local function text(font, str, x, y, align, inverted)
    gfx.setFont(font)
    gfx.setImageDrawMode(inverted and gfx.kDrawModeFillBlack or gfx.kDrawModeFillWhite)
    gfx.drawTextAligned(str, x, y, align or L)
end

local function box(x, y, w, h)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillRect(x, y, w, h)
end

local function header(title, note)
    box(0, 0, W, 26)
    gfx.setColor(gfx.kColorBlack)
    for i = 0, 2 do
        local x = 9 + 8 * i
        gfx.fillPolygon(x, 20, x+5, 6, x+10, 6, x+5, 20)
    end
    text(bold, title, 40, 3, L, true)
    text(small, note, 389, 6, R, true)
end

local function footer(action, other)
    box(12, 202, 376, 1)
    box(12, 210, 126, 24)
    text(bold, "Ⓐ " .. action, 75, 211, C, true)
    text(other:find("Ⓑ") and bold or small, other, 388, 211, R)
end

local function goal(r)
    local news = r.newUnlocks or {}
    if #news > 0 then
        return "New  " .. news[1].label, #news > 1 and ("+" .. (#news - 1) .. " more in Awards") or "UNLOCKED"
    end
    local request=Mastery.request()
    if request then
        local card=(r.stats.postcards or {})[request.id]
        local n=card and (card.stamps or 1) or 0
        return request.title,"Request  "..n.."/3",n/3
    end
    local u = Progress.nextUnlock(r.stats)
    if u then
        return u.label, u.goal .. "  " .. Progress.progressText(u, r.stats), (r.stats[u.stat] or 0) / u.need
    end
    if r.reef then return "Goal met", "Reached the reef with 40+ HP" end
    if not r.stats.reef then return "Next run", "Reach the reef with 40 HP" end
    if not r.stats.loop then return "Next run", "Clear all seven maps", math.min(1, (r.stats.bestWave - 1) / 14) end
    return "Next run", "Beat wave " .. r.stats.bestWave
end

function GameOverScreen:result()
    local r, rec = self.r, self.r.record
    local mode = r.daily and Records.code(r.date) or self:modifier().label:upper()
    header(rec and ("RUN " .. rec.id) or "PRACTICE", mode)
    text(big, value(r.score), 12, 34)
    text(small, r.online or "LOCAL", 388, 34, R)
    local place = rec and (rec.placed and ((r.online and "Local #" or "#") .. rec.rank) or "Outside top 5")
    text(bold, place or "Unranked", 388, 48, R)
    local line = "Practice scores stay off the board"
    if rec then
        if rec.gap then
            line = rec.placed and (value(rec.gap) .. " to tie next place")
                or (value(rec.gap + 1) .. " to enter top 5")
        else
            line = r.newBest and "NEW BEST!" or (rec.id == 1 and "First run" or "Tied for first")
        end
    end
    text(body, line, 13, 70)
    if rec then text(small, "Best  " .. value(rec.best), 387, 75, R) end
    box(13, 97, 374, 1)
    for i, label in ipairs({"WAVE", "DOWNED", "PEAK PAID"}) do text(small, label, 13 + (i-1)*80, 106) end
    text(bold, tostring(r.wave), 13, 121)
    text(bold, tostring(r.kills), 93, 121)
    text(bold, r.combo > 0 and ("x" .. r.combo) or "--", 173, 121)
    text(small, r.loop and "7 MAPS CLEARED" or Levels[r.level].title, 387, 106, R)
    local feat = Mastery.byId[r.firstCard]
    local feature = feat and #(r.newUnlocks or {}) == 0
    local phrase = r.phrase
    if feature and feat.title==phrase then phrase=nil end
    local catch = r.catches and ("Air catches  "..r.catches)
    text(small, phrase or catch or r.highlight or r.lastHit or "Run ended", 387, 126, R)
    box(13, 147, 374, 1)
    local title, progress, ratio = goal(r)
    if feature then
        title, progress, ratio = feat.title, (self.stats.postcards[feat.id].stamps or 1).."/3  UP  Cards", nil
        local map = self.stats.postcards[feat.id].map
        box(13,150,39,31)
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
        local img = Creatures.image(Bands.get(Mastery.band(map)).members[1],3)
        local w,h = img:getSize()
        local scale = math.min(37/w,29/h)
        img:drawScaled(32-w*scale/2,180-h*scale,scale)
    end
    text(bold, title, feature and 60 or 13, 153)
    text(small, feature and (bold:getTextWidth(title)>190 and "UP" or progress) or progress, 387, 158, R)
    if ratio then
        box(13, 176, 374, 1)
        if ratio > 0 then box(13, 175, math.ceil(374 * ratio), 3) end
    end
    text(small, "UP  Jukebox + modes    DOWN  " .. (r.daily and "Awards" or "Loadout"), 200, 182, C)
    footer("Retry", "Ⓑ Scores")
end

function GameOverScreen:canSign()
    local record = self.r.record
    return record and self.boardIndex == (self.r.daily and #Progress.MODIFIERS + 1 or self.modIndex)
end

function GameOverScreen:scores()
    local mod, r = Progress.MODIFIERS[self.boardIndex], self.r
    if self.boardIndex > #Progress.MODIFIERS + 1 then
        header("DAILY", "< GLOBAL >")
        local rows = r.globalRows or {}
        for i = 1, math.min(6, #rows) do
            local row = rows[(self.detail and #rows > 6) and (i + 6) or i]
            if not row then break end
            text(small, "#" .. row.rank .. "  " .. row.player, 13, 38 + 23*(i-1))
            text(bold, value(row.value), 387, 33 + 23*(i-1), R)
        end
        text(small, r.fetching and "Checking..." or (r.globalRows and "May include cached scores" or "Unavailable"), 13, 181)
        if #rows > 6 then text(small, self.detail and "DOWN  Top" or "DOWN  More", 387, 181, R) end
        footer("Retry", "Ⓑ Back")
        return
    end
    local date = r.daily and r.date or Debug.game:today()
    local board = Records.read(mod and mod.id or Records.key(nil, date))
    header("SCORES", "< " .. (mod and mod.label:upper() or Records.code(date)) .. " >")
    if not mod and self.detail == "rematch" and board.last then
        self:rematch(board)
        return
    end
    text(small, "RANK   NAME", 13, 32)
    text(small, self.detail and "STARTER" or "WAVE     DOWN", 140, 32)
    text(small, "POINTS", 386, 32, R)
    if #board.rows == 0 then text(body, "No runs yet", 200, 92, C) end
    for i, row in ipairs(board.rows) do
        local y = 50 + (i - 1)*22
        local last = row.id == board.count
        if last then box(7, y-1, 386, 22) end
        text(bold, tostring(Records.rank(board, row.score)), 17, y, L, last)
        text(body, row.initials, 69, y, L, last)
        if self.detail then
            text(small, weaponLabel(row.weapon), 139, y+3, L, last)
        else
            text(body, tostring(row.wave), 143, y, L, last)
            text(body, tostring(row.kills), 213, y, L, last)
        end
        text(bold, value(row.score), 386, y, R, last)
    end
    if board.last then
        local outside = board.rows[#board.rows].id ~= board.count and board.last.score <= board.rows[#board.rows].score
        if outside then box(7, 161, 386, 17) end
        text(small, "Last " .. board.last.initials .. "  " .. value(board.last.score) .. "  /  " .. board.count .. " runs", 13, 163, L, outside)
        text(small, mod and ("Best  " .. value(board.rows[1].score)) or ("First  " .. value(board.first)), 386, 163, R, outside)
    end
    local nextPage = (not self.detail and "Details") or (not mod and self.detail == true and board.last and "Rematch" or "Scores")
    text(small, "DOWN  "..nextPage .. (self:canSign() and "      UP  Sign this run" or ""), 13, 182)
    footer("Retry", "Ⓑ Back")
end

function GameOverScreen:rematch(board)
    local last = board.last
    local rank, gap = Records.rank(board,last.score)
    local delta = last.score-board.first
    local cut = board.rows[#board.rows]
    local outside = #board.rows >= Records.limit and cut.id ~= last.id and last.score <= cut.score
    local goalText = gap and (value(gap).." to tie next rank") or "Top score"
    if outside then goalText = value(cut.score-last.score+1).." to enter top 5" end
    text(small,"LAST  /  "..last.initials,13,34)
    text(big,value(last.score),12,48)
    text(bold,goalText,387,38,R)
    text(small,(delta>=0 and "+" or "-")..value(math.abs(delta)).." vs first",387,66,R)
    box(12,91,376,1)
    text(small,"FIRST   "..value(board.first),13,97)
    text(small,"BEST   "..value(board.rows[1].score),387,97,R)
    local first = math.max(1,math.min(rank-1,#board.rows-2))
    for i=first,math.min(first+2,#board.rows) do
        local row = board.rows[i]
        local y = 117+(i-first)*20
        local mine = row.id == last.id
        if mine then box(9,y-1,382,19) end
        text(small,"#"..Records.rank(board,row.score).."   "..row.initials.."    W"..row.wave,14,y,L,mine)
        text(small,value(row.score),386,y,R,mine)
    end
    text(small,"DOWN  Board"..(self:canSign() and "     UP  Sign run" or ""),13,182)
    footer("Retry","Ⓑ Back")
end

function GameOverScreen:loadout()
    local mod, w = self:modifier(), self:weapon()
    header("LOADOUT", "LEFT / RIGHT TO CHANGE")
    self:drawRow(1, "Rules", mod.label, lockText(mod.id, self.stats) or mod.desc, 37)
    local gun, selected = GUN_TYPE[w], self.row == 2
    if selected then box(8,93,384,79) else box(10,95,99,75) end
    local img = gunIcon(gun)
    local iw, ih = img:getSize()
    local scale = math.min(3,90/iw,42/ih)
    gfx.setImageDrawMode(gfx.kDrawModeCopy)
    img:drawScaled(60-iw*scale/2,122-ih*scale/2,scale)
    text(small,gun.infinite and "UNLIMITED" or gun.ammo.." SHOTS",59,149,C,true)
    text(bold,(selected and "< " or "")..weaponLabel(w)..(selected and " >" or ""),119,99,L,selected)
    text(small,Mastery.byId[w].tip,119,125,L,selected)
    text(small,lockText(w,self.stats) or "Starter",119,148,L,selected)
    text(small, self:selectionUnlocked() and "UP / DOWN  Select row" or "Locked  /  Choose another", 200, 179, C)
    footer("Start", "Ⓑ Back")
end

function GameOverScreen:drawRow(i, label, name, note, y)
    local selected = self.row == i
    if selected then box(8, y-4, 384, 51) end
    text(bold, label, 16, y, L, selected)
    text(bold, (selected and "< " or "") .. name .. (selected and " >" or ""), 120, y, L, selected)
    text(small, note, 120, y+25, L, selected)
end

function GameOverScreen:extras()
    local song, key, level = track(self.song)
    local favorite = (Save.get("openers") or {})[level] == song.key
    local count = Bands.count(key)
    header("JUKEBOX", self.song .. " / " .. #Music.SONGS)
    text(small, Bands.get(key).title .. "  " .. count .. "/11", 13, 35)
    text(small, count < 11 and "Collect all 11" or (Music.isEnabled() and "Ready" or "Sound off"), 387, 35, R)
    text(small, (self.option == 1 and "> " or "") .. "< " .. song.title .. " >", 200, 54, C)
    local playing=self.soloChoices and self.soloChoices[self.soloIndex]
    local preview=self.soloChoices and #self.soloChoices>0 and
        ("< "..(playing and Mastery.artist(playing,self.stats.postcards[playing.id]) or "Full band").." >   DOWN Stop")
        or "A  Toggle opener    Arrows  Stop"
    text(small, self.restore and preview or (favorite and level and "Favorite  /  "..level:upper() or song.credit or "LEFT / RIGHT  Browse tracks"), 200, 71, C)
    box(12,91,376,1)
    local labels = {"Reduce effects", "Awards", "Postcards", "Play mode"}
    local notes = {Save.get("reduceShake") and "On" or "Off","Career",
        Mastery.count(self.stats).." / "..#Mastery.list, "< "..activities[self.activity]:upper().." >"}
    for i,label in ipairs(labels) do
        local selected = self.option == i+1
        local y = 96+(i-1)*26
        if selected then box(10,y-1,380,24) end
        text(bold,label,16,y,L,selected)
        text(small,notes[i],382,y+3,R,selected)
    end
    footer(self.option == 1 and (self.restore and (favorite and "Unsave" or "Favorite") or (count < 11 and "Locked" or "Play"))
        or (self.option == 2 and "Toggle" or "Open"), "Ⓑ Back")
end

function GameOverScreen:encores()
    local take=self.takes[self.take]
    header("PLAY MY ENCORE","<  "..self.take.." / "..#self.takes.."  >")
    local name=Bands.get(Mastery.band(take.map)).title
    text(bold,name.." / "..take.map:upper(),13,36)
    text(small,take.demo and "House take" or self.take==1 and "Last run" or "Favorite",387,39,R)
    for i,e in ipairs(take.events) do
        text(body,i.."   "..Encore.item(e.id).title,14,41+i*22)
        text(small,("%.2fs"):format(e.tick/30),386,45+i*22,R)
    end
    text(small,take.demo and "Play Survival to record your own" or self.replace or self.saved and "Saved for "..take.map or "UP  Save map favorite",200,166,C)
    text(small,"DOWN  Replay   /   "..(Music.isEnabled() and "Two bars" or "Muted"),200,184,C)
    footer("Play","Ⓑ Back")
end

function GameOverScreen:album()
    local item = Mastery.list[self.cardIndex]
    local card = (self.stats.postcards or {})[item.id]
    local map = card and card.map or item.map
    header("POSTCARDS", "<  "..self.cardIndex.." / "..#Mastery.list.."  >")
    text(big,item.title,12,32)
    text(small,item.tip,13,75)
    box(12,98,376,68)
    for i=1,9 do
        local group = i>4 and item.partner or map or "jungle"
        local member = Bands.get(Mastery.band(group)).members[i]
        local img = Creatures.image(member,card and 3 or 1)
        local w,h = img:getSize()
        local scale = math.min(38/w,52/h)
        gfx.setImageDrawMode(card and gfx.kDrawModeCopy or gfx.kDrawModeFillBlack)
        img:drawScaled(34+41*(i-1)-w*scale/2,159-h*scale-(i%2)*4,scale)
    end
    local name = map and Bands.get(Mastery.band(map)).title or "Any band"
    if item.partner then
        name = map:upper().." + "..item.partner:upper()
    end
    local n = card and (card.stamps or 1) or 0
    local goal = ({"Discover", "Moving", "3s unharmed", "Mastered"})[n+1]
    local singer,key=Mastery.artist(item,card)
    if Bands.count(key)==11 then
        local pinned=Save.get("request")==item.id
        name=(pinned and "UP Unpin" or "UP Pin").." / "..(n==0 and "Mystery" or singer)
        goal=({"Find part","Part","Alt beat","Solo"})[n+1]
    end
    text(small,name,13,174)
    text(small,n.."/3  "..goal,387,174,R)
    footer(card and (Music.isEnabled() and "Listen" or "Sound off") or "Rehearse","DOWN Drill   Ⓑ Back")
end

function GameOverScreen:awards()
    header("AWARDS", self.stats.loop and "7 MAPS CLEARED" or "CAREER")
    for i, u in ipairs(Progress.UNLOCKS) do
        local y = 32 + (i-1)*16
        local unlocked, fresh = Progress.isUnlocked(u.id, self.stats), false
        for _, item in ipairs(self.r.newUnlocks or {}) do if item.id == u.id then fresh = true end end
        text(small, (fresh and "+ " or "  ") .. u.label, 12, y)
        text(small, unlocked and (fresh and "NEW" or "Earned") or u.goal .. "  " .. Progress.progressText(u, self.stats), 386, y, R)
    end
    text(small, "Legacy best " .. value(Records.legacy()) .. "   Wave " .. (self.stats.bestWave or 1), 12, 181)
    if self.stats.reef then text(small, "Reef 40+ HP", 386, 181, R) end
    footer("Retry", "Ⓑ Back")
end

function GameOverScreen:sign()
    header("INITIALS", "LOCAL RUN " .. self.r.record.id)
    text(body, "Name for this run and the next", 200, 51, C)
    for i=1,3 do
        local x = 200 + (i-2)*58
        text(big, self.initials:sub(i,i), x, 96, C)
        if i == self.letter then box(x-16, 133, 32, 3) end
    end
    text(small, "UP / DOWN  Letter     LEFT / RIGHT  Move", 200, 165, C)
    footer("Save", "Ⓑ Cancel")
end

function GameOverScreen:render()
    if not self.r then return end
    self.image:clear(gfx.kColorBlack)
    gfx.pushContext(self.image)
    self[self.page](self)
    gfx.popContext()
end
