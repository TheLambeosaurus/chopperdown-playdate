-- The pilot sitting in the helicopter's rear cockpit window. Every few
-- seconds they wave at the player.

local gfx <const> = playdate.graphics
local rand <const> = math.random

local W <const>, H <const> = 8, 7
-- top-left of the rear cockpit window's clear area in the helicopter art
-- (facing left); mirrored when the helicopter faces right
local WINDOW_X <const>, WINDOW_Y <const> = 51, 34
local WAVE_STEP_FRAMES <const> = 5    -- frames per arm position
local WAVE_STEPS <const> = 6          -- arm up/down three times
local WAVE_GAP_MIN <const>, WAVE_GAP_MAX <const> = 90, 240   -- frames between waves

-- the pilot faces left (toward the nose); arm = nil, "up" or "out"
local function drawPilot(arm)
    local img = gfx.image.new(W, H)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillCircleAtPoint(3, 2, 2)     -- helmet
        gfx.fillRect(1, 5, 5, 2)           -- shoulders
        gfx.setColor(gfx.kColorWhite)
        gfx.drawPixel(2, 2)                -- visor glint
        gfx.setColor(gfx.kColorBlack)
        if arm == "up" then
            gfx.drawLine(5, 5, 7, 1)
            gfx.drawPixel(7, 0)            -- hand
        elseif arm == "out" then
            gfx.drawLine(5, 5, 6, 2)
            gfx.drawPixel(6, 1)
        end
    gfx.popContext()
    return img
end


local IMAGES <const> = {rest = drawPilot(nil), up = drawPilot("up"), out = drawPilot("out")}

class("Pilot").extends(gfx.sprite)

function Pilot:init()
    Pilot.super.init(self)
    self:setUpdatesEnabled(false) -- moved by Helicopter:update
    self.waveFrame = nil                     -- nil when not waving
    self.untilWave = rand(WAVE_GAP_MIN, WAVE_GAP_MAX)
    self.shown = nil
    self:setCenter(0, 0)
    self:setZIndex(Z.HELICOPTER + 1)
    self:show("rest", gfx.kImageUnflipped)
    self:add()
end

function Pilot:show(pose, flip)
    if pose ~= self.shown or flip ~= self.shownFlip then
        self.shown, self.shownFlip = pose, flip
        self:setImage(IMAGES[pose], flip)
    end
end

function Pilot:wave()
    self.waveFrame = 0
end

function Pilot:isWaving()
    return self.waveFrame ~= nil
end

-- Called by the helicopter each frame. `visible` is false while the art is
-- tilted (the cockpit moves) or the helicopter is going down.
function Pilot:follow(heli, visible)
    if self.visibleNow ~= visible then self.visibleNow = visible self:setVisible(visible) end
    if not visible then return end

    local facingLeft = heli.facingLeft
    local x = facingLeft and WINDOW_X or (HELICOPTER_WIDTH - WINDOW_X - W)
    self:moveTo(heli.x + x, heli.y + WINDOW_Y)

    local pose = "rest"
    if self.waveFrame then
        self.waveFrame += 1
        local step = self.waveFrame // WAVE_STEP_FRAMES
        if step >= WAVE_STEPS then
            self.waveFrame = nil
            self.untilWave = rand(WAVE_GAP_MIN, WAVE_GAP_MAX)
        else
            pose = step % 2 == 0 and "up" or "out"
        end
    else
        self.untilWave -= 1
        if self.untilWave <= 0 then self:wave() end
    end
    self:show(pose, facingLeft and gfx.kImageUnflipped or gfx.kImageFlippedX)
end
