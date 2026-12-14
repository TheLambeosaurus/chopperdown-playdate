import 'library/AnimatedSprite'
import 'map/toucanart'
import 'settings'

local gfx <const> = playdate.graphics
local rand <const> = math.random

local IDLE_ANIMATIONS <const> = {"squawk", "look_up", "look_down"}
local IDLE_INTERVAL_MS <const> = 4000

-- Background bird. Either flies across the level or sits and fidgets.
class("Toucan").extends(AnimatedSprite)

function Toucan:init(x, y, flySpeed)
    -- drawn in code (map/toucanart), or the original sheet (Settings "toucanLook")
    local sheet = Settings.get("toucanLook") == "classic" and Assets.imagetable("images/map/toucan") or ToucanArt.imagetable()
    Toucan.super.init(self, sheet)

    self.tag = "toucan"
    self.flySpeed = flySpeed
    self.flap = 0

    self:addState("fly", 1, 4, {loop = true})
    self:addState("squawk", nil, nil, {tickStep = 2, frames = {7,8,9,9,9,9,8,7}, loop = false})
    self:addState("look_up", nil, nil, {tickStep = 2, frames = {13,14,15,15,15,15,15,15,15,15,15,15,15,15,15,15,15,15,15,16,17,18}, loop = false})
    self:addState("look_down", nil, nil, {tickStep = 2, frames = {19,20,21,21,21,21,21,21,21,21,21,21,21,21,21,21,21,21,21,22,23,24}, loop = false})
    self:moveTo(x, y)
    self:setZIndex(Z.TOUCAN)
    self:changeState("fly", true)
end

function Toucan:update()
    if self.flySpeed ~= 0 then
        self:moveBy(self.flySpeed, 0)
        -- (they start off the left edge of the screen)
        if self.x > WORLD_MAX_X or self.x > -gfx.getDrawOffset() + DISPLAY_WIDTH + 60 then
            self:remove()
            return
        end
        -- Flying birds have a four-frame loop without events.
        self.flap = (self.flap + 1) % 8
        if self.flap % 2 == 0 and self.x >= -gfx.getDrawOffset() - 32 then
            self:setImage(self.imagetable[1 + self.flap // 2])
        end
    elseif self._enabled then
        self:updateAnimation()
        if not self._enabled then self:setUpdatesEnabled(false) end
    end
end

-- plays a random fidget animation every few seconds
-- returns the timer (the map removes it when the level goes)
function Toucan:startIdling()
    return playdate.timer.keyRepeatTimerWithDelay(0, IDLE_INTERVAL_MS, function()
        -- each animation is one-shot, so it has finished (state cleared)
        -- long before the next one starts
        self:setUpdatesEnabled(true)
        self:changeState(IDLE_ANIMATIONS[rand(#IDLE_ANIMATIONS)], true)
    end)
end
