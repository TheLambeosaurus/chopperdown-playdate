import 'effects'
import 'settings'

local gfx <const> = playdate.graphics
local cos <const>, sin <const>, rad <const> = math.cos, math.sin, math.rad

local RANGE <const> = 460
local FLASH_FRAMES <const> = 6
-- things a rail shot damages, and things that stop it
local TARGETS <const> = {helicopter = true, soldier = true, jeep = true, gunner = true, bosspart = true}
local BLOCKERS <const> = {wall = true, boss = true}

-- The rail gun's beam: a bright flash along the path the shot took,
-- thick at first, then thin, then gone. Its bounds hug the line.
class("RailFlash").extends(gfx.sprite)

function RailFlash:init(x1, y1, x2, y2)
    RailFlash.super.init(self)
    local left, top = math.min(x1, x2) - 3, math.min(y1, y2) - 3
    self.x1, self.y1, self.x2, self.y2 = x1 - left, y1 - top, x2 - left, y2 - top
    self.frame = 0
    self:setCenter(0, 0)
    self:setBounds(left, top, math.abs(x2 - x1) + 7, math.abs(y2 - y1) + 7)
    self:setZIndex(Z.EFFECT)
    self:add()
end

function RailFlash:update()
    self.frame += 1
    if self.frame > FLASH_FRAMES then self:remove() else self:markDirty() end
end

function RailFlash:draw()
    local f = self.frame
    if f <= 2 then
        -- white-hot core with a dark edge so it shows on a white sky
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(5)
        gfx.drawLine(self.x1, self.y1, self.x2, self.y2)
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(3)
        gfx.drawLine(self.x1, self.y1, self.x2, self.y2)
    else
        -- fading: a thinning, dithered trace
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(f <= 4 and 2 or 1)
        ditherBlack(1 - (f - 2) / (FLASH_FRAMES - 1), gfx.image.kDitherTypeBayer4x4)
        gfx.drawLine(self.x1, self.y1, self.x2, self.y2)
    end
    gfx.setLineWidth(1)
end

-- The new look's beam (Settings "weaponLook"): a white-hot bolt that
-- thins out, with a coil spiralling round it as it fades and arcs of
-- lightning crackling along it (different every frame). Drawn into its own
-- image once a frame, not each time the screen behind it redraws.
local BEAM_FRAMES <const> = 10
local BEAM_PAD <const> = 13          -- room round the line for the coil and arcs
local COIL_STEP <const> = 3          -- px along the beam between the coil's dots
local floor <const>, rand <const> = math.floor, math.random

class("RailBeam").extends(gfx.sprite)

function RailBeam:init(x1, y1, x2, y2, hits)
    self.hits = hits or 0
    RailBeam.super.init(self)
    local left, top = floor(math.min(x1, x2)) - BEAM_PAD, floor(math.min(y1, y2)) - BEAM_PAD
    local w = math.ceil(math.abs(x2 - x1)) + BEAM_PAD * 2 + 1
    local h = math.ceil(math.abs(y2 - y1)) + BEAM_PAD * 2 + 1
    self.x1, self.y1, self.x2, self.y2 = x1 - left, y1 - top, x2 - left, y2 - top
    local dx, dy = x2 - x1, y2 - y1
    self.len = math.max(1, math.sqrt(dx * dx + dy * dy))
    self.ux, self.uy = dx / self.len, dy / self.len
    self.frame = 0
    self.image = gfx.image.new(w, h, gfx.kColorClear)
    self:setImage(self.image)
    self:setCenter(0, 0)
    self:moveTo(left, top)
    self:setZIndex(Z.EFFECT)
    self:redraw()
    self:add()
end

function RailBeam:update()
    self.frame += 1
    if self.frame > BEAM_FRAMES then self:remove() else self:redraw() end
end

function RailBeam:redraw()
    self.image:clear(gfx.kColorClear)
    gfx.pushContext(self.image)
        self:render()
    gfx.popContext()
    self:markDirty()
end

-- a point `along` px down the beam, `side` px off it
function RailBeam:at(along, side)
    return self.x1 + self.ux * along - self.uy * side, self.y1 + self.uy * along + self.ux * side
end

function RailBeam:render()
    local f, len = self.frame, self.len
    local x1, y1, x2, y2 = self.x1, self.y1, self.x2, self.y2

    -- the bolt: thick and white-hot with a dark edge, then thinning
    if f <= 6 then
        local outer = f <= 2 and 7 or (f <= 4 and 5 or 3)
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(outer)
        gfx.drawLine(x1, y1, x2, y2)
        gfx.setColor(gfx.kColorWhite)
        gfx.setLineWidth(outer - (f <= 2 and 3 or 2))
        gfx.drawLine(x1, y1, x2, y2)
    end
    gfx.setLineWidth(1)

    -- the coil: a spiral round the beam, widening and breaking up as it fades
    if self.hits > 1 then
        local x, y = self:at(math.min(42, len/2), 0)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillRoundRect(x-10,y-8,20,16,3)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        gfx.setFont(Hud.FONT)
        gfx.drawTextAligned(tostring(self.hits), x, y-7, kTextAlignment.center)
    else
        return
    end
    if Save.get("reduceShake") or playdate.getReduceFlashing() then return end
    if f >= 2 then
        local amp = 3 + f * 0.6
        local gap = f <= 6 and 1 or (f - 5)   -- every dot, then every few
        local n = 0
        for d = 0, len, COIL_STEP do
            n += 1
            if n % gap == 0 then
                local t = d * 0.32 - f * 0.6
                local px, py = self:at(d, amp * math.sin(t))
                if math.cos(t) > 0 then
                    -- the near side: a bold dot with a white edge
                    gfx.setColor(gfx.kColorWhite)
                    gfx.fillRect(px - 2, py - 2, 5, 5)
                    gfx.setColor(gfx.kColorBlack)
                    gfx.fillRect(px - 1, py - 1, 3, 3)
                else
                    gfx.setColor(gfx.kColorBlack)
                    gfx.fillRect(px, py, 2, 2)
                end
            end
        end
    end

    -- arcs of lightning crackling along it, new ones every frame
    if f <= 7 then
        local arcs = f <= 3 and 3 or 1
        for _ = 1, arcs do
            local d = rand() * len * 0.8
            local stop = math.min(len, d + 20 + rand() * 40)
            local px, py = self:at(d, 0)
            while d < stop do
                d = math.min(stop, d + 4 + rand() * 6)
                local qx, qy = self:at(d, (rand() * 2 - 1) * (3 + f * 0.6))
                gfx.setColor(gfx.kColorWhite)
                gfx.drawLine(px + 1, py + 1, qx + 1, qy + 1)
                gfx.setColor(gfx.kColorBlack)
                gfx.drawLine(px, py, qx, qy)
                px, py = qx, qy
            end
        end
    end
end

-- Fires an instant rail shot from (x, y): it hits the first target along
-- the line (a helicopter it can't damage any more is passed through),
-- stopped by walls and armour. Returns what it hit, if anything.
function RailShot(x, y, angle, ammo, damageScale, preview)
    local count = 0
    local x2, y2 = x + RANGE * cos(rad(angle)), y + RANGE * sin(rad(angle))
    local hits = gfx.sprite.querySpriteInfoAlongLine(x, y, x2, y2) --[[@as SpriteLineHit[] ]]
    table.sort(hits, function(a, b) return a.ti1 < b.ti1 end)
    local endX, endY, hitSprite = x2, y2, nil
    for _, info in ipairs(hits) do
        local s = info.sprite
        local tag = s.tag
        if BLOCKERS[tag] then
            if preview then break end
            endX, endY = info.entryPoint.x, info.entryPoint.y
            Effects.impact(endX, endY)
            break
        elseif preview then
            local obj = s --[[@as any]]
            if TARGETS[tag] and not obj.dead and not obj.shielded and obj.phase ~= "crash" and (obj.health or 1) > 0 then
                count += 1
                hitSprite = hitSprite or s
                if not ammo.pierce or count == 2 then break end
            end
        elseif TARGETS[tag] and (s --[[@as Hittable]]):hit({ammo = ammo, damageScale = damageScale}) then
            endX, endY = info.entryPoint.x, info.entryPoint.y
            Effects.impact(endX, endY)
            if not (s --[[@as any]]).shielded then count += 1 end
            hitSprite = hitSprite or s
            -- (the new balance: it goes on through everything in the line)
            if not ammo.pierce then break end
            endX, endY = x2, y2
        end
    end
    if preview then return hitSprite, count end
    MapWeapons.crossing(x,y,endX,endY,true)
    if count >= 2 then Mastery.earn("RAIL",nil,hitSprite) end
    if Settings.get("weaponLook") == "new" then
        RailBeam(x, y, endX, endY, count)
    else
        RailFlash(x, y, endX, endY)
    end
    return hitSprite
end
