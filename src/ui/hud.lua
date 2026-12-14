import 'score'

local gfx <const> = playdate.graphics
local floor <const>, max <const> = math.floor, math.max

local FONT <const> = gfx.font.new("fonts/Roobert-9-Mono-Condensed")

-- A 16px strip along the bottom of the screen, over the ground, so nothing
-- covers the sky where the helicopter flies. White on black.
--
--   [heart][health]  W3 / SLOW 9  [gun] ammo [reload]     x3  12,450
local HEIGHT <const> = 16
local WIDTH <const> = DISPLAY_WIDTH
local TEXT_Y <const> = 1

local HEART_X <const> = 4
local HEALTH_X <const>, HEALTH_W <const> = 15, 43
local STATUS_X <const>, STATUS_W <const> = 95, 56   -- wave number, or the active perk
local GUN_X <const>, GUN_SLOT_W <const> = 156, 48
local AMMO_X <const> = 205
local RELOAD_X <const>, RELOAD_W <const> = 236, 27
local COMBO_RIGHT <const> = 330
local SCORE_RIGHT <const> = WIDTH - 3
local PROGRESS_STEP <const> = 20               -- redraw the reload bar every 20%

class("Hud").extends(gfx.sprite)

Hud.FONT = FONT
Hud.TEXT_WIDTH = STATUS_W      -- the tests check every perk label fits
Hud.HEIGHT = HEIGHT

-- e.g. "SLOW 12"
function Hud.perkText(label, seconds)
    return label .. " " .. seconds
end

function Hud:init()
    Hud.super.init(self)
    self.values = {}
    self:setIgnoresDrawOffset(true)
    self:setCenter(0, 0)
    -- drawn into this when something changes, not each time the screen
    -- behind it redraws (every frame while the camera scrolls or shakes)
    self.image = gfx.image.new(WIDTH, HEIGHT, gfx.kColorClear)
    self:setImage(self.image)
    self:setOpaque(true)   -- (a solid bar: nothing under it needs drawing)
    self:setZIndex(Z.HUD)
    self:moveTo(0, DISPLAY_HEIGHT - HEIGHT)
    self:setUpdatesEnabled(false)
    self:add()
end

-- s: {health, gun (inventory entry), reload (0 when ready), wave, score, combo}
function Hud:show(s)
    local v, gun = self.values, s.gun
    local perk, count = activePerk()
    local perkText = perk and Hud.perkText(perk.label, perk:secondsLeft()) or nil
    local ammo = (gun.infinite or PERKS.INFINITE_AMMO:isActive()) and "inf" or floor(gun.ammo)
    local progress = floor(s.reload / PROGRESS_STEP) * PROGRESS_STEP
    local quick, beats = math.ceil((s.quick or 0)/5), s.beats or 0
    local ticks, mode, maxHealth = s.ticks or 0, s.mode or "W", s.maxHealth or 100
    -- Compare the source entries before fetching icons or drawing text.
    -- Meter changes are frequent. Only they repaint the small center cell.
    local meterOnly = self.gunEntry == gun and self.nextEntry == s.nextGun
        and self.revision == Settings.revision and v.health == s.health and v.maxHealth == maxHealth
        and v.wave == s.wave and v.score == s.score and v.combo == s.combo and v.perks == count
        and v.perkText == perkText and v.ticks == ticks and v.heat == s.heat and v.mode == mode
        and v.pinned == s.pinned and v.recall == s.recall and v.wing == s.wing and v.quick == quick
        and v.reply == s.reply and v.duet == s.duet and v.kind == s.kind
    if meterOnly then
        if v.ammo == ammo and v.progress == progress and v.sparks == s.sparks
            and v.beats == beats and v.side == s.side and v.queued == s.queued then return end
    else
        if self.gunEntry ~= gun or self.revision ~= Settings.revision then
            self.gunEntry, self.gunImage = gun, gunIcon(gun)
            v.gunImage = self.gunImage
        end
        if self.nextEntry ~= s.nextGun or self.revision ~= Settings.revision then
            self.nextEntry = s.nextGun
            v.nextImage = s.nextGun and gunIcon(s.nextGun) or nil
        end
        self.revision = Settings.revision
        v.health, v.maxHealth, v.wave = s.health, maxHealth, s.wave
        v.score, v.combo, v.perks, v.perkText = s.score, s.combo, count, perkText
        v.ticks, v.heat, v.mode, v.kind = ticks, s.heat, mode, s.kind
        v.pinned, v.recall, v.wing, v.quick = s.pinned, s.recall, s.wing, quick
        v.reply, v.duet = s.reply, s.duet
    end
    v.ammo, v.progress, v.sparks = ammo, progress, s.sparks
    v.beats, v.side, v.queued = beats, s.side, s.queued
    gfx.pushContext(self.image)
        if meterOnly then
            gfx.setColor(gfx.kColorBlack)
            gfx.fillRect(AMMO_X,1,265-AMMO_X,HEIGHT-1)
            gfx.setColor(gfx.kColorWhite)
            gfx.drawLine(AMMO_X,0,264,0)
            gfx.setFont(FONT)
            gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
            self:drawMeter(v)
        else
            self:render()
        end
    gfx.popContext()
    self:markDirty()
end

local function drawHeart(x, y)
    -- 9x8 pixel heart
    gfx.fillCircleAtPoint(x + 2, y + 2, 2)
    gfx.fillCircleAtPoint(x + 6, y + 2, 2)
    gfx.fillTriangle(x, y + 3, x + 8, y + 3, x + 4, y + 7)
end

function Hud:render()
    local v = self.values
    if v.health == nil then return end   -- nothing shown yet
    gfx.pushContext()

    gfx.setColor(gfx.kColorBlack)
    gfx.fillRect(0, 0, WIDTH, HEIGHT)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawLine(0, 0, WIDTH, 0)   -- edge against the ground

    -- health
    drawHeart(HEART_X, 4)
    gfx.drawRect(HEALTH_X, 4, HEALTH_W, 8)
    local fill = floor((HEALTH_W - 4) * max(v.health, 0) / v.maxHealth)
    if fill > 0 then
        gfx.fillRect(HEALTH_X + 2, 6, fill, 4)
    end

    -- wave and progress, plus the soonest perk to expire
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    gfx.setFont(FONT)
    gfx.drawText(v.mode .. v.wave, 62, 0)
    for i = 1, 5 do
        gfx.fillRect(62 + (i - 1) * 7, 14, i <= v.ticks and 5 or 1, 1)
    end
    if v.perkText then gfx.drawText(v.perkText, STATUS_X, TEXT_Y) end
    for i = 2, v.perks do gfx.fillRect(153, 2 + 3 * (i - 2), 2, 2) end

    -- gun, ammo and reload
    gfx.setImageDrawMode(gfx.kDrawModeInverted)
    local gw, gh = self.gunImage:getSize()
    self.gunImage:draw(GUN_X + floor((GUN_SLOT_W - gw) / 2), floor((HEIGHT - gh) / 2) + 1)
    gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
    self:drawMeter(v)
    local scoreText = Score.format(v.score)
    local comboRight = math.min(COMBO_RIGHT, SCORE_RIGHT - FONT:getTextWidth(scoreText) - 6)
    local comboWidth = v.combo > 1 and FONT:getTextWidth("x" .. v.combo) or 0
    local room = comboRight - comboWidth
    if v.nextImage and room >= 286 then
        gfx.setImageDrawMode(gfx.kDrawModeInverted)
        local w, h = v.nextImage:getSize()
        local width = math.min(22, room - 277)
        local scale = math.min(1, width / w, 12 / h)
        v.nextImage:drawScaled(272 + (width - w * scale)/2, 8 - h * scale / 2, scale)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        gfx.drawText(v.pinned and "=" or (v.recall and "<" or ">"), 265, 1)
        if v.quick > 0 then gfx.fillRect(272,14,math.ceil(width*v.quick/12),2) end
    end
    if v.wing then
        for i=0,2 do gfx.drawLine(183-i*2,5+i*3,189-i,5+i*3) end
    end
    if v.duet then gfx.fillTriangle(190,0,200,0,195,5) end
    -- combo and score
    if v.combo > 1 then
        drawTextAt("x" .. v.combo, comboRight, TEXT_Y, kTextAlignment.right, FONT)
    end
    drawTextAt(scoreText, SCORE_RIGHT, TEXT_Y, kTextAlignment.right, FONT)

    gfx.popContext()
end

function Hud:drawMeter(v)
    gfx.drawText(tostring(v.ammo), AMMO_X, TEXT_Y)
    for i=1,v.beats do
        local x=RELOAD_X+(i-1)*8
        for j=0,2 do gfx.drawLine(x+j*2,15,x+j*2+2,13) end
    end
    if v.queued then gfx.drawCircleAtPoint(RELOAD_X-4,8,2) end
    if v.duet then
        for i=0,2 do gfx.fillCircleAtPoint(RELOAD_X+4+i*8,8,3) end
    elseif v.reply then
        for i=0,2 do
            local x = RELOAD_X + 4 + i*8
            if i==2 then gfx.drawCircleAtPoint(x,8,3) else gfx.fillCircleAtPoint(x,8,3) end
        end
    elseif v.kind == "boomerang" or v.kind == "dual" then
        for i = 1, 2 do
            local x = RELOAD_X + (i-1)*13
            local on = v.kind == "boomerang" and (tonumber(v.ammo) or 2) >= i
                or v.kind == "dual" and (v.side == 2 or v.side == i*2-3)
            gfx.drawRoundRect(x,4,11,9,3)
            if on then gfx.fillRect(x+2,6,7,5) end
        end
    elseif v.heat then
        for i = 0, 4 do
            local h = 3 + i * 2
            if v.progress > i * 20 then gfx.fillRect(RELOAD_X + i * 5, 13 - h, 4, h)
            else gfx.drawRect(RELOAD_X + i * 5, 13 - h, 4, h) end
            if i == 4 then
                for y = 4, 10, 3 do gfx.drawLine(RELOAD_X+20,y+2,RELOAD_X+23,y) end
            end
        end
    else
        gfx.drawRoundRect(RELOAD_X, 5, RELOAD_W, 7, 3)
        if v.progress > 0 then
            gfx.fillRoundRect(RELOAD_X + 2, 7, (RELOAD_W - 4) * v.progress / 100, 3, 1)
        end
    end

    for i = 1, v.sparks or 0 do
        local x = RELOAD_X + i * 7
        gfx.fillTriangle(x-2,3,x+1,0,x+2,3)
    end
end
