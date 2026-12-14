import 'debug'
import 'settings'

local gfx <const> = playdate.graphics

local TITLE_FONT <const> = gfx.font.new("fonts/Roobert-11-Bold")
local FONT <const> = gfx.font.new("fonts/Roobert-9-Mono-Condensed")
local W <const>, H <const> = DISPLAY_WIDTH, DISPLAY_HEIGHT
local ROW_H <const> = 16
local TABS_Y <const> = 24
local LIST_TOP <const> = 42
local VISIBLE_ROWS <const> = 11

-- The tabs, and which tab each of the saved settings' sections goes in
-- (Settings.DEFS headers; one not listed here goes in GAME).
local TABS <const> = {"GAME", "SPAWN", "WORLD", "BAND", "RIDES", "GUNS", "CRANK", "PERF"}
local SECTION_TAB <const> = {
    ["CRANK SETTINGS (saved)"] = "CRANK",
    ["VISIBILITY (saved)"] = "WORLD",
    ["HELICOPTERS (saved)"] = "SPAWN",
    ["VEHICLES (saved)"] = "RIDES",
    ["MOVES (saved)"] = "GAME",
    ["WEAPONS (saved)"] = "GUNS",
    ["HARPOON (saved)"] = "GUNS",
    ["MAPS (saved)"] = "WORLD",
    ["CREATURES' BAND (saved)"] = "BAND",
    ["PERFORMANCE (saved)"] = "PERF",
}

local SPAWNS <const> = {"hover", "strafe", "bomber", "sniper", "scout", "hind", "drones", "boss", "paratrooper", "jeep"}
local SKIES <const> = {"auto", "clear", "rain", "snow", "ash", "fog"}
local SPEEDS <const> = {"0.5x", "1x", "1.7x"}
local CRANK <const> = {"real", "docked"}

local function crateItems()
    local items = {}
    for name in pairs(GUN_TYPE) do
        if name ~= "MACHINE_GUN" then items[#items + 1] = name end
    end
    for name in pairs(PERK_NAMES) do items[#items + 1] = name end
    items[#items + 1] = "SIREN"   -- the air-raid siren (a crank experiment)
    table.sort(items)
    return items
end

-- The debug panel: tabs of lists over the paused game. Up/down picks a row,
-- left/right changes it, A toggles or runs it, B closes. Up from a tab's
-- first row reaches the tab bar, where left/right (or A) switch tabs and
-- down goes back into the list. Opened from the "debug" system menu item;
-- Game.frame pauses the game while it's open.
--
-- Row kinds: toggle (a Debug flag), choice (left/right through a list;
-- applied right away with onChange, or run with A via action), action (A),
-- setting (a saved experiment from Settings.DEFS; left/right or A).
class("DebugPanel").extends()

function DebugPanel:init()
    DebugPanel.super.init(self)
    self.open = false
    self.selected = 1   -- a row of the current tab (0: the tab bar)
    self.top = 1
    self.message = ""
    local rows = {
        {tab = "GAME"},
        {label = "Restart game", action = function() Live.switch(Debug.game,Debug.game.mode) end, close = true},
        {section = "PLAYER"},
        {label = "God mode", toggle = "godMode"},
        {label = "Infinite ammo", toggle = "infiniteAmmo"},
        {label = "Give all weapons", action = Debug.giveAllWeapons, done = "all weapons added"},
        {label = "Refill health", action = Debug.refillHealth, done = "health full"},
        {tab = "SPAWN"},
        {section = "ENCOUNTERS"},
        {label = "Wave", number = true, get = function() return Debug.game.director.wave end,
            onChange = function(n) Debug.setWave(n) end},
        {label = "Spawn", choices = SPAWNS, index = 1, action = function(v) Debug.spawn(v) end, done = "spawned"},
        {label = "Crate rate", choices = Debug.CRATE_RATES, index = 4, onChange = function(v) Debug.crateRate = v end},
        {label = "Drop crate", choices = crateItems(), index = 1, action = function(v) Debug.dropCrate(v) end, done = "crate dropped"},
        {label = "Kill all enemies", action = Debug.killAll, done = "all enemies down"},
        {tab = "WORLD"},
        {section = "LEVEL AND SKY"},
        {label = "Level", choices = Director.LEVELS, index = 1, action = function(v) Debug.setLevel(v) end, done = "level loaded"},
        {label = "Sky", choices = SKIES, index = 1, onChange = function(v) Debug.setSky(v) end},
        {section = "DISPLAY"},
        {label = "Show FPS", toggle = "showFPS"},
        {label = "Show hitboxes", toggle = "showHitboxes"},
        {label = "Show stats", toggle = "showStats"},
        {tab = "BAND"},
        {section = "THE BAND"},
        {label = "Creatures in cave", number = true, min = 0, get = function() return Debug.game.band.members end,
            onChange = function(n) Debug.setBand(n) end},
        {label = "Summon next creature", action = Debug.summonCreature, done = "on its way", close = true},
        {tab = "PERF"},
        {section = "FRAME TIMING"},
        {label = "Log frame times", toggle = "perfLogging"},
        {label = "Frame graph", toggle = "perfGraph"},
        {label = "Time each sprite kind", toggle = "perfDeep"},
        {label = "Print slow frames (USB)", toggle = "perfPrint"},
        {label = "Slow frames so far", action = function() end, done = "", info = function()
            local s = Perf.summary()
            return ("%d of %d (%.1f%%)"):format(s.slowFrames, s.frames, s.slowPercent)
        end},
        {label = "Slowest part (avg)", action = function() end, done = "", info = function()
            local p = Perf.summary().parts[1]
            return p and ("%s %.1fms"):format(p.name, p.avg) or "-"
        end},
        {label = "Worst frame", action = function() end, done = "", info = function()
            return ("%.1fms"):format(Perf.summary().worstMS)
        end},
        {label = "Save perf log", action = function() Perf.save() end, done = "saved perflog.json"},
        {label = "Clear perf log", action = function() Perf.reset() end, done = "perf log cleared"},
        {tab = "GAME"},
        {section = "SIMULATION"},
        {label = "Game speed", choices = SPEEDS, index = 2, onChange = function(v) Debug.setSpeed(v) end},
        {label = "Freeze enemies", toggle = "freezeEnemies"},
        {label = "Crank", choices = CRANK, index = 1, onChange = function(v) Debug.crankDocked = v == "docked" end},
        {label = "Reset assists", action = function()
            Debug.godMode, Debug.infiniteAmmo, Debug.crankDocked = false, false, false
            Debug.showHitboxes, Debug.freezeEnemies, Debug.crateRate = false, false, "2x"
            Debug.setSpeed("1x")
            Debug.setSky("auto")
            self:syncChoices()
        end, done = "Assists off. Restart to apply."},
        {section = "SAVE DATA"},
        {label = "Unlock everything", action = Debug.unlockAll, done = "everything unlocked"},
        {label = "Reset tuning", confirm = true, action = function() Settings.reset() GC.apply() end, done = "Defaults restored"},
        {label = "Reset save data", action = Debug.resetSave, confirm = true, done = "save data reset"},
    }
    for _, def in ipairs(Settings.DEFS) do
        if def.section then
            rows[#rows + 1] = {tab = SECTION_TAB[def.section] or "GAME"}
            rows[#rows + 1] = {section = def.section}
        else
            rows[#rows + 1] = {label = def.label, setting = def}
        end
    end
    -- sort them into tabs ({tab = ...} entries switch which tab rows go in;
    -- "Spawning and waves" sits in SPAWN)
    self.tabs = {}
    local byName = {}
    for i, name in ipairs(TABS) do
        self.tabs[i] = {name = name, rows = {}}
        byName[name] = self.tabs[i]
    end
    local tab = byName.GAME
    for _, r in ipairs(rows) do
        if r.tab then
            tab = byName[r.tab]
        else
            tab.rows[#tab.rows + 1] = r
        end
    end
    self.tab = 1
    self.rows = self.tabs[1].rows
    self.allRows = rows
    self.inputHandler = {
        upButtonDown = function() self:move(-1) end,
        downButtonDown = function() self:move(1) end,
        leftButtonDown = function() self:change(-1) end,
        rightButtonDown = function() self:change(1) end,
        AButtonDown = function() self:activate() end,
        BButtonDown = function() self:close() end,
    }
end

function DebugPanel:isOpen()
    return self.open
end

-- Mirror values changed outside the panel, including the current map.
function DebugPanel:syncChoices()
    local g = assert(Debug.game)
    local current = {Sky=Debug.sky,Level=g.levelName,Crank=Debug.crankDocked and "docked" or "real",
        ["Game speed"]=Debug.speed,["Crate rate"]=Debug.crateRate}
    for _,r in ipairs(self.allRows) do
        if r.choices and current[r.label] then
            for i,v in ipairs(r.choices) do if v==current[r.label] then r.index=i end end
        end
    end
end

function DebugPanel:show()
    if self.open then return end
    if Debug.game then
        if Debug.game.training or Debug.game.session or not Debug.game.playing then return end
        Debug.game.practice, Debug.game.assisted = true, true
        self:syncChoices()
    end
    self.open = true
    self.message = ""
    self.confirming = nil
    playdate.inputHandlers.push(self.inputHandler)
end

function DebugPanel:close()
    if not self.open then return end
    self.open = false
    playdate.inputHandlers.pop()
    -- repaint everything the panel covered
    local ox = gfx.getDrawOffset()
    gfx.sprite.addDirtyRect(-ox, 0, W, H)
end

-- the tab bar, as a row (selected = 0)
local TAB_ROW <const> = {label = "tabs", tabBar = true}

function DebugPanel:row()
    if self.selected == 0 then return TAB_ROW end
    return self.rows[self.selected]
end

function DebugPanel:tabName()
    return self.tabs[self.tab].name
end

-- shows tab i (by number or name), at its first row
function DebugPanel:showTab(i, selected)
    if type(i) == "string" then
        for k, t in ipairs(self.tabs) do
            if t.name == i then i = k end
        end
    end
    self.message = ""
    self.tab = i
    self.rows = self.tabs[i].rows
    self.top = 1
    self.selected = selected or 0
    self.confirming = nil
end

-- finds a row by label, on any tab (tests drive the panel this way)
function DebugPanel:select(label)
    for t, tab in ipairs(self.tabs) do
        for i, r in ipairs(tab.rows) do
            if r.label == label then
                self:showTab(t, i)
                self:scrollTo(i)
                return r
            end
        end
    end
    error("no debug row " .. label)
end

function DebugPanel:scrollTo(i)
    if i < self.top then self.top = i end
    if i >= self.top + VISIBLE_ROWS then self.top = i - VISIBLE_ROWS + 1 end
    if i <= 2 then self.top = 1 end   -- keep the first header in view
end

-- up/down: through the tab's rows (skipping headers), the tab bar above
-- the first
function DebugPanel:move(d)
    local n = #self.rows
    local i = self.selected
    repeat
        i = (i + d) % (n + 1)   -- 0 is the tab bar
    until i == 0 or not self.rows[i].section
    self.selected = i
    self.message, self.confirming = "", nil
    if i == 0 then self.top = 1 else self:scrollTo(i) end
end

function DebugPanel:change(d)
    self.message, self.confirming = "", nil
    local r = self:row()
    if r.tabBar then
        self:showTab((self.tab - 1 + d) % #self.tabs + 1)
    elseif r.toggle then
        Debug[r.toggle] = not Debug[r.toggle]
    elseif r.setting then
        local def = r.setting
        local i = 1
        for j, c in ipairs(def.choices) do
            if c == Settings.get(def.key) then i = j end
        end
        Settings.set(def.key, def.choices[(i - 1 + d) % #def.choices + 1])
    elseif r.number then
        r.onChange(math.max(r.min or 1, r.get() + d))
    elseif r.choices then
        r.index = (r.index - 1 + d) % #r.choices + 1
        if r.onChange then r.onChange(r.choices[r.index]) end
    end
end

function DebugPanel:activate()
    local r = self:row()
    if r.info then return end
    if r.tabBar then
        self:change(1)
    elseif r.toggle or r.setting then
        self:change(1)
    elseif r.action then
        if r.confirm and self.confirming ~= r then
            self.confirming = r
            self.message = "press A again to " .. r.label:lower()
            return
        end
        self.confirming = nil
        r.action(r.choices and r.choices[r.index])
        self.message = r.done and (r.done .. (r.choices and (": " .. r.choices[r.index]) or "")) or ""
        if r.close then self:close() end
    end
end

local function valueText(r)
    if r.info then return r.info() end
    if r.toggle then return Debug[r.toggle] and "ON" or "off" end
    if r.number then return "< " .. r.get() .. " >" end
    if r.setting then return "< " .. Settings.format(r.setting, Settings.get(r.setting.key)) .. " >" end
    if r.choices then
        return "< " .. r.choices[r.index] .. " >" .. (r.action and "  (A)" or "")
    end
    return "A  Run"
end

-- drawn straight to the screen every frame while open (the game is paused)
function DebugPanel:draw()
    local ox, oy = gfx.getDrawOffset()
    gfx.pushContext()
    gfx.setDrawOffset(0, 0)
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(0, 0, W, H)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawRect(2, 2, W - 4, H - 4)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)

    gfx.setFont(TITLE_FONT)
    gfx.drawText("DEBUG", 10, 4)
    gfx.setFont(FONT)
    gfx.drawText("UNRANKED", 84, 6)
    local page = self.selected==0 and "Tabs" or (self.selected.." / "..#self.rows)
    gfx.drawTextAligned(page.."     B Close", W - 10, 6, kTextAlignment.right)

    -- the tab bar: the current tab boxed (filled while the bar's selected)
    local tw = (W - 16) // #self.tabs
    for i, t in ipairs(self.tabs) do
        local x = 8 + (i - 1) * tw
        if i == self.tab then
            if self.selected == 0 then
                gfx.fillRect(x, TABS_Y, tw - 2, ROW_H)
                gfx.setImageDrawMode(gfx.kDrawModeFillBlack)
            else
                gfx.drawRect(x, TABS_Y, tw - 2, ROW_H)
            end
        end
        gfx.drawTextAligned(t.name, x + tw // 2 - 1, TABS_Y + 1, kTextAlignment.center)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    end
    gfx.drawLine(8, LIST_TOP - 3, W - 8, LIST_TOP - 3)

    for i = self.top, math.min(self.top + VISIBLE_ROWS - 1, #self.rows) do
        local r = self.rows[i]
        local y = LIST_TOP + (i - self.top) * ROW_H
        if r.section then
            local name = r.section:gsub(" %(saved%)","")
            gfx.drawText(name, 12, y+1)
            gfx.drawLine(18+FONT:getTextWidth(name), y+7, W-14, y+7)
        else
            local selected = i == self.selected
            if selected then
                gfx.fillRect(14, y, W - 28, ROW_H)
                gfx.setImageDrawMode(gfx.kDrawModeFillBlack)
            end
            local value = valueText(r)
            local right = W-20
            local width = right-40-FONT:getTextWidth(value)
            local name = r.label
            if FONT:getTextWidth(name) > width then
                while #name>0 and FONT:getTextWidth(name.."...") > width do name=name:sub(1,-2) end
                name = name .. "..."
            end
            if selected then gfx.drawText(">",18,y+1) end
            gfx.drawText(name,30,y+1)
            gfx.drawTextAligned(value,right,y+1,kTextAlignment.right)
            gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        end
    end

    gfx.drawLine(8, H - 20, W - 8, H - 20)
    if #self.rows>VISIBLE_ROWS then
        local track=VISIBLE_ROWS*ROW_H
        gfx.fillRect(W-9,LIST_TOP+(self.top-1)*track//#self.rows,3,VISIBLE_ROWS*track//#self.rows)
    end
    local r = self:row()
    local help = "A Run"
    if r.tabBar then help="< > Tabs    Down Enter"
    elseif r.setting then help="< > Change   Saved   Default "..Settings.format(r.setting,r.setting.default)
    elseif r.number or r.choices then help=r.action and "< > Choose    A Run" or "< > Change"
    elseif r.toggle then help="A Toggle"
    elseif r.info then help="Read only" end
    gfx.drawText(self.message ~= "" and self.message or help, 10, H - 17)
    gfx.popContext()
    gfx.setDrawOffset(ox, oy)
end
