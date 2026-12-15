import 'effects'
import 'perk_types'
import 'settings'

local gfx <const> = playdate.graphics
local querySprites <const> = gfx.sprite.querySpritesInRect
local cos <const>, sin <const>, rad <const> = math.cos, math.sin, math.rad

-- the player's shots are gone once they're this far off screen (the uzi
-- fires 40 a second: left to cross the whole map, hundreds piled up)
local OFFSCREEN_MARGIN <const> = 60

-- one image per look, shared by every bullet (cheaper than drawing each)
local images = {}
local function bulletImage(w, h, rim, round, color)
    local key = w .. "x" .. h .. "r" .. rim .. (round and "o" or "s") .. tostring(color)
    local img = images[key]
    if img then return img end
    img = gfx.image.new(w, h, gfx.kColorClear)
    gfx.pushContext(img)
        if round then
            if rim > 0 then
                gfx.setColor(gfx.kColorWhite)
                gfx.fillEllipseInRect(0, 0, w, h)
            end
            gfx.setColor(color)
            gfx.fillEllipseInRect(rim, rim, w - rim * 2, h - rim * 2)
        else
            if rim > 0 then
                gfx.setColor(gfx.kColorWhite)
                gfx.fillRect(0, 0, w, h)
            end
            gfx.setColor(color)
            gfx.fillRect(rim, rim, w - rim * 2, h - rim * 2)
        end
    gfx.popContext()
    images[key] = img
    return img
end

-- The new look's tracers (Settings "weaponLook", ammo.tracer): a streak
-- pointing the way the bullet flies, its head the square core and its tail
-- thinning out behind. Drawn once per heading (TRACER_HEADINGS of them) and
-- look, then shared.
local TRACER_HEADINGS <const> = 32
local tracers = {}
local function tracerImage(tracer, angle, rim, grow)
    local index = math.floor(angle / (360 / TRACER_HEADINGS) + 0.5) % TRACER_HEADINGS
    local cache = tracers[tracer]
    if not cache then
        cache = {}
        tracers[tracer] = cache
    end
    local key = index + (rim + grow * 2) * TRACER_HEADINGS
    local t = cache[key]
    if t then return t end
    local a = rad(index * 360 / TRACER_HEADINGS)
    local core = (tracer.core or 3) + grow
    local half = core // 2
    -- the tail's end, from the head
    local ex, ey = -tracer.length * cos(a), -tracer.length * sin(a)
    local pad = half + rim + 1
    local left, top = math.floor(math.min(0, ex)) - pad, math.floor(math.min(0, ey)) - pad
    local w = math.ceil(math.max(0, ex)) + pad - left + 1
    local h = math.ceil(math.max(0, ey)) + pad - top + 1
    local hx, hy = -left, -top   -- the head
    local tx, ty = hx + ex, hy + ey
    local mx, my = hx + ex * 0.5, hy + ey * 0.5
    local img = gfx.image.new(w, h, gfx.kColorClear)
    gfx.pushContext(img)
        if rim > 0 then
            gfx.setColor(gfx.kColorWhite)
            gfx.setLineWidth((core >= 3 and 2 or 1) + rim * 2)
            gfx.drawLine(tx, ty, hx, hy)
            gfx.fillRect(hx - half - rim, hy - half - rim, core + rim * 2, core + rim * 2)
        end
        gfx.setColor(gfx.kColorBlack)
        gfx.setLineWidth(core >= 3 and 2 or 1)
        gfx.drawLine(mx, my, hx, hy)
        gfx.setLineWidth(1)
        ditherBlack(0.5)   -- the far half of the tail, fading
        gfx.drawLine(tx, ty, mx, my)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillRect(hx - half, hy - half, core, core)
    gfx.popContext()
    -- (the head's middle: the middle of its pixel)
    t = {image = img, cx = (hx + 0.5) / w, cy = (hy + 0.5) / h, hx = hx + 0.5, hy = hy + 0.5}
    cache[key] = t
    return t
end

-- A small square that flies in a straight line. Used by both the player's
-- guns and the helicopter's minigun (ammo.isPlayerShooting tells them apart).
-- Spawned at the gun's muzzle.
class("Bullet").extends(gfx.sprite)

local function nearestFirst(hits, x0, y0)
    if #hits > 1 then
        -- nearest first, the way it flew (a wall in front of a helicopter stops it)
        local function dist(s)
            local bx, by, bw, bh = s:getBounds()
            local ddx, ddy = bx + bw / 2 - x0, by + bh / 2 - y0
            return ddx * ddx + ddy * ddy
        end
        table.sort(hits, function(a, b) return dist(a) < dist(b) end)
    end
end

-- Vehicle fire has no individual combo state. A single layer owns its
-- reusable records so each round needs neither a sprite nor a collider.
class("VehicleRounds").extends(gfx.sprite)
local stream
local lastImpactFrame, lastImpactX, lastImpactY
-- Plain pdc builds use the Lua path. The extension only stores pointers
-- to images pinned by the two module-local image caches above.
local reset, append = rawget(_G, "streamReset"), rawget(_G, "streamAppend")
local advance, draw = rawget(_G, "streamAdvance"), rawget(_G, "streamDraw")
local native = reset and append and advance and draw
local record = {batched = true}
local abs <const>, min <const>, floor <const> = math.abs, math.min, math.floor
function VehicleRounds:init()
    VehicleRounds.super.init(self)
    self.live, self.free = {}, {}
    self:setCenter(0,0)
    self:setIgnoresDrawOffset(true)
    self:setSize(DISPLAY_WIDTH, DISPLAY_HEIGHT)
    self:setZIndex(Z.PROJECTILE)
    self:add()
end

function Bullet.resetStream()
    if native then reset() end
    lastImpactFrame = nil
    stream = nil -- Game:newGame has already removed the layer
end

function Bullet.vehicle(x, y, angle, ammo)
    if not stream then stream = VehicleRounds() end
    if native then
        Bullet.init(record, x, y, angle, ammo)
        if not append(x,y,record.dx,record.dy,record.core,record.hx,record.hy,record.born,record.image) then
            Bullet(x, y, angle, ammo)
        end
        return
    end
    local live, free = stream.live, stream.free
    local b = free[#free]
    if b then free[#free] = nil else b = {batched = true} end
    Bullet.init(b, x, y, angle, ammo)
    live[#live + 1] = b
end

-- Vehicle volleys share their appearance. Read the settings once per
-- revision and keep the already-cached image for a plain round.
local styleRevision, streamRim, streamGrow, streamTracers, plainImage
local function initRound(b, x, y, angle, ammo)
    local a = rad(angle)
    b.ammo, b.damageScale = ammo, 1
    b.dx, b.dy = ammo.speed * cos(a), ammo.speed * sin(a)
    b.x, b.y, b.lastX, b.lastY = x, y, x, y
    b.born, b.age = RunClock.frame, 0
    if styleRevision ~= Settings.revision then
        local style = Settings.get("bullets")
        streamRim, streamGrow = style == "classic" and 0 or 1, style == "big" and 1 or 0
        streamTracers = Settings.get("weaponLook") == "new"
        styleRevision, plainImage = Settings.revision, nil
    end
    b.core = 3 + streamGrow
    if ammo.tracer and streamTracers then
        local t = tracerImage(ammo.tracer, angle, streamRim, streamGrow)
        b.image, b.hx, b.hy = t.image, t.hx, t.hy
    else
        local w = b.core + 2 * streamRim
        plainImage = plainImage or bulletImage(w, w, streamRim, false, gfx.kColorBlack)
        b.image, b.hx, b.hy = plainImage, w/2, w/2
    end
end

local function contact(b, x, y)
    local x0, y0, size = b.lastX, b.lastY, b.core
    b.lastX, b.lastY = x, y
    local hits = querySprites(min(x0,x)-size/2, min(y0,y)-size/2, abs(x-x0)+size, abs(y-y0)+size)
    -- A stream crosses its own vehicle, the rider and nearby pickups.
    -- Only sort if two contacts can actually stop it. In that case sort
    -- the original array so equal-distance ordering stays unchanged.
    if #hits > 1 then
        local found = false
        for i=1,#hits do
            local tag = hits[i].tag
            if tag == "wall" or tag == "boss" or Damage.TARGETS[tag] then
                if found then nearestFirst(hits,x0,y0) break end
                found = true
            end
        end
        if not found then return false end
    end
    for i=1,#hits do
        local s = hits[i] --[[@as any]]
        local tag = s.tag
        if tag == "wall" or tag == "boss" or (Damage.TARGETS[tag] and s:hit(b)) then
            -- Coalesce only overlapping puffs from the same tick. Every
            -- contact above still applies its damage in order.
            if not Debug.game.busy or lastImpactFrame ~= RunClock.frame
                or abs(x-lastImpactX) > 8 or abs(y-lastImpactY) > 8 then
                Effects.impact(x,y)
                lastImpactFrame, lastImpactX, lastImpactY = RunClock.frame, x, y
            end
            return true
        end
    end
    return false
end

function VehicleRounds:update()
    local live, free, n = self.live, self.free, 0
    local left = -gfx.getDrawOffset() - OFFSCREEN_MARGIN
    local right = left + DISPLAY_WIDTH + OFFSCREEN_MARGIN * 2
    local frame = RunClock.frame
    if native then
        local x0, y0, x, y, size = advance(frame, math.max(0,left), min(WORLD_MAX_X,right), DISPLAY_HEIGHT)
        while x0 do
            record.lastX, record.lastY, record.x, record.y, record.core = x0, y0, x, y, size
            x0, y0, x, y, size = advance(contact(record, x, y))
        end
        n = y0
    else
        for i=1,#live do
            local b = live[i]
            local gone = false
            if frame ~= b.born then
                local x, y, age = b.x + b.dx, b.y + b.dy, b.age + 1
                b.x, b.y, b.age = x, y, age
                gone = age % 2 == 0 and contact(b,x,y) or age % 4 < 2 and
                    (x < 0 or x > WORLD_MAX_X or y < 0 or y > DISPLAY_HEIGHT or x < left or x > right)
            end
            if gone then
                free[#free+1] = b
            else
                n += 1
                live[n] = b
            end
        end
        for i=#live,n+1,-1 do live[i] = nil end
    end
    if n == 0 then
        self:remove()
        stream = nil
    else
        self:markDirty()
    end
end

function VehicleRounds:draw()
    local g = assert(Debug.game)
    local ox, oy = g.offsetX or 0, g.offsetY or 0
    -- One visible tracer per volley under load. The complete stream
    -- still advances, resolves hits and produces impact feedback.
    if native then draw(ox, oy, g.busy) return end
    local live = self.live
    local shown
    for i=1,#live do
        local b = live[i]
        if not g.busy or b.born ~= shown then
            b.image:draw(floor(b.x + ox - b.hx + 0.5), floor(b.y + oy - b.hy + 0.5))
            shown = b.born
        end
    end
end

function Bullet:init(x, y, angle, ammo, onRemoved)
    if (self --[[@as any]]).batched then return initRound(self, x, y, angle, ammo) end
    Bullet.super.init(self)
    self.pair, self.side, self.volley = nil, nil, nil
    if ammo.chill then self.firedAt = RunClock.frame end

    self.starter, self.burstGun, self.centerPellet = false, nil, nil
    self.tag = "bullet"
    self.ammo = ammo
    self.onRemoved = onRemoved
    self.damageScale = 1   -- set by the gun: charged rail shots hit harder
    self.dx = ammo.speed * cos(rad(angle))
    self.dy = ammo.speed * sin(rad(angle))

    -- Settings "bullets": classic is a bare 3x3 square; outlined adds a
    -- white rim so it reads on dark scenery; big also grows the core.
    -- Settings "enemyShots": enemy bullets round, so they're told apart.
    local w, h = ammo.width or 3, ammo.height or 3
    local look = Settings.get("bullets")
    self.rim = look == "classic" and 0 or 1
    if not ammo.isPlayerShooting and not ammo.width then
        -- the helicopters' shots (Settings "enemyShotSize"): bigger, a thick
        -- white rim, so they're easy to see coming
        w = Settings.get("enemyShotSize")
        h = w
        if w > 3 then self.rim = 2 end
    end
    self.round = not ammo.isPlayerShooting and Settings.get("enemyShots") == "round"
    local grow = look == "big" and 1 or 0
    if ammo.shotArt then
        -- its own picture (the frost cannon's ice ball); all of it hits
        local image = assert(GunArt.shot(ammo.shotArt))
        self:setImage(image)
        self:setCollideRect(0, 0, image:getSize())
    elseif ammo.tracer and Settings.get("weaponLook") == "new" then
        -- a tracer; the same square at its head is what hits
        local t = tracerImage(ammo.tracer, angle, self.rim, grow)
        self:setImage(t.image)
        self:setCenter(t.cx, t.cy)
        self:setCollideRect(t.hx - (w + grow) / 2, t.hy - (h + grow) / 2, w + grow, h + grow)
    else
        self:setImage(bulletImage(w + grow + self.rim * 2, h + grow + self.rim * 2, self.rim, self.round,
            ammo.color or gfx.kColorBlack))
        -- the core is what hits (an enemy shot drawn bigger still hits only
        -- with its middle 3 x 3, so a bigger look isn't harder to dodge)
        local hw, hh = math.min(w, ammo.width or 3), math.min(h, ammo.height or 3)
        self:setCollideRect(self.rim + (w - hw) // 2, self.rim + (h - hh) // 2, hw + grow, hh + grow)
    end
    self:setZIndex(ammo.isPlayerShooting and Z.PROJECTILE or Z.WEATHER + 2)
    -- Bullets do their own swept queries. Keeping them in the collision
    -- index makes every round query and sort the neighbouring rounds.
    self:setCollisionsEnabled(false)
    self:moveTo(x, y)
    self:add()
    -- its hitbox relative to its position (for the query in update)
    local r = self:getCollideRect()
    local bx, by = self:getBounds()
    self.hitRect = {dx = bx + r.x - x, dy = by + r.y - y, w = r.width, h = r.height}
    self.age, self.lastCheckX, self.lastCheckY = 0, x, y
end

function Bullet:isPlayerShooting()
    return self.ammo.isPlayerShooting
end

-- removes the bullet; with `hit`, leaves an impact puff where it stopped
function Bullet:destroy(hit)
    if self.burstGun and not self.connected then self.burstGun.burst = 0 end
    if self.pair and not self.connected then self.pair.lastSide = nil end
    if hit and not self.volley then
        Effects.impact(self.x, self.y)
    end
    if self.onRemoved then
        self.onRemoved()
        self.onRemoved = nil
    end
    self:remove()
end

function Bullet:update()
    local playerShot = self.ammo.isPlayerShooting
    -- enemy bullets slow down during slow-mo, including ones already flying
    local scale = playerShot and 1 or enemyTimeScale()
    -- what it touched on the way: the sprites in the strip it crossed this
    -- frame (one quick query; moveWithCollisions sweeps and resolves each
    -- contact, about 0.5 ms a bullet on the Playdate)
    local x1, y1 = self.x + self.dx * scale, self.y + self.dy * scale
    if self.centerPellet then Duets.center(self.x,self.y,x1,y1) end
    self:moveTo(x1, y1)
    -- every other frame, across both frames' flight (half the lookups:
    -- each bullet's update was half a millisecond on the Playdate)
    self.age += 1
    if self.age % 2 == 1 then
        if self.age % 4 == 1 then self:checkGone() end
        return
    end
    local x0, y0 = self.lastCheckX, self.lastCheckY
    self.lastCheckX, self.lastCheckY = x1, y1
    local cr = self.hitRect
    local left, top = math.min(x0, x1) + cr.dx, math.min(y0, y1) + cr.dy
    local hits = querySprites(left, top, math.abs(x1 - x0) + cr.w, math.abs(y1 - y0) + cr.h)
    -- The query usually includes this sprite. With one other contact
    -- there is no ordering decision and no need to fetch both bounds.
    if #hits > 2 or (#hits == 2 and hits[1] ~= self and hits[2] ~= self) then
        nearestFirst(hits, x0, y0)
    end

    for i = 1, #hits do
        local other = hits[i] --[[@as any]]
        local tag = other ~= self and other.tag
        if tag == "wall" then
            self:destroy(true)
            return
        elseif playerShot and (tag == "helicopter" or tag == "soldier" or tag == "bosspart" or tag == "jeep" or tag == "gunner"
            or tag == "prop") then   -- (props: things in the level you can shoot, like the Bayou's swamp gas)
            local falloff = self.ammo.falloff
            if falloff then
                -- (shotgun pellets: full punch close up, less with range)
                local a = self.age
                self.damageScale = a <= falloff.from and 1
                    or math.max(falloff.least, 1 - (a - falloff.from) / (falloff.to - falloff.from) * (1 - falloff.least))
            end
            if other:hit(self) then
                if self.burstGun and tag ~= "prop" and not other.shielded then
                    self.connected = true
                    if self.burstGun == Debug.game.gun then self.burstGun:connect() end
                end
                if self.pair and tag ~= "prop" and not other.shielded then
                    self.connected = true
                    local gun = self.pair
                    if gun.lastSide == -self.side and RunClock.frame - gun.lastHit <= 15 then
                        gun.pairUntil = RunClock.frame + 9
                        Mastery.earn("UZI",nil,other)
                        local g = assert(Debug.game)
                        g.replyTarget, g.replyUntil = other, RunClock.frame + 60
                        if not g:pinnedIndex() and g.inventory:getCurrentGun().name == "UZI"
                            and not (g.priorCards and g.priorCards.backbeat) and not (g.run.cards and g.run.cards.backbeat) then
                            g.previousGun, g.quickLeft = "MACHINE_GUN", 0
                        end
                    end
                    gun.lastSide, gun.lastHit = self.side, RunClock.frame
                elseif self.starter and Debug.game.replyTarget == other and RunClock.frame <= Debug.game.replyUntil then
                    Debug.game.replyTarget = nil
                    Mastery.earn("backbeat",nil,other)
                elseif self.volley and not other.shielded then
                    local v = self.volley
                    local n = (v.hits[other] or 0) + 1
                    v.hits[other] = n
                    if n == 1 then Effects.impact(self.x, self.y) end
                    if n == v.majority and tag ~= "prop" then
                        v.star = BeatMark(self.x, self.y, "star", 15)
                        v.star.size = 10
                        Mastery.earn("SHOTGUN",nil,other)
                        local g = assert(Debug.game)
                        if g.replyTarget==other and RunClock.frame<=g.replyUntil then
                            g.replyTarget, g.nudgeUntil = nil, RunClock.frame+300
                            Mastery.earn("rimshot",nil,other)
                        end
                    elseif n > v.majority and v.star then
                        v.star.size = math.min(15, 10 + n - v.majority)
                    end
                end
                self:destroy(true)
                return
            end
        elseif playerShot and tag == "boss" then
            self:destroy(true)   -- bounces off the armoured hull
            return
        elseif not playerShot and tag == "player" then
            other:hit(self)
            self:destroy(true)
            return
        elseif not playerShot and tag == "crate" and other.landed and not other.tough then
            other:shatter()   -- helicopters shoot the loot
            self:destroy(true)
            return
        end
    end

    if self.age % 4 == 0 then self:checkGone() end
end

-- out of the world, or (yours) well off screen: gone
function Bullet:checkGone()
    if isOutOfWorld(self.x, self.y) then
        self:destroy(false)
    elseif self.ammo.isPlayerShooting then
        local camX = -gfx.getDrawOffset()
        if self.x < camX - OFFSCREEN_MARGIN or self.x > camX + DISPLAY_WIDTH + OFFSCREEN_MARGIN then
            self:destroy(false)
        end
    end
end

-- a constant, not a function: no Lua call for every sprite it touches
Bullet.collisionResponse = gfx.sprite.kCollisionTypeOverlap
