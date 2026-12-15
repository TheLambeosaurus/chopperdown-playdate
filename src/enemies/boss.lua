import 'effects'
import 'helicopter/bomb'
import 'helicopter/wreck'

local gfx <const> = playdate.graphics
local abs <const>, min <const>, max <const>, rand <const> = math.abs, math.min, math.max, math.random
local sin <const>, cos <const>, rad <const>, floor <const> = math.sin, math.cos, math.rad, math.floor

-- The boss, every 5 waves: a twin-rotor heavy gunship, armoured all over
-- its hull. Its weak points hang underneath, where your shots come from:
--   the chin turret   sweeps bursts of bullets across you
--   two rocket pods   each fires a pair of slow rockets that home in a little
--   the core          behind an armoured belly hatch; once the other three
--                     are wrecked the hatch blows open, and it gets angry:
--                     lower, faster, charging past and dropping bombs. Shoot
--                     the core to bring it down.
-- Each attack is telegraphed: the part flashes before it fires. Wrecked
-- parts stay on the hull, broken and smoking. It plays the same role as
-- Helicopter in Game (phase, exploded, aimPoint, onDowned, destroy, ...).
-- Another design (BossDesigns, e.g. the battleship on the water) swaps the
-- hull, the weak points and their attacks, and how it comes and goes.

local W <const>, H <const> = 200, 96     -- the art, rotors and all
local HOVER_Y <const> = 14               -- its top edge while fighting (the rotors clear the bar)
local RAGE_Y <const> = 40                -- lower once the core's out
local ENTER_FRAMES <const> = 90
local FOLLOW_EASE <const>, RAGE_EASE <const> = 0.02, 0.035
local CHARGE_EVERY <const> = 240         -- frames between charges, enraged
local CHARGE_FRAMES <const> = 50
local CRASH_GRAVITY <const> = 0.25
local WARN_FRAMES <const> = 20           -- a part flashes this long before it fires
local BAR_FONT <const> = gfx.font.new("fonts/Roobert-9-Mono-Condensed")

-- the hull's collide rect: everything above the weak points
local HULL <const> = {8, 28, 184, 42}

-- Weak points, facing left: where they hang (x, y, w, h), health, attack
local PARTS <const> = {
    {name = "turret", x = 22, y = 70, w = 24, h = 17, health = 80, attack = "sweep", every = 85, first = 50},
    {name = "frontPod", x = 62, y = 71, w = 32, h = 17, health = 90, attack = "rockets", every = 120, first = 80},
    {name = "rearPod", x = 112, y = 71, w = 32, h = 17, health = 90, attack = "rockets", every = 120, first = 140},
    {name = "core", x = 94, y = 70, w = 18, h = 20, health = 140, attack = "bombs", every = 45, first = 30,
        shielded = true},
}
local SWEEP <const> = {source = "Boss", damage = 5, speed = 3.2, isPlayerShooting = false}
local SWEEP_SHOTS <const>, SWEEP_GAP <const>, SWEEP_ARC <const> = 6, 3, 50

-- ------------------------------------------------------------------ art

local function black() gfx.setColor(gfx.kColorBlack) end
local function white() gfx.setColor(gfx.kColorWhite) end

-- a rotor seen from the side, spinning: two blades foreshortened by the
-- angle they're at, over a faint blur of the disc
local function rotor(cx, cy, reach, frame)
    black()
    ditherBlack(0.2)
    gfx.fillEllipseInRect(cx - reach, cy - 2, reach * 2, 5)
    black()
    local a = frame * math.pi / 4
    for _, off in ipairs({0, math.pi / 2}) do
        local l = floor(reach * abs(cos(a + off)))
        gfx.fillRect(cx - l, cy - 1, l * 2, 2)
    end
    gfx.fillRect(cx - 3, cy - 2, 6, 4)           -- the hub
end

local hullFrames = nil
local function hullImages()
    if hullFrames then return hullFrames end
    hullFrames = {}
    for f = 1, 4 do
        local img = gfx.image.new(W, H, gfx.kColorClear)
        gfx.pushContext(img)
            -- rotor masts
            black()
            gfx.fillRect(53, 14, 6, 18)
            gfx.fillRect(147, 10, 6, 20)
            -- the hull: a long armoured body, nose left, tail ramp right
            local hull = playdate.geometry.polygon.new(4, 52, 12, 38, 30, 31, 60, 29, 140, 28, 168, 24, 186, 12,
                196, 12, 194, 30, 198, 46, 186, 66, 160, 72, 44, 72, 16, 66)
            hull:close()
            white()
            gfx.fillPolygon(hull)
            black()
            ditherBlack(0.45, gfx.image.kDitherTypeBayer8x8)
            gfx.fillRect(10, 54, 186, 20)            -- the dark underbelly
            black()
            ditherBlack(0.2, gfx.image.kDitherTypeBayer8x8)
            gfx.fillRect(40, 30, 140, 8)             -- shading along the top
            black()
            gfx.setLineWidth(2)
            gfx.drawPolygon(hull)
            gfx.setLineWidth(1)
            -- armour plates and rivets
            for x = 46, 170, 22 do
                gfx.drawLine(x, 30, x, 70)
                for y = 34, 66, 8 do gfx.drawPixel(x + 3, y) end
            end
            gfx.drawLine(20, 54, 194, 54)
            -- the cockpit: dark glass with a glint
            gfx.fillPolygon(8, 50, 15, 39, 34, 34, 38, 48)
            white()
            gfx.drawLine(16, 42, 24, 38)
            gfx.drawLine(18, 45, 22, 43)
            -- the emblem: a white star on a black roundel
            black()
            gfx.fillCircleAtPoint(116, 44, 8)
            white()
            gfx.fillPolygon(116, 37, 118, 42, 123, 42, 119, 45, 121, 50, 116, 47, 111, 50, 113, 45, 109, 42, 114, 42)
            -- engine intakes under the rotors, exhaust at the tail
            black()
            gfx.fillEllipseInRect(60, 32, 14, 6)
            gfx.fillEllipseInRect(154, 30, 14, 6)
            gfx.fillRect(188, 46, 8, 4)
            -- the stub wing the pods hang from
            gfx.fillRect(60, 64, 86, 5)
            -- tail number
            white()
            gfx.fillRect(170, 36, 14, 7)
            black()
            gfx.drawRect(170, 36, 14, 7)
            gfx.drawLine(173, 38, 173, 41)
            gfx.drawLine(176, 38, 180, 38)
            gfx.drawLine(180, 38, 176, 41)
            gfx.drawLine(176, 41, 180, 41)
            -- the rotors, spinning
            rotor(56, 12, 64, f)
            rotor(150, 8, 58, f + 1)
        gfx.popContext()
        hullFrames[f] = img
    end
    return hullFrames
end

-- a rocket pod: a drum of tubes, nose left. state: "ok", "warn", "dead"
local function drawPod(w, h, state)
    if state == "dead" then
        black()
        gfx.fillRect(w // 2 - 3, 0, 6, 5)                        -- the pylon, snapped
        gfx.fillPolygon(4, 6, w - 6, 5, w - 2, 12, w // 2, 9, 8, 14)   -- a torn stub
        white()
        gfx.drawLine(10, 9, 16, 8)
        return
    end
    black()
    gfx.fillRect(w // 2 - 3, 0, 6, 4)                            -- pylon
    local fill = state == "warn" and gfx.kColorBlack or gfx.kColorWhite
    gfx.setColor(fill)
    gfx.fillRoundRect(1, 3, w - 2, h - 4, 6)
    black()
    gfx.drawRoundRect(1, 3, w - 2, h - 4, 6)
    gfx.setColor(state == "warn" and gfx.kColorWhite or gfx.kColorBlack)
    for i = 0, 2 do gfx.fillCircleAtPoint(6, 6 + i * 3.5, 1.5) end   -- the tubes' mouths
    gfx.drawLine(w - 10, 4, w - 10, h - 2)                   -- bands
    gfx.drawLine(w - 16, 4, w - 16, h - 2)
end

-- the chin turret: a ball with twin barrels angled down and forward
local function drawTurret(w, h, state)
    if state == "dead" then
        black()
        gfx.fillPolygon(2, 0, w - 2, 0, w - 6, 6, 4, 8)
        gfx.drawLine(6, 8, 2, 13)                                   -- a bent barrel
        return
    end
    local fill = state == "warn" and gfx.kColorBlack or gfx.kColorWhite
    black()
    gfx.fillRect(4, 0, w - 8, 4)                                    -- the mount
    gfx.setColor(fill)
    gfx.fillEllipseInRect(4, 1, w - 8, 12)
    black()
    gfx.drawEllipseInRect(4, 1, w - 8, 12)
    gfx.setLineWidth(2)
    gfx.drawLine(8, 9, 1, 15)                                       -- barrels
    gfx.drawLine(11, 10, 5, 16)
    gfx.setLineWidth(1)
    gfx.setColor(state == "warn" and gfx.kColorWhite or gfx.kColorBlack)
    gfx.fillRect(w // 2, 5, 3, 3)                                    -- the sight
end

-- the core: an armoured hatch, or (open) a glowing heart. state: "ok"
-- (shut), "open", "glow" (its pulse), "warn", "dead"
local function drawCore(w, h, state)
    if state == "ok" then
        black()
        gfx.fillRect(0, 0, w, 6)
        white()
        gfx.drawLine(2, 2, w - 3, 2)
        black()
        gfx.drawPixel(3, 4)
        gfx.drawPixel(w - 4, 4)
        return
    end
    if state == "dead" then
        black()
        gfx.fillRect(0, 0, w, 4)
        gfx.drawLine(3, 4, 1, 10)                                -- the hatch hanging off
        gfx.drawLine(w - 3, 4, w, 12)
        return
    end
    black()
    gfx.fillRect(0, 0, w, 5)
    gfx.drawLine(1, 5, 0, 10)                                    -- the hatch doors, blown open
    gfx.drawLine(w - 2, 5, w - 1, 10)
    gfx.fillCircleAtPoint(w / 2, h / 2 + 2, w / 2)
    white()
    local r = state == "glow" and w / 2 - 2 or w / 2 - 4
    if state == "warn" then r = w / 2 - 1 end
    gfx.fillCircleAtPoint(w / 2, h / 2 + 2, r)
    black()
    gfx.drawCircleAtPoint(w / 2, h / 2 + 2, max(r - 3, 1))
    gfx.fillRect(w / 2 - 1, h / 2 + 1, 3, 3)
end

local DRAWERS <const> = {turret = drawTurret, frontPod = drawPod, rearPod = drawPod, core = drawCore}
local partCache = {}
-- (a part def can bring its own `draw` and cache `key`)
local function partImage(def, state)
    local key = (def.key or def.name) .. state
    if not partCache[key] then
        local img = gfx.image.new(def.w, def.h, gfx.kColorClear)
        local draw = def.draw or DRAWERS[def.name]
        gfx.pushContext(img)
            draw(def.w, def.h, state)
        gfx.popContext()
        partCache[key] = img
    end
    return partCache[key]
end

-- ---------------------------------------------------------- enemy rocket

local ROCKET_DAMAGE <const> = 10
local ROCKET_RADIUS <const> = 22
local rocketFrames = nil
local function rocketImages()
    if rocketFrames then return rocketFrames end
    rocketFrames = {}
    for f = 1, 2 do
        local img = gfx.image.new(18, 9, gfx.kColorClear)
        gfx.pushContext(img)
            white()
            gfx.fillRoundRect(5, 1, 12, 7, 3)
            black()
            gfx.drawRoundRect(5, 1, 12, 7, 3)
            gfx.fillRect(13, 3, 3, 3)                           -- the warhead
            gfx.drawLine(6, 0, 8, 2)                            -- fins
            gfx.drawLine(6, 8, 8, 6)
            -- the exhaust, flickering
            black()
            ditherBlack(0.5)
            gfx.fillEllipseInRect(f == 1 and 0 or 2, 2, f == 1 and 6 or 4, 5)
            black()
        gfx.popContext()
        rocketFrames[f] = img
    end
    return rocketFrames
end

-- A slow rocket from a pod: aimed at you, turning a little toward you for
-- its first second, then flying straight. Blows up on the ground or on you.
class("BossRocket").extends(gfx.sprite)

function BossRocket:init(x, y, angle)
    BossRocket.super.init(self)
    self.tag = "bossrocket"
    self.angle, self.speed, self.age = angle, 1.6, 0
    self.frames = rocketImages()
    self.facing = nil
    self:setZIndex(Z.WEATHER + 2)
    self:setCollideRect(4, 1, 12, 7)
    self:moveTo(x, y)
    self:show()
    self:add()
end

-- the image for its heading (snapped to 15 degrees, each rotated once:
-- rotating is costly)
local rotated = {}
function BossRocket:show()
    local snapped = floor(self.angle / 15 + 0.5) * 15 % 360
    local frame = (self.age // 3) % 2 + 1
    local key = snapped * 10 + frame
    if key ~= self.facing then
        self.facing = key
        rotated[key] = rotated[key] or self.frames[frame]:rotatedImage(snapped)
        self:setImage(rotated[key])
    end
end

function BossRocket:update()
    local scale = enemyTimeScale()
    if scale == 0 then return end
    self.age += 1
    local player = Player.current
    if player and self.age < 30 then
        local want = angleTo(self.x, self.y, player.position.x, player.position.y - 12)
        local d = (want - self.angle + 540) % 360 - 180
        self.angle += clamp(d, -2, 2) * scale
    end
    self.speed = min(self.speed * 1.03, 4.5)
    local v = self.speed * scale
    local _, _, collisions, count = self:moveWithCollisions(self.x + cos(rad(self.angle)) * v,
        self.y + sin(rad(self.angle)) * v)
    for i = 1, count do
        local tag = collisions[i].other.tag
        if tag == "wall" or tag == "player" then
            self:explode()
            return
        end
    end
    if self.y > DISPLAY_HEIGHT or isOutOfWorld(self.x, max(self.y, 0)) or self.age > 300 then
        self:remove()
        return
    end
    self:show()
end

function BossRocket:explode()
    Effects.blast(self.x, self.y, 12)
    Sfx.smallBlast()
    local r = ROCKET_RADIUS
    for _, s in ipairs(gfx.sprite.querySpritesInRect(self.x - r, self.y - r, r * 2, r * 2)) do
        if s.tag == "player" then
            (s --[[@as Player]]):hit({ammo = {source = "Rocket", damage = ROCKET_DAMAGE}})
        end
    end
    self:remove()
end

BossRocket.collisionResponse = gfx.sprite.kCollisionTypeOverlap

-- ------------------------------------------------------------- weak point

-- One weak point: drawn on the hull (intact, flashing a warning, open or
-- wrecked) and its own hit box. Shots that hit it call Boss:hitPart.
class("BossPart").extends(gfx.sprite)

-- Draw the ice diamond once. A partially offscreen countdown can clip
-- the two triangles independently at the LCD edge.
local iceDiamond = gfx.image.new(8,10,gfx.kColorClear)
gfx.pushContext(iceDiamond)
    gfx.setColor(gfx.kColorWhite)
    gfx.fillTriangle(1,5,4,1,7,5)
    gfx.fillTriangle(1,5,4,9,7,5)
gfx.popContext()

-- Share the four countdown shapes. The dent and ice line can still
-- change between the hull update and drawing, after a late hit.
local countdown = {}
for beats=0,3 do
    local img = gfx.image.new(28,12,gfx.kColorClear)
    gfx.pushContext(img)
    gfx.setColor(gfx.kColorBlack)
    gfx.fillRoundRect(0,0,28,12,4)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawRoundRect(0,0,28,12,4)
    for i=1,beats do gfx.fillRect(6*i-3,3,4,6) end
    gfx.popContext()
    countdown[beats] = img
end

function BossPart:init(boss, def)
    BossPart.super.init(self)
    self:setUpdatesEnabled(false) -- placed and animated by the hull
    self.boss, self.def = boss, def
    self.tag = "bosspart"
    self.dent,self.iceUntil=nil,nil
    self.count = gfx.sprite.new()
    self.count:setSize(28,12)
    self.count:setUpdatesEnabled(false)
    self.count:setZIndex(Z.HELICOPTER+3)
    self.count.draw = function()
        local beats=math.ceil(self.warn*3/WARN_FRAMES)
        countdown[beats]:draw(0,0)
        gfx.setColor(gfx.kColorWhite)
        if self.dent and self.dent>=RunClock.frame then gfx.drawLine(15,3,23,9) end
        if (self.iceUntil or -1)>=RunClock.frame then
            iceDiamond:draw(20,1)
            gfx.drawLine(2,10,2+(self.iceUntil-RunClock.frame)*18//90,10)
        end
    end
    self.count:setVisible(false)
    self.count:add()
    self.name = def.name
    self.health, self.maxHealth = def.health, def.health
    self.shielded = def.shielded or false
    self.cooldown = def.first
    self.warn = 0              -- frames of warning left before it fires
    self.firing = 0            -- shots left in a sweep
    self.state = nil
    self:setCenter(0, 0)
    self:setZIndex(Z.HELICOPTER + 1)
    self:setImage(partImage(def, "ok"))
    self:setCollideRect(0, 0, def.w, def.h)
    self:add()
end

function BossPart:isAlive()
    return self.health > 0
end

function BossPart:center()
    return self.x + self.def.w / 2, self.y + self.def.h / 2
end

function BossPart:hit(shot)
    return self.boss:hitPart(self, shot)
end

-- shows the part as it is now
function BossPart:look(frame, facingLeft)
    local state = "ok"
    if not self:isAlive() then
        state = "dead"
    elseif self.boss.focusPart == self and self.boss.focusLeft > 0 and (self.boss.focusLeft // 4) % 2 == 0 then
        state = "warn"
    elseif self.warn > 0 and (self.warn // 3) % 2 == 0 then
        state = "warn"
    elseif self.name == "core" and not self.shielded then
        state = (frame // 8) % 2 == 0 and "glow" or "open"
    end
    if state ~= self.state or facingLeft ~= self.poseLeft then
        if self.lit ~= (state == "warn") then
            self.lit = state == "warn"
            -- During a countdown the bar already shows the beat count.
            -- Only the world sprite flashes between those beats.
            if self.warn <= 0 and self.boss.bar then self.boss.bar:refresh() end
        end
        self.state, self.poseLeft = state, facingLeft
        self:setImage(partImage(self.def, state), facingLeft and gfx.kImageUnflipped or gfx.kImageFlippedX)
    end
end

function BossPart:collisionResponse()
    return gfx.sprite.kCollisionTypeOverlap
end

function BossPart:destroy()
    self.count:remove()
    self:remove()
end

-- --------------------------------------------------------------- boss bar

-- "BOSS", a bar of the weak points' health left, and a pip for each one
-- (filled while it's standing). Redrawn only when a part's hit.
class("BossBar").extends(gfx.sprite)

function BossBar:init(boss)
    BossBar.super.init(self)
    self.boss = boss
    self.image = gfx.image.new(DISPLAY_WIDTH - 40, 14, gfx.kColorClear)
    self:setImage(self.image)
    self:setIgnoresDrawOffset(true)
    self:setCenter(0, 0)
    self:moveTo(20, 4)
    self:setZIndex(Z.HUD)
    self:setUpdatesEnabled(false)
    self.order = table.shallowcopy(boss.parts)
    self:add()
    self:refresh()
end

function BossBar:refresh()
    local total, left = 0, 0
    for _, p in ipairs(self.boss.parts) do
        total += p.maxHealth
        left += max(p.health, 0)
    end
    local w, h = self.image:getSize()
    self.image:clear(gfx.kColorClear)
    gfx.pushContext(self.image)
        black()
        gfx.fillRect(0, 0, w, h)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        gfx.setFont(BAR_FONT)
        gfx.drawText(self.boss.rest and "REST" or "BOSS", 4, 0)
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
        white()
        local beats = 0
        for _,p in ipairs(self.boss.parts) do
            if p.warn>0 then beats = math.max(beats, math.ceil(p.warn*3/WARN_FRAMES)) end
        end
        -- The conductor changes pose on each count even with sound off.
        local img = Creatures.image(Bands.get().members[1], beats%2+3)
        local iw,ih = img:getSize()
        local scale = math.min(16/iw,14/ih)
        gfx.fillRect(42,0,20,14)
        img:drawScaled(52-iw*scale/2,14-ih*scale,scale)
        local x, bw = 66, w - 72 - #self.boss.parts * 9
        gfx.drawRect(x, 3, bw, 8)
        if left > 0 then gfx.fillRect(x + 2, 5, (bw - 4) * left / total, 4) end
        -- The positions relative to the hull only change on a turn.
        local leftFacing = self.boss.facingLeft
        if self.orderFacing ~= leftFacing then
            self.orderFacing = leftFacing
            table.sort(self.order, function(a,b)
                local ax, bx = a.def.x + a.def.w/2, b.def.x + b.def.w/2
                if leftFacing then return ax < bx end
                return ax > bx
            end)
        end
        for i, p in ipairs(self.order) do
            local px = x + bw + 4 + (i - 1) * 9
            if p.shielded then
                gfx.drawRoundRect(px + 1, 1, 4, 7, 2)
                gfx.fillRect(px, 6, 6, 6)
            elseif p.warn > 0 then
                local beats = math.ceil(p.warn * 3 / WARN_FRAMES)
                for j=1,3 do
                    if j <= beats then gfx.fillRect(px, 13-j*4, 6, 3)
                    else gfx.drawLine(px,14-j*4,px+5,14-j*4) end
                end
            elseif p.lit then
                gfx.drawRect(px - 1, 1, 8, 12)
                gfx.fillTriangle(px,2,px+6,2,px+3,7)
            elseif p:isAlive() then gfx.fillRect(px, 3, 6, 8)
            else gfx.drawRect(px, 3, 6, 8) end
        end
    gfx.popContext()
    self:markDirty()
end

-- -------------------------------------------------------------------- boss

-- What a boss is: its art and size, the hull's collide rect, the weak
-- points (the last one is the core), where it fights, how it falls.
--   images()      the hull's animation frames (facing left)
--   hoverY/rageY  its top edge while fighting / once the core's exposed
--   surface       true: comes in level along the water, not down from above
--   crashGravity, sinkY   how fast it falls, and the y where it blows up
--   underwater    bubbles as it goes down
--   wreck         leaves a hotwirable wreck
--   fire(boss, part, cx, cy, angle)   attacks the gunship doesn't have
--   update(boss)  extra per-frame show (smoke from a funnel)
BossDesigns = {
    gunship = {
        w = W, h = H, hull = HULL, parts = PARTS, images = hullImages,
        hoverY = HOVER_Y, rageY = RAGE_Y, crashGravity = CRASH_GRAVITY, sinkY = DISPLAY_HEIGHT - 80,
        exposed = "CORE EXPOSED!", wreck = true,
    },
}
class("Boss").extends(gfx.sprite)

Boss.drawCore = drawCore   -- (other designs reuse the core's art)

-- opts: playerX, playerY, design (one of BossDesigns; the gunship by default)
function Boss:init(opts)
    Boss.super.init(self)
    self.kind = "boss"
    self.tag = "boss"
    self.scale = 1
    local d = opts.design or BossDesigns.gunship
    self.design = d
    self.w, self.h = d.w, d.h
    ---@type fun(boss: Boss, cause: string)? set by Game: scores the kill
    self.onDowned = nil
    self.images = d.images()
    self.playerX, self.playerY = opts.playerX or PLAYER_START_X, opts.playerY or PLAYER_START_Y
    self.phase = "enter"
    self.enraged = false
    self.exploded = false
    self.ageFrames = 0
    self.frame = 0
    self.frozenFrames = 0
    self.chargeLeft = CHARGE_EVERY
    self.charge = nil
    self.smoke = 0
    -- in from off the screen on the side away from the player: high up, or
    -- (on the water) steaming in along the surface
    local fromRight = (opts.playerX or PLAYER_START_X) < WORLD_MAX_X - 300
    self.facingLeft = fromRight
    self.startX = self.playerX + (fromRight and 300 or -300 - self.w)
    if d.surface then self.startX = self.playerX + (fromRight and 420 or -420 - self.w) end
    self.startY = d.surface and d.hoverY or -self.h
    self:setImage(self.images[1])
    self:setCenter(0, 0)
    self:setCollideRect(d.hull[1], d.hull[2], d.hull[3], d.hull[4])
    self:setZIndex(Z.HELICOPTER)
    self:moveTo(self.startX, self.startY)
    self:add()

    self.parts = {}
    for i, def in ipairs(d.parts) do
        self.parts[i] = BossPart(self, def)
    end
    self.bar = BossBar(self)
    self:placeParts()
end

function Boss:setTarget(x, y)
    self.playerX, self.playerY = x, y
end

function Boss:centerX()
    return self.x + self.width / 2
end

-- auto-aim goes for the weak point that can be damaged nearest the player
function Boss:iceTarget()
    local p = self.chilledPart
    if p and p:isAlive() and not p.shielded and (p.iceUntil or -1)>=RunClock.frame then return p end
end

function Boss:currentTarget()
    local g = Debug.game
    if g and g.arrangement==2 and g.gun and g.gun.gun.name=="RAIL" then
        local ice = self:iceTarget()
        if ice and ice.iceUntil-RunClock.frame>=54 and g.player.turnedAt==self.iceTurn then return ice end
    end
    local playerX = self.playerX
    local best, bestD = nil, math.huge
    for _, p in ipairs(self.parts) do
        if p.health > 0 and not p.shielded then
            local cx = p.x + p.def.w / 2
            local d = abs(cx - playerX)
            if d < bestD then best, bestD = p, d end
        end
    end
    return best
end

function Boss:aimPoint()
    local part = self:currentTarget()
    if part then
        local x, y = part:center()
        return x, y, part
    end
    return self:centerX(), self.y + self.height / 2
end

function Boss:isFrozen() return false end

-- weak points follow the hull (mirrored when it faces right)
function Boss:placeParts()
    local left, x0, y0 = self.facingLeft, self.x, self.y
    for _, p in ipairs(self.parts) do
        local def = p.def
        local x = x0 + (left and def.x or self.w - def.x - def.w)
        local y = y0 + def.y
        p:moveTo(x, y)
        p:look(self.frame, left)
        local show=p.health > 0 and (p.warn>0 or (p.iceUntil or -1)>=RunClock.frame or (p.dent or -1)>=RunClock.frame)
        if p.countShown ~= show then
            p.countShown = show
            p.count:setVisible(show)
        end
        if show then
            p.count:moveTo(x + def.w / 2, math.max(39, y - 7))
        end
    end
    if self.bar and self.barFacing ~= self.facingLeft then
        self.barFacing = self.facingLeft
        self.bar:refresh()
    end
end

function Boss:hitPart(part, shot)
    if self.phase == "crash" or not part:isAlive() then return false end
    local cx, cy = part:center()
    if part.shielded then
        Effects.impact(cx, cy)   -- pings off the armoured hatch
        return true
    end
    local damage = shot.ammo.damage * (shot.damageScale or 1)
    damage *= playerDamageScale()
    if Debug.game.arrangement==2 then
        if shot.ammo.chill then
            part.iceUntil=RunClock.frame+90
            self.chilledPart,self.iceTurn=part,Debug.game.player.turnedAt
        elseif shot.ammo==AMMO_TYPE.RAIL and (part.iceUntil or -1)>=RunClock.frame then
            part.iceUntil=nil
            Mastery.earn("bell",nil,part)
        end
    end
    part.health -= damage
    if part.health>0 and part.warn>0 and part.warn<=WARN_FRAMES/3 and not part.accented then
        part.accented,part.dent=true,RunClock.frame+18
        Music.accent(3)
        BeatMark(cx,cy,"split",14)
    end
    Sfx.heliHit()
    if part.health <= 0 then
        part.health = 0
        if part.name ~= "core" and part.warn > 0 and part.warn <= WARN_FRAMES / 3 then
            self.rest = true
            Music.rest()
            Debug.game.guide:notice("ON BEAT   /   Next attack rests", 32)
        end
        part.warn = 0
        Effects.blast(cx, cy, 20)
        Effects.shake(8, 3)
        Sfx.smallBlast()
        part:clearCollideRect()
        if part.name == "core" then
            self:takeDown("shot")
        elseif not self:outerPartsLeft() then
            self:enrage()
        end
    end
    self.bar:refresh()
    return true
end

-- any of the turret and pods still standing?
function Boss:outerPartsLeft()
    for _, p in ipairs(self.parts) do
        if p.name ~= "core" and p:isAlive() then return true end
    end
    return false
end

-- the hatch blows open: the core's exposed, and the boss gets nasty
function Boss:enrage()
    if self.enraged then return end
    self.enraged = true
    local core = self.parts[#self.parts]
    core.shielded = false
    core.cooldown = core.def.first
    local cx, cy = core:center()
    Effects.blast(cx, cy, 16)
    Popup(self:centerX(), self.y + self.height + 14, {self.design.exposed})
end

function Boss:takeDown(cause)
    if self.phase == "crash" then return false end
    self.phase = "crash"
    self.killCause = cause or "shot"
    self.vy, self.charge = 0, nil
    Sfx.crash()
    Effects.shake(20, 5)
    if self.onDowned then self.onDowned(self, self.killCause) end
    return true
end

-- counts a part's attack down: a warning flash first, then it fires
function Boss:attack(part, scale)
    scale = scale or enemyTimeScale()
    if scale == 0 or part.shielded then return end
    local def = part.def
    if part.firing > 0 then
        -- mid-sweep: a shot every few frames, swinging across the player
        part.sweepT -= scale
        if part.sweepT <= 0 then
            part.sweepT = SWEEP_GAP
            local f = 1 - (part.firing - 1) / (SWEEP_SHOTS - 1)
            local cx, cy = part:center()
            Bullet(cx, cy + 6, part.sweepFrom + f * part.sweepArc, SWEEP)
            Sfx.enemyGun()
            part.firing -= 1
        end
        return
    end
    if part.warn > 0 then
        local beat = math.ceil(part.warn * 3 / WARN_FRAMES)
        part.warn -= scale
        if part.warn > 0 and math.ceil(part.warn * 3 / WARN_FRAMES) < beat then
            Music.cue(beat == 3 and 440 or 660)
            self.bar:refresh()
        end
        if part.warn <= 0 then
            part.warn = 0
            self.bar:refresh()
            self:fire(part, part:center())
        end
        return
    end
    part.cooldown -= scale
    if part.cooldown <= 0 then
        part.cooldown = def.every * (self.enraged and 0.7 or 1)
        if def.attack == "bombs" then
            self:fire(part, part:center())   -- (the core doesn't warn: it just drops them)
        else
            part.warn,part.accented = WARN_FRAMES,false
            Music.cue(330)
            self.bar:refresh()
        end
    end
end

function Boss:fire(part, cx, cy)
    if self.rest then
        self.rest = false
        self.bar:refresh()
        BeatMark(cx, cy, "star", 12)
        Music.cue(880)
        return
    end
    local attack = part.def.attack
    local a = angleTo(cx, cy, self.playerX, self.playerY - 15)
    if attack == "sweep" then
        part.firing, part.sweepT = SWEEP_SHOTS, 0
        -- sweeps through the player, from behind them to ahead
        local dir = self.playerX < cx and -1 or 1
        part.sweepFrom, part.sweepArc = a - dir * SWEEP_ARC / 2, dir * SWEEP_ARC
    elseif attack == "rockets" then
        BossRocket(cx - 4, cy + 4, a - 12)
        BossRocket(cx + 4, cy + 4, a + 12)
        Sfx.gun("launcher")
    elseif attack == "bombs" then
        Bomb(cx, cy + 8, self.charge and self.charge.vx or 0)
    elseif self.design.fire then
        self.design.fire(self, part, cx, cy, a)
    end
end

function Boss:update()
    self.ageFrames += 1
    self.frame += 1
    local scale = enemyTimeScale()
    local d = self.design
    if self.phase == "crash" then
        self.vy += d.crashGravity * scale
        self:moveBy((self.facingLeft and -0.6 or 0.6) * scale, self.vy * scale)
        if self.frame % 5 == 0 then
            Effects.blast(self.x + rand(20, self.w - 20), self.y + rand(24, 70), rand(10, 16))
            if d.underwater then Effects.bubble(self.x + rand(20, self.w - 20), self.y + self.h - rand(0, 20)) end
        end
        if self.y > d.sinkY then self:explode() return end
    elseif self.phase == "enter" then
        -- swoops down from up high (or steams in) to above the player
        local t = min(self.ageFrames / ENTER_FRAMES, 1)
        local e = 1 - (1 - t) * (1 - t)
        local goalX = self:goalX()
        self:moveTo(self.startX + (goalX - self.startX) * e, self.startY + (d.hoverY - self.startY) * e)
        if t >= 1 then
            self.phase = "fight"
            self.focusPart, self.focusLeft = self:currentTarget(), 20
        end
    else
        if self.focusPart then self.focusLeft = max(0, self.focusLeft - 1) end
        self:fly(scale)
        for _, p in ipairs(self.parts) do
            if p.health > 0 then self:attack(p, scale) end
        end
    end
    if d.update then d.update(self) end
    -- smoke from what's been wrecked
    self.smoke -= 1
    if self.smoke <= 0 and self.phase ~= "crash" then
        self.smoke = 30
        for _, p in ipairs(self.parts) do
            if not p:isAlive() then
                local cx, cy = p:center()
                Effects.blast(cx + rand(-4, 4), cy, 5)
                break
            end
        end
    end

    -- the rotors spin; the parts follow
    if self.frame % 2 == 0 then
        local frame = self.phase == "crash" and (self.frame // 6) % 4 + 1 or (self.frame // 2) % 4 + 1
        self:setImage(self.images[frame], self.facingLeft and gfx.kImageUnflipped or gfx.kImageFlippedX)
    end
    self:placeParts()
end

-- where it wants to be: over the player, in the level
function Boss:goalX()
    return clamp(self.playerX - self.w / 2, -40, WORLD_MAX_X - self.w + 40)
end

-- hovering over the player, bobbing; enraged, lower and quicker, with a
-- charge across the player now and then
function Boss:fly(scale)
    local d = self.design
    local y = (self.enraged and d.rageY or d.hoverY) + floor(sin(self.frame / 20) * (d.surface and 1 or 3))
    if self.charge then
        local c = self.charge
        c.t += scale
        local f = min(c.t / CHARGE_FRAMES, 1)
        local e = f * f * (3 - 2 * f)
        local x = c.fromX + (c.toX - c.fromX) * e
        c.vx = x - self.x
        self:moveTo(x, y)
        if f >= 1 then self.charge = nil end
        return
    end
    local goalX = self:goalX()
    self:moveTo(self.x + (goalX - self.x) * (self.enraged and RAGE_EASE or FOLLOW_EASE) * scale,
        self.y + (y - self.y) * 0.1 * scale)
    -- faces the way the player is
    local face = self.playerX < self:centerX()
    if face ~= self.facingLeft and abs(self.playerX - self:centerX()) > 40 then self.facingLeft = face end
    if self.enraged then
        self.chargeLeft -= scale
        if self.chargeLeft <= 0 then
            self.chargeLeft = CHARGE_EVERY
            local side = self.playerX < self:centerX() and -1 or 1
            local toX = clamp(self.playerX - self.w / 2 + side * 150, -40, WORLD_MAX_X - self.w + 40)
            self.facingLeft = side < 0
            self.charge = {t = 0, fromX = self.x, toX = toX, vx = 0}
        end
    end
end

function Boss:explode()
    if self.exploded then return end
    self.exploded = true
    for i = 0, 4 do
        Effects.blast(self.x + self.w * (0.15 + i * 0.18), self.y + 40 + (i % 2) * 20, 30)
    end
    Effects.shake(24, 7)
    Sfx.explosion()
    -- with hotwiring on, it leaves a wreck you can fly
    if self.design.wreck and Hotwire.allowed("boss") then
        local cx = clamp(self:centerX(), 40, WORLD_MAX_X - 40)
        local groundY = Map.floorBelow(cx, 120)
        if groundY then Wreck(cx, groundY, "boss") end
    end
    self:destroy()
end

function Boss:destroy()
    for _, p in ipairs(self.parts) do p:destroy() end
    self.bar:remove()
    self:remove()
end

function Boss:collisionResponse()
    return gfx.sprite.kCollisionTypeOverlap
end
