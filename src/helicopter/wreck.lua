import 'effects'
import 'vehicles/hotwire'

local gfx <const> = playdate.graphics
local rand <const> = math.random

local LIFETIME_FRAMES <const> = 15 * 30
local FADE_FRAMES <const> = 2 * 30
local SMOKE_EVERY <const> = 9

-- What's left of a gunship that hit the ground: a smoking heap that stops
-- bullets (it counts as a wall), so you can crouch behind it for cover.
-- Burns out after 15 seconds. With Settings "hotwire" the player can crank
-- it back to life and fly it (vehicles/hotwire.lua).
class("Wreck").extends(gfx.sprite)

local IMAGE = nil

local function wreckImage()
    -- the crash frame, shrunk and flattened into a heap
    local src = Assets.imagetable("images/helicopter")[12]:scaledImage(0.42, 0.3)
    local w, h = src:getSize()
    local img = gfx.image.new(w, h + 4, gfx.kColorClear)
    gfx.pushContext(img)
        src:draw(0, 0)
        gfx.setColor(gfx.kColorBlack)
        ditherBlack(0.5, gfx.image.kDitherTypeBayer4x4)
        gfx.fillRect(2, h - 2, w - 4, 6)   -- scorched base
    gfx.popContext()
    return img
end

-- centerX: where it hit; groundY: the ground's surface there; kind:
-- what crashed ("gunship" or "boss")
function Wreck:init(centerX, groundY, kind, guaranteed)
    Wreck.super.init(self)
    IMAGE = IMAGE or wreckImage()
    self.tag = "wall"           -- blocks bullets and the player like scenery
    self.isWreck = true
    self.lifeLeft = LIFETIME_FRAMES
    ---@type Meter? shown while the player hotwires it
    self.meter = nil
    -- only some gunship wrecks can be hotwired (Settings "hotwireChance");
    -- those throw off sparks so you can tell
    if Hotwire.allowed(kind or "gunship") and (kind == "boss" or guaranteed or Rngs.wrecks:chance(Settings.get("hotwireChance"))) then
        Crank.watch(self)
        self.hotwire = 0   -- 0..1 toward getting it running
        if kind == "boss" then self.lifeLeft *= 2 end
    end
    self:setImage(IMAGE)
    self:setCenter(0.5, 1)
    self:moveTo(centerX, groundY)
    self:setCollideRect(4, 6, self.width - 8, self.height - 6)
    self:setZIndex(Z.CRATE - 1)
    self:add()

    -- (after add: only sprites in the world can overlap)
    -- landing right on the player would trap them in a wall: then it's
    -- just scenery
    for _, s in ipairs(self:overlappingSprites()) do
        if s.tag == "player" then
            self:clearCollideRect()
            self.tag = "wreck"
        end
    end
end

function Wreck:remove()
    self.expired = true
    Crank.forget(self)
    Wreck.super.remove(self)
end

function Wreck:update()
    if self.hotwire and Hotwire.update(self) then
        self:remove()   -- it flew off with the player in it
        return
    end
    self.lifeLeft -= 1
    if self.hotwire and self.lifeLeft % 20 == 0 and self.lifeLeft > FADE_FRAMES then
        -- sparks: this one can be started
        Effects.impact(self.x + rand(-10, 10), self.y - self.height + rand(4, 10))
    end
    local interval = Debug.game.busy and SMOKE_EVERY * 2 or SMOKE_EVERY
    if self.lifeLeft % interval == 0 and self.lifeLeft > FADE_FRAMES then
        Effects.smoke(self.x + rand(-12, 12), self.y - self.height + 4, rand(3, 6))
    end
    if self.lifeLeft <= 0 then
        if self.meter then self.meter:remove() end
        self:remove()
    elseif self.lifeLeft < FADE_FRAMES then
        self:setVisible(self.lifeLeft % 6 >= 3)
    end
end

-- removed with its hotwire meter (a level change)
function Wreck:destroy()
    if self.meter then self.meter:remove() end
    self:remove()
end
