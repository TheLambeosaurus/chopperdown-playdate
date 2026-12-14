import 'crank'
import 'settings'
local gfx <const> = playdate.graphics
local cos <const>, sin <const>, rad <const> = math.cos, math.sin, math.rad
local min <const>, max <const>, abs <const> = math.min, math.max, math.abs

local HARPOON_IMAGE <const> = Assets.image("images/guns/harpoon")   -- Settings "harpoonLook" new
local MAX_SAG <const> = 10        -- px the line droops while it pays out
local TICK_EVERY <const> = 4      -- px between the twists drawn on the line

-- Rope drawn from the harpoon gun to the spear. Its bounds are kept to the
-- line's bounding box so only that area is redrawn each frame.
--
-- Classic: a thin straight line. New (Settings "harpoonLook"): a twisted
-- line with a white rim that droops while it pays out, pulls taut when the
-- harpoon hooks, and shudders while a hooked helicopter pulls.
class("SpearRope").extends(gfx.sprite)

function SpearRope:init()
    SpearRope.super.init(self)
    self:setCenter(0, 0)
    self:setZIndex(Z.PROJECTILE)
    self.classic = Settings.get("harpoonLook") == "classic"
    self:add()
end

-- sag: px it droops in the middle; shake: px it's jerked sideways
function SpearRope:connect(x1, y1, x2, y2, sag, shake)
    if self.classic then
        local left, top = min(x1, x2), min(y1, y2)
        self.x1, self.y1 = x1 - left, y1 - top
        self.x2, self.y2 = x2 - left, y2 - top
        self:setBounds(left, top, abs(x2 - x1) + 1, abs(y2 - y1) + 1)
        self:markDirty()
        return
    end
    -- a quadratic curve through a point pulled down (and sideways) from the middle
    local dx, dy = x2 - x1, y2 - y1
    local len = math.sqrt(dx * dx + dy * dy)
    local nx, ny = 0, 0
    if len > 0 then nx, ny = -dy / len, dx / len end
    local cx = (x1 + x2) / 2 + nx * (shake or 0) * 2
    local cy = (y1 + y2) / 2 + 2 * (sag or 0) + ny * (shake or 0) * 2
    local n = math.max(3, math.min(40, math.floor(len / 5)))
    -- (the same table refilled every frame: a new one was garbage)
    local pts = self.points or {}
    for i = #pts, (n + 1) * 2 + 1, -1 do pts[i] = nil end
    local left, top, right, bottom = math.huge, math.huge, -math.huge, -math.huge
    for i = 0, n do
        local t = i / n
        local u = 1 - t
        local px = u * u * x1 + 2 * u * t * cx + t * t * x2
        local py = u * u * y1 + 2 * u * t * cy + t * t * y2
        pts[i * 2 + 1], pts[i * 2 + 2] = px, py
        left, top = min(left, px), min(top, py)
        right, bottom = max(right, px), max(bottom, py)
    end
    left, top = math.floor(left) - 2, math.floor(top) - 2
    for i = 1, #pts, 2 do
        pts[i], pts[i + 1] = pts[i] - left, pts[i + 1] - top
    end
    self.points = pts
    self:setBounds(left, top, math.ceil(right) - left + 3, math.ceil(bottom) - top + 3)
    self:markDirty()
end

function SpearRope:draw()
    if self.classic then
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(1)
        gfx.drawLine(self.x1, self.y1, self.x2, self.y2)
        return
    end
    local p = self.points
    if not p then return end
    -- a white rim first, so the line shows on dark scenery too
    gfx.setColor(gfx.kColorWhite)
    gfx.setLineWidth(3)
    for i = 1, #p - 3, 2 do gfx.drawLine(p[i], p[i + 1], p[i + 2], p[i + 3]) end
    gfx.setColor(gfx.kColorBlack)
    gfx.setLineWidth(1)
    local walked = 0
    for i = 1, #p - 3, 2 do
        local x1, y1, x2, y2 = p[i], p[i + 1], p[i + 2], p[i + 3]
        gfx.drawLine(x1, y1, x2, y2)
        -- twists across the line, so it reads as rope
        local sx, sy = x2 - x1, y2 - y1
        local seg = math.sqrt(sx * sx + sy * sy)
        if seg > 0 then
            local ux, uy = sx / seg, sy / seg
            local d = TICK_EVERY - walked % TICK_EVERY
            while d <= seg do
                local tx, ty = x1 + ux * d, y1 + uy * d
                gfx.drawLine(tx - ux - uy, ty - uy + ux, tx + ux + uy, ty + uy - ux)
                d += TICK_EVERY
            end
            walked += seg
        end
    end
end

-- A harpoon on a rope. If it hits the helicopter it hooks on and drags it
-- out of the sky; the rope stays attached until the helicopter explodes.
class("Spear").extends(gfx.sprite)

function Spear:init(gun, x, y, angle, ammo)
    Spear.super.init(self)

    self.gun = gun
    self.ammo = ammo
    self.dx = ammo.speed * cos(rad(angle))
    self.dy = ammo.speed * sin(rad(angle))

    local image = Settings.get("harpoonLook") == "new" and HARPOON_IMAGE or ammo.image
    self:setImage(image)
    self:setZIndex(Z.PROJECTILE)
    self:setRotation(angle)
    self:setCollideRect(0, 0, self.width, self.height)
    -- (x, y) is the muzzle: the spear starts with its tail there
    local half = image:getSize() / 2   -- self.width is the rotated box
    self:moveTo(x + half * cos(rad(angle)), y + half * sin(rad(angle)))
    self:add()

    self.knot,self.live,self.spent=nil,nil,false
    self.rope = SpearRope()
end

function Spear:update()
    local heli = self.hookedHelicopter
    if heli then
        if heli.exploded then
            self:destroy()
            return
        end
        self:moveTo(heli.x + self.hookX, heli.y + self.hookY)
    else
        local _, _, collisions, count = self:moveWithCollisions(self.x + self.dx, self.y + self.dy)
        for i = 1, count do
            local other = collisions[i].other
            if other.tag == "soldier" or other.tag == "bosspart" or other.tag == "jeep" or other.tag == "gunner" then
                other:hit({ammo = {damage = self.ammo.toughDamage or 100}})   -- skewered, no hooking
            elseif other.tag == "helicopter" and self.ammo.toughDamage and other.kind == "hind" then
                -- (the new balance: too heavy to drag down; a hard hit instead)
                other:hit({ammo = {damage = self.ammo.toughDamage, isPlayerShooting = true}})
                Effects.impact(self.x, self.y)
                self:destroy()
                return
            elseif other.tag == "boss" then
                self:destroy()   -- glances off the armour
                return
            elseif other.tag == "helicopter" and other:takeDown("harpoon") then
                local p = Player.current
                if p and not p.vehicle and not p.onGround and math.abs(p.vy) < 45 then
                    BeatMark(self.x, self.y, "double", 8)
                    Music.cue(1046)
                    Mastery.earn("SPEAR",nil,other)
                end
                if p then p.tether,self.hookTick = self,RunClock.frame end
                self.hookedHelicopter = other
                self.hookX, self.hookY = self.x - other.x, self.y - other.y
                self:clearCollideRect()
                break
            elseif other.tag == "wall" then
                self:destroy()
                return
            end
        end
        if isOutOfWorld(self.x, self.y) then
            self:destroy()
            return
        end
    end

    -- the line droops as it pays out, and goes taut once hooked
    local mx, my = self.gun:muzzle()
    if Player.current and Player.current.tether==self and Debug.game.gun~=self.gun then
        mx,my=Player.current.x,Player.current.y-16
    end
    local sag, shake = 0, 0
    if not heli then
        local dx, dy = self.x - mx, self.y - my
        sag = min(MAX_SAG, math.sqrt(dx * dx + dy * dy) * 0.06)
    end
    if self.hookedHelicopter then Duets.knot(self) end
    self.rope:connect(mx, my, self.x, self.y, sag, shake)
end

function Spear:destroy()
    if Player.current and Player.current.tether==self then Player.current.tether=nil end
    if self.knot then self.knot:remove() end
    self.rope:remove()
    self:remove()
end

function Spear:collisionResponse()
    return gfx.sprite.kCollisionTypeOverlap
end
