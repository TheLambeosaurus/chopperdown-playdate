import 'effects'

-- The general's other rides, drawn in code, facing right: a Bv206 tracked
-- snow carrier for the snowfield and an NR-1 research submarine (it really
-- had wheels for crawling the sea floor) for the reef. `frame` 1 or 2 moves
-- the tracks or turns the wheels; `empty` is the scorched, driverless wreck
-- the player can take. Also the sub's torpedo.

local gfx <const> = playdate.graphics
local rand <const> = math.random

GeneralRides = {}

-- the general's head (black outline, white face, peaked cap, wild eye,
-- handlebar mustache) at (cx, cy), with a cigar out to (cx + 11, cy - 1)
local function generalHead(cx, cy)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.setColor(black)
    gfx.fillCircleAtPoint(cx, cy, 5)
    gfx.setColor(white)
    gfx.fillCircleAtPoint(cx, cy, 4)
    gfx.setColor(black)
    gfx.fillRect(cx - 6, cy - 7, 12, 3)          -- cap
    gfx.fillRect(cx - 3, cy - 4, 11, 1)          -- peak
    gfx.setColor(white)
    gfx.fillRect(cx - 1, cy - 6, 2, 1)           -- badge
    gfx.setColor(black)
    gfx.fillRect(cx + 2, cy - 2, 2, 2)           -- eye
    gfx.drawLine(cx + 1, cy - 3, cx + 4, cy - 3) -- brow
    gfx.fillRect(cx, cy + 1, 6, 1)               -- mustache
    gfx.drawPixel(cx - 1, cy)
    gfx.drawPixel(cx + 6, cy)
    local tx, ty = cx + 11, cy - 1
    gfx.drawLine(cx + 4, cy + 3, tx - 1, ty + 1) -- cigar
    gfx.drawLine(cx + 4, cy + 4, tx - 1, ty + 2)
    gfx.fillRect(tx - 1, ty, 3, 3)
    gfx.setColor(white)
    gfx.drawPixel(tx, ty + 1)
    gfx.setColor(black)
end

-- the art with a white edge round it, so it stands out from dithered
-- snow and reef (same size: the edge is clipped at the image's sides)
local function edged(body, w, h)
    local img = gfx.image.new(w, h, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        for dy = -1, 1 do
            for dx = -1, 1 do
                if dx ~= 0 or dy ~= 0 then body:draw(dx, dy) end
            end
        end
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
        body:draw(0, 0)
    gfx.popContext()
    return img
end

-- -------------------------------------------------------------- Bv206

GeneralRides.BV_W, GeneralRides.BV_H = 78, 34
GeneralRides.BV_CIGAR = {x = 67, y = 11}

-- two boxy cabs on rubber tracks, joined in the middle
function GeneralRides.bv206(frame, empty)
    local img = gfx.image.new(GeneralRides.BV_W, GeneralRides.BV_H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the rear unit: a box with two windows and a roof hatch
        ditherBlack(0.5, gfx.image.kDitherTypeBayer4x4)
        gfx.fillRect(3, 8, 33, 16)
        gfx.setColor(black)
        gfx.drawRect(2, 7, 35, 18)
        gfx.fillRect(14, 5, 10, 2)                   -- the hatch rim
        gfx.drawLine(4, 9, 34, 9)                    -- roof edge
        for _, wx in ipairs({7, 21}) do
            gfx.setColor(white)
            gfx.fillRect(wx, 11, 9, 6)
            gfx.setColor(black)
            gfx.drawRect(wx - 1, 10, 11, 8)
        end
        -- the joint between the units
        gfx.fillRect(36, 15, 8, 6)
        gfx.setColor(white)
        gfx.fillCircleAtPoint(40, 18, 1)
        -- the front cab, its nose sloping down to the bumper
        ditherBlack(0.5, gfx.image.kDitherTypeBayer4x4)
        gfx.fillPolygon(42, 3, 66, 3, 76, 13, 76, 24, 42, 24)
        gfx.setColor(black)
        gfx.drawPolygon(42, 3, 66, 3, 76, 13, 76, 24, 42, 24)
        gfx.setColor(white)
        gfx.fillPolygon(67, 5, 69, 5, 74, 11, 72, 11)   -- windshield
        gfx.fillRect(50, 6, 16, 11)                      -- side window
        gfx.setColor(black)
        gfx.drawRect(49, 5, 18, 13)
        if empty then
            gfx.fillRect(51, 13, 8, 4)                   -- the empty seat
            gfx.drawLine(52, 7, 62, 15)                  -- cracked glass
            gfx.drawLine(58, 7, 64, 11)
        else
            gfx.setClipRect(50, 6, 16, 11)
            generalHead(56, 12)
            gfx.clearClipRect()
        end
        -- headlight, bumper, a white star on the door
        gfx.setColor(white)
        gfx.fillRect(73, 15, 3, 3)
        gfx.fillRect(45, 20, 5, 1)
        gfx.fillRect(46, 21, 3, 1)
        gfx.drawPixel(47, 19)
        gfx.setColor(black)
        gfx.fillRect(74, 21, 4, 3)
        -- the tracks: road wheels inside, treads moving along the top
        for _, t in ipairs({{3, 33}, {43, 33}}) do
            local tx, tw = t[1], t[2]
            gfx.setColor(black)
            gfx.fillRoundRect(tx, 24, tw, 10, 4)
            for wx = tx + 5, tx + tw - 5, 7 do
                gfx.setColor(white)
                gfx.fillCircleAtPoint(wx, 29, 2)
                gfx.setColor(black)
                gfx.drawPixel(wx, 29)
            end
            gfx.setColor(white)
            for px = tx + 3 + (frame - 1) * 3, tx + tw - 3, 6 do
                gfx.drawPixel(px, 25)
                gfx.drawPixel(px - 3, 32)
            end
        end
        if empty then
            gfx.setColor(black)
            ditherBlack(0.8)
            gfx.fillRect(10, 18, 54, 5)                  -- scorch marks
        end
    gfx.popContext()
    return edged(img, GeneralRides.BV_W, GeneralRides.BV_H)
end

-- --------------------------------------------------------------- NR-1

GeneralRides.SUB_W, GeneralRides.SUB_H = 88, 32
GeneralRides.SUB_CIGAR = {x = 79, y = 20}

-- the long hull, a tall sail, a big viewport at the bow (the general
-- peering out), a claw arm, a ducted propeller and four crawler wheels
function GeneralRides.nr1(frame, empty)
    local img = gfx.image.new(GeneralRides.SUB_W, GeneralRides.SUB_H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the sail and its diving planes
        ditherBlack(0.5)
        gfx.fillPolygon(48, 1, 58, 1, 61, 12, 46, 12)
        gfx.setColor(black)
        gfx.drawPolygon(48, 1, 58, 1, 61, 12, 46, 12)
        gfx.fillRect(41, 5, 25, 2)
        gfx.setColor(white)
        gfx.fillRect(51, 3, 4, 2)                     -- the sail's window
        -- the hull: pale, with a dark deck along the top
        gfx.setColor(white)
        gfx.fillRoundRect(3, 11, 80, 15, 7)
        ditherBlack(0.25)
        gfx.fillRoundRect(3, 11, 80, 15, 7)
        ditherBlack(0.7)
        gfx.fillRect(9, 12, 66, 3)
        gfx.setColor(black)
        gfx.drawRoundRect(3, 11, 80, 15, 7)
        gfx.drawLine(10, 21, 64, 21)                  -- a seam along the side
        -- the rudder and the ducted propeller at the stern
        gfx.fillPolygon(6, 12, 13, 12, 11, 6, 7, 6)
        gfx.fillRect(0, 14, 5, 9)
        gfx.setColor(white)
        gfx.drawLine(1, 16 + frame, 3, 16 + frame)
        gfx.drawLine(1, 19 + frame, 3, 19 + frame)
        gfx.setColor(black)
        -- thrusters on the deck, little viewports low on the bow
        gfx.fillRect(22, 9, 4, 2)
        gfx.fillRect(34, 9, 4, 2)
        for _, v in ipairs({{64, 23}, {68, 24}}) do
            gfx.setColor(white)
            gfx.fillCircleAtPoint(v[1], v[2], 1)
            gfx.setColor(black)
            gfx.drawCircleAtPoint(v[1], v[2], 2)
        end
        -- the big viewport, the general inside
        gfx.setColor(white)
        gfx.fillCircleAtPoint(73, 18, 6)
        gfx.setColor(black)
        if empty then
            gfx.fillCircleAtPoint(73, 18, 4)
            gfx.setColor(white)
            gfx.drawLine(70, 15, 76, 21)              -- cracked
            gfx.setColor(black)
        else
            gfx.fillRect(69, 13, 9, 2)                -- cap
            gfx.fillRect(72, 15, 7, 1)                -- peak
            gfx.fillRect(75, 17, 2, 2)                -- eye
            gfx.fillRect(73, 20, 5, 1)                -- mustache
            gfx.drawLine(77, 21, 79, 20)              -- cigar
        end
        gfx.drawCircleAtPoint(73, 18, 6)
        gfx.drawCircleAtPoint(73, 18, 7)
        -- floodlight and the claw arm under the bow
        gfx.setColor(white)
        gfx.fillRect(81, 14, 3, 3)
        gfx.setColor(black)
        gfx.drawRect(80, 13, 5, 5)
        gfx.drawLine(76, 25, 83, 28)
        gfx.drawLine(83, 28, 87, 25)
        gfx.drawLine(83, 28, 87, 30)
        -- four crawler wheels
        for _, wx in ipairs({20, 29, 55, 64}) do
            gfx.fillCircleAtPoint(wx, 28, 3)
            gfx.setColor(white)
            gfx.fillCircleAtPoint(wx, 28, 1)
            gfx.setColor(black)
            if frame == 1 then gfx.drawLine(wx - 1, 28, wx + 1, 28) else gfx.drawLine(wx, 27, wx, 29) end
        end
        if empty then
            ditherBlack(0.8)
            gfx.fillRect(16, 16, 40, 6)               -- scorch marks
            gfx.setColor(black)
        end
    gfx.popContext()
    return edged(img, GeneralRides.SUB_W, GeneralRides.SUB_H)
end

-- ------------------------------------------------------------- torpedo

local TORPEDO_DAMAGE <const> = 12
local TORPEDO_LIFE <const> = 200
local TORPEDO_MAX <const> = 3.4

local function torpedoImage()
    local img = gfx.image.new(17, 7, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillRoundRect(2, 1, 15, 5, 2)
        ditherBlack(0.4)
        gfx.fillRoundRect(2, 1, 15, 5, 2)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawRoundRect(2, 1, 15, 5, 2)
        gfx.fillRect(12, 1, 2, 5)                 -- the warhead band
        gfx.fillRect(0, 0, 3, 7)                  -- tail fins and screw
    gfx.popContext()
    return img
end
local TORPEDO <const> = torpedoImage()

-- Fired by the general's sub: picks up speed, drifts toward the player's
-- depth, trails bubbles, and bursts on the player or the reef.
class("Torpedo").extends(gfx.sprite)

function Torpedo:init(x, y, dir)
    Torpedo.super.init(self, TORPEDO)
    self.dir = dir
    self.vx, self.vy = dir * 1.2, 0
    self.life = TORPEDO_LIFE
    self.clearsOnLevelChange = true
    self:setImage(TORPEDO, dir < 0 and gfx.kImageFlippedX or gfx.kImageUnflipped)
    self:setCollideRect(0, 0, 17, 7)
    self:setZIndex(Z.WEATHER + 2)
    self:moveTo(x, y)
    self:add()
    Sfx.gun("launcher")
end

function Torpedo:update()
    local scale = enemyTimeScale()
    if scale == 0 then return end
    self.vx = clamp(self.vx + self.dir * 0.08 * scale, -TORPEDO_MAX, TORPEDO_MAX)
    local player = Player.current
    if player then
        self.vy = clamp((player.position.y - 14 - self.y) * 0.03, -0.7, 0.7)
    end
    local surface = Level.current and Level.current.physics and Level.current.physics.surfaceY or 0
    self:moveTo(self.x + self.vx * scale, math.max(self.y + self.vy * scale, surface + 8))
    self.life -= scale
    if self.life % 4 < scale then Effects.bubble(self.x - self.dir * 9, self.y, 1) end
    for _, s in ipairs(self:overlappingSprites()) do
        if s.tag == "player" then
            (s --[[@as Player]]):hit({ammo = {source = "Torpedo", damage = TORPEDO_DAMAGE}})
            self:burst()
            return
        elseif s.tag == "wall" then
            self:burst()
            return
        end
    end
    if self.life <= 0 or self.x < 0 or self.x > WORLD_MAX_X then self:burst() end
end

function Torpedo:burst()
    Effects.blast(self.x, self.y, 14)
    for _ = 1, 3 do Effects.bubble(self.x + rand(-6, 6), self.y + rand(-4, 4)) end
    Sfx.smallBlast()
    self:remove()
end

function Torpedo:destroy()
    self:remove()
end

-- ---------------------------------------------------------- half-track

GeneralRides.HT_W, GeneralRides.HT_H = 80, 36
GeneralRides.HT_CIGAR = {x = 49, y = 7}

-- an armoured half-track, wheels in front and tracks behind, the general
-- stood up in the open back at a flamethrower
function GeneralRides.halftrack(frame, empty)
    local img = gfx.image.new(GeneralRides.HT_W, GeneralRides.HT_H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the general, up in the back (behind the armour)
        if not empty then generalHead(38, 9) end
        -- the flamethrower on its post, the nozzle forward over the cab
        gfx.setColor(black)
        gfx.fillRect(42, 12, 4, 8)
        gfx.setLineWidth(3)
        gfx.drawLine(42, 14, 74, 10)
        gfx.setLineWidth(1)
        gfx.fillRect(73, 8, 5, 5)
        gfx.setColor(white)
        gfx.drawPixel(76, 10)                            -- the pilot light
        -- the armoured body: the open back, sloping armour over the engine
        ditherBlack(0.55, gfx.image.kDitherTypeBayer4x4)
        gfx.fillPolygon(4, 14, 48, 14, 52, 17, 64, 17, 78, 21, 78, 27, 4, 27)
        gfx.setColor(black)
        gfx.drawPolygon(4, 14, 48, 14, 52, 17, 64, 17, 78, 21, 78, 27, 4, 27)
        gfx.drawLine(48, 14, 48, 27)                     -- the back's front wall
        gfx.setColor(white)
        gfx.fillRect(54, 18, 8, 3)                       -- the driver's slit
        gfx.setColor(black)
        gfx.drawRect(53, 17, 10, 5)
        for x = 8, 44, 6 do gfx.drawPixel(x, 17) end     -- rivets
        gfx.setColor(white)
        gfx.fillRect(18, 20, 5, 1)                       -- a white star
        gfx.fillRect(19, 21, 3, 1)
        gfx.drawPixel(20, 19)
        -- the tracks at the back
        gfx.setColor(black)
        gfx.fillRoundRect(2, 26, 44, 10, 4)
        for wx = 8, 40, 8 do
            gfx.setColor(white)
            gfx.fillCircleAtPoint(wx, 31, 3)
            gfx.setColor(black)
            gfx.drawPixel(wx, 31)
        end
        gfx.setColor(white)
        for px = 5 + (frame - 1) * 3, 43, 6 do
            gfx.drawPixel(px, 27)
            gfx.drawPixel(px - 3, 34)
        end
        -- the front wheel, spokes turning
        gfx.setColor(black)
        gfx.fillCircleAtPoint(66, 30, 6)
        gfx.setColor(white)
        gfx.fillCircleAtPoint(66, 30, 3)
        gfx.setColor(black)
        if frame == 1 then gfx.drawLine(64, 30, 68, 30) else gfx.drawLine(66, 28, 66, 32) end
        if empty then
            ditherBlack(0.8)
            gfx.fillRect(10, 20, 60, 5)                  -- scorch marks
            gfx.setColor(black)
            gfx.drawLine(55, 18, 61, 21)                 -- the slit's cracked
        end
    gfx.popContext()
    return edged(img, GeneralRides.HT_W, GeneralRides.HT_H)
end

-- ---------------------------------------------------------- flamethrower

local FLAME_DAMAGE <const> = 8          -- a burst that catches you
local FLAME_SPEED <const> = 4.2
local FLAME_LIFE <const> = 22           -- frames a puff flies
local FLAME_PUFFS <const> = 9           -- puffs in a burst
local FLAME_EVERY <const> = 3           -- frames between them

-- one puff of flame, growing and flickering as it flies
class("FlamePuff").extends(gfx.sprite)

function FlamePuff:init(x, y, dir, burst)
    FlamePuff.super.init(self)
    self.dir, self.burst, self.t = dir, burst, 0
    self.vy = (Rngs.rides:random() - 0.6) * 0.6
    self.clearsOnLevelChange = true
    self:setSize(22, 22)
    self:setCollideRect(5, 5, 12, 12)
    self:setZIndex(Z.WEATHER + 2)
    self:moveTo(x, y)
    self:add()
end

function FlamePuff:update()
    local scale = enemyTimeScale()
    if scale == 0 then return end
    self.t += scale
    if self.t >= FLAME_LIFE then self:remove() return end
    self:moveTo(self.x + self.dir * FLAME_SPEED * scale, self.y + (self.vy - 0.15) * scale)
    self:markDirty()
    for _, s in ipairs(self:overlappingSprites()) do
        if s.tag == "player" and not self.burst.hit then
            self.burst.hit = true   -- once a burst: you get singed, not roasted
            local player = s --[[@as Player]]
            player:hit({ammo = {source = "Flames", damage = FLAME_DAMAGE}})
        elseif s.tag == "wall" then
            self:remove()
            return
        end
    end
end

function FlamePuff:draw()
    local r = 3 + self.t / FLAME_LIFE * 7
    gfx.setColor(gfx.kColorWhite)
    gfx.fillCircleAtPoint(11, 11, r)
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.2 + self.t / FLAME_LIFE * 0.5, gfx.image.kDitherTypeBayer4x4)
    gfx.fillCircleAtPoint(11, 11, r)
    gfx.setColor(gfx.kColorBlack)
    if math.floor(self.t) % 2 == 0 then gfx.drawCircleAtPoint(11, 11, r) end
end

function FlamePuff:destroy()
    self:remove()
end

-- A burst from the flamethrower at (x, y), going dir: a stream of puffs.
class("FlameBurst").extends(gfx.sprite)

function FlameBurst:init(x, y, dir, source)
    FlameBurst.super.init(self)
    self.dir, self.source, self.t, self.sent = dir, source, 0, 0
    self.hit = false
    self.clearsOnLevelChange = true
    self:setSize(1, 1)
    self:setVisible(false)
    self:moveTo(x, y)
    self:add()
    Sfx.gun("launcher")
end

function FlameBurst:update()
    local scale = enemyTimeScale()
    if scale == 0 then return end
    self.t += scale
    -- the nozzle moves with the half-track
    local nx, ny = self.x, self.y
    if self.source and self.source.nozzle then nx, ny = self.source:nozzle() end
    while self.sent < FLAME_PUFFS and self.t >= self.sent * FLAME_EVERY do
        self.sent += 1
        FlamePuff(nx, ny, self.dir, self)
    end
    if self.sent >= FLAME_PUFFS then self:remove() end
end

function FlameBurst:destroy()
    self:remove()
end

GeneralRides.FLAME_RANGE = FLAME_SPEED * FLAME_LIFE + 20

-- -------------------------------------------------------------- airboat

GeneralRides.AB_W, GeneralRides.AB_H = 80, 40
GeneralRides.AB_CIGAR = {x = 53, y = 10}

-- a flat-bottomed airboat, the general up on its high seat, the huge fan
-- in its cage at the back (frame turns the blades)
function GeneralRides.airboat(frame, empty)
    local img = gfx.image.new(GeneralRides.AB_W, GeneralRides.AB_H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the fan cage at the back, the blades spinning inside
        gfx.setColor(white)
        gfx.fillCircleAtPoint(14, 16, 13)
        gfx.setColor(black)
        gfx.drawCircleAtPoint(14, 16, 13)
        gfx.drawCircleAtPoint(14, 16, 11)
        for a = 0, 3 do   -- the cage's spokes
            local r = math.rad(a * 45)
            gfx.drawLine(14 - math.cos(r) * 13, 16 - math.sin(r) * 13, 14 + math.cos(r) * 13, 16 + math.sin(r) * 13)
        end
        gfx.setLineWidth(3)
        if frame == 1 then
            gfx.drawLine(14, 6, 14, 26)
        else
            gfx.drawLine(4, 16, 24, 16)
        end
        gfx.setLineWidth(1)
        gfx.fillCircleAtPoint(14, 16, 3)                 -- the hub
        gfx.fillRect(26, 14, 8, 4)                       -- the engine behind the seat
        -- the seat up on its frame, the general in it
        gfx.drawLine(40, 28, 44, 16)
        gfx.drawLine(52, 28, 48, 16)
        gfx.fillRect(40, 14, 12, 3)
        if not empty then generalHead(46, 8) end
        -- the hull: flat, its bow raked up, a white star
        ditherBlack(0.5, gfx.image.kDitherTypeBayer4x4)
        gfx.fillPolygon(2, 28, 70, 28, 79, 22, 79, 26, 72, 36, 6, 36)
        gfx.setColor(black)
        gfx.drawPolygon(2, 28, 70, 28, 79, 22, 79, 26, 72, 36, 6, 36)
        gfx.drawLine(6, 32, 72, 32)                      -- the rub rail
        gfx.setColor(white)
        gfx.fillRect(56, 29, 5, 1)
        gfx.fillRect(57, 30, 3, 1)
        gfx.drawPixel(58, 28)
        -- spray off the bow
        gfx.setColor(black)
        gfx.drawPixel(77 + frame, 34)
        gfx.drawPixel(75 + frame * 2, 37)
        if empty then
            ditherBlack(0.8)
            gfx.fillRect(10, 29, 54, 3)                  -- scorch marks
            gfx.setColor(black)
            gfx.drawLine(6, 10, 22, 22)                  -- a bent blade
        end
    gfx.popContext()
    return edged(img, GeneralRides.AB_W, GeneralRides.AB_H)
end

-- ------------------------------------------------------------ gyrocopter

GeneralRides.GY_W, GeneralRides.GY_H = 76, 40
GeneralRides.GY_CIGAR = {x = 51, y = 17}

-- an open-frame gyrocopter: the general in the seat, a big rotor on its
-- mast overhead, a pusher propeller behind, three little wheels (frame
-- turns the blades)
function GeneralRides.gyro(frame, empty)
    local img = gfx.image.new(GeneralRides.GY_W, GeneralRides.GY_H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the rotor: long blades, foreshortened as they turn
        gfx.setColor(black)
        gfx.fillRect(38, 2, 3, 3)
        if frame == 1 then
            gfx.fillRect(4, 2, 70, 2)
        else
            gfx.fillRect(20, 2, 38, 2)
        end
        gfx.drawLine(39, 4, 37, 18)                       -- the mast
        -- the tail boom and fin
        gfx.drawLine(8, 26, 32, 26)
        gfx.fillPolygon(4, 16, 10, 16, 12, 27, 4, 27)
        -- the pusher prop behind the seat
        if frame == 1 then gfx.fillRect(26, 14, 2, 18) else gfx.fillRect(22, 22, 10, 2) end
        gfx.fillCircleAtPoint(27, 23, 2)
        -- the pod: a little open tub, nose pointed
        if not empty then generalHead(44, 15) end
        ditherBlack(0.45, gfx.image.kDitherTypeBayer4x4)
        gfx.fillPolygon(32, 20, 58, 20, 68, 26, 60, 32, 34, 32)
        gfx.setColor(black)
        gfx.drawPolygon(32, 20, 58, 20, 68, 26, 60, 32, 34, 32)
        gfx.setColor(white)
        gfx.fillRect(48, 25, 5, 1)                       -- a white star
        gfx.fillRect(49, 26, 3, 1)
        gfx.drawPixel(50, 24)
        -- the wheels
        for _, wx in ipairs({36, 58}) do
            gfx.setColor(black)
            gfx.drawLine(wx, 32, wx, 35)
            gfx.fillCircleAtPoint(wx, 36, 3)
            gfx.setColor(white)
            gfx.drawPixel(wx, 36)
        end
        gfx.setColor(black)
        gfx.fillCircleAtPoint(10, 36, 2)                 -- tail wheel
        gfx.drawLine(10, 27, 10, 34)
        if empty then
            ditherBlack(0.8)
            gfx.fillRect(36, 26, 22, 4)
            gfx.setColor(black)
            gfx.drawLine(56, 2, 74, 8)                   -- a drooping blade
        end
    gfx.popContext()
    return edged(img, GeneralRides.GY_W, GeneralRides.GY_H)
end

-- ------------------------------------------------------------ moon buggy

GeneralRides.MB_W, GeneralRides.MB_H = 78, 36
GeneralRides.MB_CIGAR = {x = 51, y = 9}

-- an open moon buggy on four big wire wheels, a dish aerial at the back,
-- the general in a fishbowl helmet (cigar and all: it's a game)
function GeneralRides.buggy(frame, empty)
    local img = gfx.image.new(GeneralRides.MB_W, GeneralRides.MB_H, gfx.kColorClear)
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- the dish aerial on its mast
        gfx.setColor(black)
        gfx.drawLine(12, 22, 12, 6)
        gfx.setColor(white)
        gfx.fillEllipseInRect(4, 0, 14, 7)
        gfx.setColor(black)
        gfx.drawEllipseInRect(4, 0, 14, 7)
        gfx.drawLine(11, 3, 14, 1)
        -- the general, in his fishbowl helmet
        if not empty then
            generalHead(40, 11)
            gfx.setColor(black)
            gfx.drawCircleAtPoint(40, 11, 9)
            gfx.setColor(white)
            gfx.drawArc(40, 11, 7, 290, 340)              -- a glint on the glass
        else
            gfx.setColor(black)
            gfx.drawCircleAtPoint(40, 13, 7)              -- the helmet left on the seat
        end
        -- the frame: a flat chassis, seat back, fenders
        gfx.setColor(black)
        ditherBlack(0.4, gfx.image.kDitherTypeBayer4x4)
        gfx.fillRect(6, 20, 66, 5)
        gfx.setColor(black)
        gfx.drawRect(6, 20, 66, 5)
        gfx.fillRect(32, 12, 3, 9)                        -- seat back
        gfx.drawLine(64, 20, 70, 12)                      -- the console
        gfx.fillRect(68, 11, 6, 3)
        gfx.setColor(white)
        gfx.fillRect(48, 21, 5, 1)                        -- a white star
        gfx.fillRect(49, 22, 3, 1)
        gfx.drawPixel(50, 20)
        -- the four wire wheels (two show), spokes turning
        for _, wx in ipairs({16, 60}) do
            gfx.setColor(black)
            gfx.drawArc(wx, 28, 9, 270, 90)               -- fender
            gfx.setColor(white)
            gfx.fillCircleAtPoint(wx, 28, 7)
            gfx.setColor(black)
            gfx.drawCircleAtPoint(wx, 28, 7)
            gfx.drawCircleAtPoint(wx, 28, 6)
            if frame == 1 then
                gfx.drawLine(wx - 5, 28, wx + 5, 28)
                gfx.drawLine(wx, 23, wx, 33)
            else
                gfx.drawLine(wx - 4, 24, wx + 4, 32)
                gfx.drawLine(wx - 4, 32, wx + 4, 24)
            end
        end
        if empty then
            ditherBlack(0.8)
            gfx.fillRect(10, 21, 56, 3)
        end
    gfx.popContext()
    return edged(img, GeneralRides.MB_W, GeneralRides.MB_H)
end
