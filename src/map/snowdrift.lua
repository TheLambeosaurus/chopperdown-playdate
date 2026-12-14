import 'effects'

local gfx <const> = playdate.graphics
local rand <const> = math.random

local W <const>, H <const> = 46, 12

-- a soft mound of snow, drawn over the player's legs as they wade through
local function driftImage()
    local img = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(0, 2, W, H * 2)
        gfx.fillEllipseInRect(8, 0, 22, H)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawArc(W / 2, H + 2, W / 2, 285, 75)
        gfx.drawArc(19, H / 2, 11, 300, 60)
        ditherBlack(0.2)
        gfx.fillRect(4, H - 3, W - 8, 3)       -- shade at the bottom
    gfx.popContext()
    return img
end

local IMAGE <const> = driftImage()

-- A snowdrift: wading through it slows you down (see Player:footing), and
-- big blasts scatter it.
class("Snowdrift").extends(gfx.sprite)

function Snowdrift:init(x, groundY)
    Snowdrift.super.init(self, IMAGE)
    self:setCenter(0.5, 1)
    self:moveTo(x, groundY + 2)
    self:setZIndex(Z.PLAYER + 1)   -- in front of the player's legs
    self:setUpdatesEnabled(false)
    self:add()
end

function Snowdrift:contains(x)
    return x > self.x - W / 2 + 4 and x < self.x + W / 2 - 4
end

function Snowdrift:scatter()
    for _ = 1, 4 do
        Effects.smoke(self.x + rand(-W // 2, W // 2), self.y - 6, 2, 3)
    end
    self:remove()
end
