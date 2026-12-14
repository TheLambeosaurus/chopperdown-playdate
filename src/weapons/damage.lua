-- Hurting enemies from anything that isn't a plain bullet: blasts that hit
-- everything round them, the map weapons' beams, flames and lightning, and
-- burning (a few seconds of damage after the flamethrower or the mortar's
-- fire). Every enemy takes a hit the same way, target:hit(shot), with
-- shot.ammo.damage; these build that shot.

import 'effects'

local gfx <const> = playdate.graphics
local querySprites <const> = gfx.sprite.querySpritesInRect
local sqrt <const> = math.sqrt

Damage = {}

-- what the player's weapons can hurt (the boss's hull, "boss", is armour)
Damage.TARGETS = {helicopter = true, soldier = true, jeep = true, gunner = true, bosspart = true, prop = true}

-- the middle of a sprite
function Damage.center(s)
    local x, y, w, h = s:getBounds()
    return x + w / 2, y + h / 2
end

-- target takes `amount` damage. extra: fields for the shot's ammo
-- (freezeFrames, chill, kind). Returns what target:hit returns (false: it
-- was already going down).
function Damage.hit(target, amount, extra)
    local ammo = {damage = amount, isPlayerShooting = true}
    if extra then for k, v in pairs(extra) do ammo[k] = v end end
    return (target --[[@as any]]):hit({ammo = ammo, damageScale = 1, x = target.x, y = target.y})
end

-- how far each target found by the last Damage.near was from its point
Damage.distance = setmetatable({}, {__mode = "k"})

-- the targets within r of (x, y) (their middles), nearest first
function Damage.near(x, y, r, list)
    list = list or {}
    for i = #list, 1, -1 do list[i] = nil end
    local found = querySprites(x - r, y - r, r * 2, r * 2)
    for i = 1, #found do
        local s = found[i]
        local obj = s --[[@as any]]
        if Damage.TARGETS[s.tag] and obj.phase ~= "crash" and not obj.exploded and not obj.shielded
            and not obj.dead and (obj.health or 1) > 0 then
            local cx, cy = Damage.center(s)
            local d = sqrt((cx - x) ^ 2 + (cy - y) ^ 2)
            if d <= r then
                Damage.distance[s] = d
                list[#list + 1] = s
            end
        end
    end
    local dist = Damage.distance
    table.sort(list, function(a, b) return dist[a] < dist[b] end)
    return list
end

-- A blast: everything within radius takes damage, less towards the edge
-- (full at the middle, half at the rim). `except`: one already hit
-- directly. (The new weapon balance: Settings "weaponBalance".)
function Damage.area(x, y, radius, amount, except, rocket)
    local hits, finishes, contact, finish = 0, 0, nil, nil
    for _, s in ipairs(Damage.near(x, y, radius)) do
        if s ~= except then
            local falloff = 1 - 0.5 * (Damage.distance[s] / radius)
            if Damage.hit(s, amount * falloff, {kind="splash"}) and s.tag ~= "prop" then
                hits += 1
                if rocket then Duets.splash(s) end
                contact = s
                if Damage.finished(s) then
                    finishes += 1
                    finish = s
                end
            end
        end
    end
    return hits, finishes, contact, finish
end

function Damage.finished(s)
    return s and s.tag ~= "prop" and (s.dead or s.phase == "crash" or (s.health or 1) <= 0)
end

-- ------------------------------------------------------------- burning

local BURN_EVERY <const> = 10    -- frames between burns
local BURN_DAMAGE <const> = 3    -- each one (9 a second)

local burning = {}   -- target -> frames left

-- sets target burning for `frames` (or longer, if it's burning already)
function Damage.burn(target, frames, map)
    if not Damage.TARGETS[target.tag] then return end
    target.burnMap = map
    burning[target] = math.max(burning[target] or 0, frames)
end

function Damage.isBurning(target)
    return (burning[target] or 0) > 0
end

-- each frame (Game:update): the burning take their damage, and smoke
local done = {}
function Damage.update()
    local n = 0
    for target, left in pairs(burning) do
        left -= 1
        local gone = target.exploded or target.dead or left <= 0 or target.phase == "crash"
        if gone then
            n += 1
            done[n] = target
        else
            burning[target] = left
            if left % BURN_EVERY == 0 then
                local x, y = Damage.center(target)
                Effects.smoke(x + math.random(-6, 6), y - 4, 2, 4)
                Damage.hit(target, BURN_DAMAGE, {kind = "burn"})
            end
        end
    end
    for i = 1, n do
        burning[done[i]] = nil
        done[i] = nil
    end
end

-- a new game: nothing burns
function Damage.reset()
    for k in pairs(burning) do burning[k] = nil end
end
