-- The weather for the current wave: clear, rain, snow, ash or fog. Each is an
-- overlay sprite in screen coordinates (it ignores the camera).
--
-- Dithers use ditherBlack(coverage) from utils: 0 clear, 1 solid.

import 'crank'
import 'settings'

local gfx <const> = playdate.graphics
local rand <const>, floor <const> = math.random, math.floor
local sin <const> = math.sin

-- A single scrolling mask. Paint the wraparound copies once so the sprite
-- compositor clips to the viewport in one pass, even during camera shake.
local layers = {}
local W,H = DISPLAY_WIDTH, DISPLAY_HEIGHT - Hud.HEIGHT
local function weather(kind)
    if layers[kind] then return layers[kind] end
    local img = gfx.image.new(W*2,H*2,gfx.kColorClear)
    gfx.pushContext(img)
    gfx.setColor(kind=="rain" and gfx.kColorBlack or gfx.kColorWhite)
    for i=1,2 do
        for _=1,kind=="rain" and 18 or 20 do
            local x,y=rand(5,W-5),rand(3,H-13)
            for dx=0,W,W do
                for dy=0,H,H do
                    local px,py=x+dx,y+dy
                    if kind=="rain" then
                        gfx.drawLine(px,py,px-2-i,py+6+3*i)
                    elseif kind=="ash" then
                        gfx.fillRect(px,py,i,1)
                        if i==2 then gfx.fillRect(px+1,py+1,1,1) end
                    elseif i==2 then
                        gfx.fillRect(px-2,py,5,1)
                        gfx.fillRect(px,py-2,1,5)
                    else
                        gfx.fillRect(px,py,1,1)
                    end
                end
            end
        end
    end
    gfx.popContext()
    layers[kind]=img
    return img
end

class("RainOverlay").extends(gfx.sprite)
class("SnowOverlay").extends(gfx.sprite)
local function setup(s,kind)
    s.frame=0
    s:setIgnoresDrawOffset(true)
    s:setCenter(0,0)
    s:setImage(weather(kind))
    if kind~="rain" then s:setImageDrawMode(gfx.kDrawModeXOR) end
    s:moveTo(0,0)
    s:setZIndex(Z.WEATHER)
    s:add()
end
function RainOverlay:init()
    RainOverlay.super.init(self)
    setup(self,"rain")
end
function SnowOverlay:init(ash)
    SnowOverlay.super.init(self)
    self.ash = ash
    setup(self,ash and "ash" or "snow")
end
function RainOverlay:update()
    self.frame += 1
    self:moveTo(-((3*self.frame)%W), (10*self.frame)%H-H)
end
function SnowOverlay:update()
    self.frame += 1
    local t=self.frame
    self:moveTo(floor(sin(t/26)*9-t*0.16)%W-W, floor(self.ash and t*0.65 or t*1.2)%H-H)
end

-- ------------------------------------------------------------ fog

-- The Bayou's fog: a white haze over everything but a clear patch round
-- you, so helicopters loom out of it. One image, drawn once, slid along to
-- keep the clear patch on the player.
local FOG_W <const>, FOG_H <const> = DISPLAY_WIDTH * 2, DISPLAY_HEIGHT * 2
local FOG_CLEAR_W <const>, FOG_CLEAR_H <const> = 200, 150

local fogImage = nil
local function makeFog()
    local img = gfx.image.new(FOG_W, FOG_H, gfx.kColorClear)
    local cx, cy = FOG_W // 2, FOG_H // 2
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorWhite)
        ditherBlack(0.6, gfx.image.kDitherTypeBayer8x8)
        gfx.fillRect(0, 0, FOG_W, FOG_H)
        -- the clear patch, thinning to it through a ring of lighter haze
        gfx.setColor(gfx.kColorClear)
        gfx.fillEllipseInRect(cx - FOG_CLEAR_W * 0.75, cy - FOG_CLEAR_H * 0.75, FOG_CLEAR_W * 1.5, FOG_CLEAR_H * 1.5)
        gfx.setColor(gfx.kColorWhite)
        ditherBlack(0.3, gfx.image.kDitherTypeBayer8x8)
        gfx.fillEllipseInRect(cx - FOG_CLEAR_W * 0.75, cy - FOG_CLEAR_H * 0.75, FOG_CLEAR_W * 1.5, FOG_CLEAR_H * 1.5)
        gfx.setColor(gfx.kColorClear)
        gfx.fillEllipseInRect(cx - FOG_CLEAR_W / 2, cy - FOG_CLEAR_H / 2, FOG_CLEAR_W, FOG_CLEAR_H)
    gfx.popContext()
    return img
end

class("FogOverlay").extends(gfx.sprite)

function FogOverlay:init()
    fogImage = fogImage or makeFog()
    FogOverlay.super.init(self, fogImage)
    self:setIgnoresDrawOffset(true)
    self:setZIndex(Z.WEATHER)
    self:setClipRect(0, 0, DISPLAY_WIDTH, DISPLAY_HEIGHT - Hud.HEIGHT)
    self:add()
    self:update()
end

function FogOverlay:update()
    local p = Player.current
    local ox, oy = gfx.getDrawOffset()
    local x = p and p.position.x + ox or DISPLAY_WIDTH / 2
    local y = p and p.position.y - 20 + oy or DISPLAY_HEIGHT / 2
    x, y = math.floor(x / 2) * 2, math.floor(y / 2) * 2   -- (even: the dither stays put)
    if x ~= self.x or y ~= self.y then self:moveTo(x, y) end
end

-- ------------------------------------------------------------------- sky

class("Sky").extends()

function Sky:init()
    Sky.super.init(self)
    self.kind = "clear"
end

function Sky:set(kind)
    if kind == self.kind then return end
    if self.overlay then self.overlay:remove() end
    self.overlay = nil
    self.thinned = false
    self.kind = kind
    if kind == "rain" then
        self.overlay = RainOverlay()
    elseif kind == "snow" then
        self.overlay = SnowOverlay()
    elseif kind == "ash" then
        self.overlay = SnowOverlay(true)
    elseif kind == "fog" then
        self.overlay = FogOverlay()
    end
end

-- Drop the full-screen precipitation layer during sustained heavy
-- action. Fog affects visibility and always tracks the player.
function Sky:update(heavy)
    if not self.overlay or self.kind == "fog" or self.thinned == heavy then return end
    self.thinned = heavy
    self.overlay:setVisible(not heavy)
    self.overlay:setUpdatesEnabled(not heavy)
end
