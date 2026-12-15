import 'player/blood'
import 'perk_types'
import 'crank'
import 'settings'
import 'effects'

local gfx <const> = playdate.graphics
local Point <const> = playdate.geometry.point
local min <const>, max <const>, abs <const>, floor <const> = math.min, math.max, math.abs, math.floor
local isPressed <const>, justPressed <const> = playdate.buttonIsPressed, playdate.buttonJustPressed
local kLeft <const>, kRight <const>, kDown <const>, kA <const> =
    playdate.kButtonLeft, playdate.kButtonRight, playdate.kButtonDown, playdate.kButtonA

-- physics (velocities in pixels/second, applied with a fixed step)
local DT <const> = 0.05
local MAX_VELOCITY <const> = 600
local GRAVITY_STEP <const> = 1680 * DT
local JUMP_VELOCITY <const> = 390
local SUPERJUMP_VELOCITY <const> = 440       -- jumping while running
local JUMP_HOLD_BOOST <const> = 60           -- upward push each frame A is held while rising
local JUMP_HOLD_FRAMES <const> = 14          -- ...for at most this long (full jump ~ the old height)
local JUMP_CUT_VELOCITY <const> = 300        -- letting go of A early caps the rise (short hop)
local JET_THRUST <const> = 150              -- jetpack boots: px/s up added each frame A's held (gravity's 84)
local JET_MAX_RISE <const> = 170            -- ...climbing at most this fast
local JET_AIR_REFILL <const> = 0.3          -- refills this much slower in the air
local MAX_JUMP_VELOCITY <const> = 420
local MAX_FALL_VELOCITY <const> = 320
local FALL_GRAVITY <const> = 1.25            -- falling is a bit heavier than rising: snappier
local APEX_GRAVITY <const> = 0.6             -- ...and a little hang time at the top
local APEX_SPEED <const> = 60
local COYOTE_FRAMES <const> = 5              -- can still jump just after running off a ledge
local JUMP_BUFFER_FRAMES <const> = 6         -- a jump pressed just before landing still happens
local GROUND_FRICTION <const> = 0.55          -- letting go stops you almost at once
local AIR_DRAG <const> = 0.97                -- stop drifting sideways in the air when not steering
local TURN_SKID <const> = 0.5                -- reversing on the ground: shed speed fast
local RUN_VELOCITY <const> = 20
local AIR_RUN_VELOCITY <const> = 14
local AIR_START_VELOCITY <const> = 70       -- steering in the air snaps to at least this
local SPEED_OF_RUNNING <const> = 50          -- above this, a jump becomes a super jump
local MAX_RUN_VELOCITY <const> = 120
local HEAD_BUMP_VELOCITY <const> = 100
local FAST_FALL_GRAVITY <const> = 2.2        -- ducking in the air with Settings airDuck "fast fall"
local FAST_FALL_SPEED <const> = 1.5          -- ...and how much faster you can fall then

-- How the ground (or water) changes movement; see Player:footing.
--   accel     multiplies RUN_VELOCITY      friction  slow-down when not running
--   skid      speed kept when reversing    maxRun    top speed
--   start     speed you get the instant a direction is pressed (0: build up)
--   gravity   multiplies gravity           maxFall   terminal velocity
--   airDrag   sideways slow-down in the air (or water)
local FOOTING <const> = {
    normal = {accel = 1, friction = GROUND_FRICTION, skid = TURN_SKID, maxRun = MAX_RUN_VELOCITY, start = 95,
              gravity = 1, maxFall = MAX_FALL_VELOCITY, airDrag = AIR_DRAG},
    -- slow to get going, slow to stop, and turning around barely brakes
    ice = {accel = 0.3, friction = 0.985, skid = 0.97, maxRun = 135, start = 0,
           gravity = 1, maxFall = MAX_FALL_VELOCITY, airDrag = AIR_DRAG},
    -- wading through a snowdrift
    drift = {accel = 0.6, friction = 0.6, skid = TURN_SKID, maxRun = 50, start = 40,
             gravity = 1, maxFall = MAX_FALL_VELOCITY, airDrag = AIR_DRAG},
    -- wading through the Bayou's murky water: heavy going
    wade = {accel = 0.7, friction = 0.6, skid = TURN_SKID, maxRun = 70, start = 45,
            gravity = 1, maxFall = MAX_FALL_VELOCITY, airDrag = AIR_DRAG},
    -- on the moon: a sixth of the pull (near enough), big floaty jumps
    moon = {accel = 0.8, friction = GROUND_FRICTION, skid = TURN_SKID, maxRun = MAX_RUN_VELOCITY, start = 80,
            gravity = 0.4, maxFall = 300, airDrag = AIR_DRAG},
    -- underwater: floaty, slow sinking, A swims upward
    swim = {accel = 0.8, friction = 0.8, skid = 0.6, maxRun = 90, start = 50,
            gravity = 0.3, maxFall = 60, airDrag = 0.9, swim = true},
}
local SWIM_STROKE_VELOCITY <const> = 230   -- each press of A underwater
local SWIM_STROKE_FRAMES <const> = 7       -- frames between strokes
local BREATH_FRAMES <const> = 55           -- a bubble from the helmet this often underwater

-- sprite
local SPRITE_WIDTH <const> = 17
local STAND_HEIGHT <const> = 30
local CROUCH_HEIGHT <const> = 22
local MAX_HEALTH <const> = 100

-- digging in (Settings "dig"): hold down and crank backward
local DIG_DEGREES <const> = 360       -- one turn back digs all the way down

-- frames in images/player
local STAND <const>, JUMP <const>, CROUCH <const> = 1, 5, 6   -- 2-4 are run frames

-- ------------------------------------------------------- battle damage

local STAGES <const> = 5   -- 1 = fresh, 5 = barely standing

-- where the helmet is in a frame: top row and left/right edge, found from
-- the pixels so the damage lines up in every pose (crouching sits lower)
local function helmetBox(img)
    local w, h = img:getSize()
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            if img:sample(x, y) ~= gfx.kColorClear then
                local left, right = w, 0
                for yy = y, math.min(y + 6, h - 1) do
                    for xx = 0, w - 1 do
                        if img:sample(xx, yy) ~= gfx.kColorClear then
                            left, right = min(left, xx), max(right, xx)
                        end
                    end
                end
                return y, left, right
            end
        end
    end
    return 0, 0, w - 1
end

-- A copy of one player frame, roughed up for health stage `stage`.
local function damagedFrame(src, stage)
    local w, h = src:getSize()
    local img = gfx.image.new(w, h, gfx.kColorClear)
    local top, left, right = helmetBox(src)
    local hw = right - left
    local function px(fx, dy) return floor(left + hw * fx), top + dy end
    gfx.pushContext(img)
        src:draw(0, 0)
        gfx.setColor(gfx.kColorBlack)
        if stage >= 2 then
            -- a zig-zag crack down the helmet, and a dirt smudge
            local x, y = px(0.65, 1)
            for i = 0, 4 do gfx.drawPixel(x + i % 2, y + i) end
            for _, p in ipairs({{0.2, 4}, {0.27, 6}, {0.13, 7}, {0.33, 3}}) do gfx.drawPixel(px(p[1], p[2])) end
        end
        if stage >= 3 then
            -- a second crack, a dirty cheek, a torn shirt
            local x, y = px(0.3, 2)
            for i = 0, 3 do gfx.drawPixel(x - i % 2, y + i) end
            gfx.drawPixel(px(0.17, 12))
            gfx.drawPixel(px(0.2, 13))
            gfx.setColor(gfx.kColorWhite)
            local tx, ty = px(0.55, 18)
            gfx.fillRect(tx, ty, 2, 1)
            gfx.drawPixel(px(0.3, 21))
            gfx.setColor(gfx.kColorBlack)
        end
        if stage >= 4 then
            -- a black eye, and a chunk knocked out of the helmet
            local ex, ey = px(0.55, 10)
            gfx.fillRect(ex, ey, 4, 3)
            gfx.setColor(gfx.kColorClear)
            gfx.fillRect(right - 2, top + 1, 3, 2)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawLine(right - 3, top + 3, right, top + 3)
            gfx.drawPixel(right - 3, top + 2)
        end
        if stage >= 5 then
            -- a bandage strapped across the battered helmet, another chunk gone
            local x1, y1 = px(0.1, 7)
            local x2, y2 = px(0.9, 3)
            gfx.setLineWidth(3)
            gfx.drawLine(x1, y1, x2, y2)
            gfx.setColor(gfx.kColorWhite)
            gfx.setLineWidth(1)
            gfx.drawLine(x1, y1, x2, y2)
            gfx.setColor(gfx.kColorBlack)
            gfx.drawPixel(floor((x1 + x2) / 2), floor((y1 + y2) / 2))   -- tape stitch
            gfx.setColor(gfx.kColorClear)
            gfx.fillRect(left, top + 2, 2, 2)
            gfx.setColor(gfx.kColorWhite)
            gfx.drawPixel(px(0.7, 23))   -- more tears
            gfx.drawPixel(px(0.2, 19))
        end
    gfx.popContext()
    return img
end

-- One imagetable per health stage, built once from the base frames.
local function buildStages(base)
    local stages = {base}
    for stage = 2, STAGES do
        local t = gfx.imagetable.new(#base)
        for i = 1, #base do
            t:setImage(i, damagedFrame(base[i], stage))
        end
        stages[stage] = t
    end
    return stages
end

local STAGE_IMAGES <const> = buildStages(Assets.imagetable("images/player"))

-- ------------------------------------------------------------ outline

-- Settings "playerOutline": the player is mostly white with thin lines and
-- gets lost in dithered scenery. A black ring (and a white one outside it)
-- around the sprite makes them pop. The frames get a margin for the ring
-- (none below the feet); PAD says how big, so the hitbox stays put.
local OUTLINE_PAD <const> = {off = 0, black = 1, ["black+white"] = 2}

local function ring(src, offset, mode, pad)
    gfx.setImageDrawMode(mode)
    for dy = -offset, offset do
        for dx = -offset, offset do
            if dx ~= 0 or dy ~= 0 then src:draw(pad + dx, pad + dy) end
        end
    end
end

local function outlinedFrame(src, style)
    local pad = OUTLINE_PAD[style]
    local w, h = src:getSize()
    local img = gfx.image.new(w + pad * 2, h + pad, gfx.kColorClear)
    gfx.pushContext(img)
        if style == "black+white" then ring(src, 2, gfx.kDrawModeFillWhite, pad) end
        ring(src, 1, gfx.kDrawModeFillBlack, pad)
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
        src:draw(pad, pad)
    gfx.popContext()
    return img
end

local outlinedCache = {off = STAGE_IMAGES}

-- the stage imagetables for an outline style (built the first time)
local function stageImages(style)
    if not outlinedCache[style] then
        local stages = {}
        for stage, t in ipairs(STAGE_IMAGES) do
            local o = gfx.imagetable.new(#t)
            for i = 1, #t do o:setImage(i, outlinedFrame(t[i], style)) end
            stages[stage] = o
        end
        outlinedCache[style] = stages
    end
    return outlinedCache[style]
end

-- ------------------------------------------------------------ foxhole

-- The dirt thrown up around a dug-in player: covers their sunken feet.
class("DirtMound").extends(gfx.sprite)

function DirtMound:init()
    DirtMound.super.init(self)
    self:setCenter(0.5, 0)
    self:setZIndex(Z.PLAYER + 1)
    self:setUpdatesEnabled(false)
    self:add()
end

-- (x, groundY): the player's feet at ground level; sink: how deep they are
function DirtMound:place(x, groundY, sink)
    local h = sink + 4
    if h ~= self.height then
        self:setSize(SPRITE_WIDTH + 10, h)
        self:markDirty()
    end
    self:moveTo(math.floor(x), math.floor(groundY) - 4)
end

function DirtMound:draw()
    local w, h = self.width, self.height
    gfx.setColor(gfx.kColorBlack)
    ditherBlack(0.75)
    gfx.fillRect(0, 4, w, h - 4)                     -- the hole's walls
    gfx.setColor(gfx.kColorBlack)
    gfx.fillEllipseInRect(0, 0, 9, 8)                -- piles of dirt either side
    gfx.fillEllipseInRect(w - 9, 0, 9, 8)
    gfx.setColor(gfx.kColorWhite)
    gfx.drawPixel(3, 2)
    gfx.drawPixel(w - 5, 3)
end

class("Player").extends(gfx.sprite)
Player.FOOTING = FOOTING   -- for tests

Player.STAGES = STAGES
Player.STAGE_IMAGES = STAGE_IMAGES   -- (without an outline)
Player.stageImages = stageImages     -- the stage imagetables for an outline style

-- 1 (healthy) .. 5 (badly hurt): each fifth of health lost looks worse
function Player:damageStage()
    local lost = 1 - max(self.health, 0) / self.maxHealth
    return clamp(floor(lost * STAGES) + 1, 1, STAGES)
end

---@type Player? the player in the current round
Player.current = nil

function Player:init()
    Player.super.init(self)
    Player.current = self

    self.selecting, self.bossWave = false, false
    self.tag = "player"
    self:setTag(STREAM_PASS_THROUGH)
    self.position = Point.new(PLAYER_START_X, PLAYER_START_Y)
    ---@type fun(crate: Crate)? set by Game: what picking up a crate does
    self.onPickup = nil
    ---@type fun(source: string)? set by Game: getting hurt resets the combo
    self.onHurt = nil
    self.onBoard = nil
    self:setZIndex(Z.PLAYER)
    self:setCenter(0.5, 1)  -- position is the player's feet
    self:reset()
end

function Player:reset()
    self.position.x, self.position.y = PLAYER_START_X, PLAYER_START_Y
    self.vx, self.vy = 0, 0
    self.tether,self.arcs,self.tookSteam=nil,nil,false
    self.springPad,self.spring=nil,0
    self.airStep, self.dashUntil, self.dashLeft = false, -1, 0
    self.liftX, self.steamUntil = nil, nil
    self.maxHealth = self.maxHealth or MAX_HEALTH
    self.health = self.maxHealth
    self.onGround = true
    self.crouching = nil       -- forces setCrouching to apply the collide rect
    self.facingLeft = false
    self.runFrame = 1
    self.coyote, self.jumpBuffer = 0, 0
    self.bailUntil, self.liftUntil = nil, nil
    self.jumping, self.holdFrames = false, 0   -- in a jump that A can still extend
    self.foot = FOOTING.normal
    self.strokeWait, self.breath = 0, 0       -- underwater
    self.shownFrame, self.shownFlip, self.shownStyle = nil, nil, nil
    self.pad = 0                 -- outline margin around the frames (Settings "playerOutline")
    self.dig, self.sink = 0, 0   -- foxhole: 0..1 dug, pixels sunk
    ---@type table? a jeep or helicopter carrying the player (vehicles/*)
    self.vehicle = nil
    self:setCrouching(false)
    self:updateImage()
    self:moveTo(self.position.x, self.position.y)
    self:setUpdatesEnabled(false)
    self:add()
end

function Player:collisionResponse(other)
    if other.tag == "wall" then
        return gfx.sprite.kCollisionTypeSlide
    end
    -- a cloud (Cloud Isles) holds you up coming down onto it from above,
    -- and you jump up through it
    if other.tag == "cloud" and self.vy >= 0 and self.y <= other.y + 2 then
        return gfx.sprite.kCollisionTypeSlide
    end
    return gfx.sprite.kCollisionTypeOverlap
end

-- Called by Game each frame (not by the sprite system) so the gun can be
-- positioned after the player has moved, without lagging a frame behind.
-- what the player is standing on (or swimming in) this frame
function Player:footing()
    local level, map = Level.current, Map.current
    local physics = level and level.physics
    if not (physics and map) then return FOOTING.normal end
    if physics.swim then return FOOTING.swim end
    if physics.lowGravity then return FOOTING.moon end
    if self.onGround then
        local x, y = self.position.x, self.position.y
        if physics.ice and (physics.ice[map:tileAt(x - 5, y + 2)] or physics.ice[map:tileAt(x + 5, y + 2)]) then
            return FOOTING.ice
        end
        if map:driftAt(x) then return FOOTING.drift end
        if map.pools and map:wadeAt(x) and y > map:wadeAt(x).surface then return FOOTING.wade end
    end
    return FOOTING.normal
end

function Player:step()
    if self.vehicle then
        self.vehicle:carry(self)   -- the vehicle moves the player
        self:updateImage()
        return
    end
    self.foot = self:footing()
    self:handleInput()
    self:applyPhysics()
    self:moveAndCollide()
    if self.foot == FOOTING.ice and abs(self.vx) > 65 and RunClock.frame % 5 == 0 then
        Effects.smoke(self.position.x - self.vx * 0.08, self.position.y - 1, 1, 2)
    end
    self:updateImage()
end

function Player:handleInput()
    local left, right = not self.selecting and isPressed(kLeft), not self.selecting and isPressed(kRight)
    local foot = self.foot or FOOTING.normal
    local accel = RUN_VELOCITY * foot.accel
    self.steering = left or right
    local down = isPressed(kDown)
    -- army crawl (Settings "crawl"): down and left/right creeps along, dug
    -- in too (more slowly, the foxhole coming with you)
    local crawling = down and self.onGround and (left or right) and Settings.on("crawl") and not foot.swim
    local jump = justPressed(kA)
    if self.dig > 0 or not Crank.docked then self:updateDig(jump or ((left or right) and not crawling)) end

    if down and self.onGround then
        self:setCrouching(true)
        if crawling then
            self.facingLeft = left
            -- (px a second: velocities here are per DT, a twentieth of a second, at 30 fps)
            local speed = Settings.get("crawlSpeed") / (DT * 30) * (self.dig > 0 and Settings.get("digCrawl") or 1)
            if self.dig > 0 and speed == 0 then self:climbOut() end
            self.vx = (left and -1 or 1) * speed
        end
    else
        if self.onGround then
            self:setCrouching(false)
        elseif Settings.on("airDuck") then
            -- tuck up in mid-air (Settings "airDuck"): you still steer
            self:setCrouching(down)
            if down then self.jumping = false end   -- (no more rising from a held A)
        end
        local reversing = (left and self.vx>0) or (right and self.vx<0)
        if reversing and self.onGround and abs(self.vx)>=40 then
            self.turnedAt = RunClock.frame
            Encore.capture(Debug.game,"turn")
        end
        if reversing and self.tether then Duets.reverse(self,left) end
        if self.dashUntil >= RunClock.frame and reversing then
            Debug.game.turns = (Debug.game.turns or 0) + 1
            self.dashUntil, self.dashLeft = -1, 6
            self.vx = left and -260 or 260
            BeatMark(self.x,self.y-10,"dash",10,0,-1)
        end
        if self.onGround and Level.current == Levels.snow and ((left and self.vx > 0) or (right and self.vx < 0)) then
            self.skidUntil = RunClock.frame + 8
            for i=1,3 do BeatMark(self.x + (left and i or -i)*5, self.y-2, "dash", 3, 0, -i*0.4) end
        end
        if left then
            self.facingLeft = true
            if self.onGround then
                if self.vx > 0 then self.vx *= foot.skid end
                self.vx = min(max(self.vx - accel, -MAX_VELOCITY), -foot.start)
            else
                -- slower steering in the air, but a press still turns you at once
                self.vx = min(self.vx - AIR_RUN_VELOCITY, -AIR_START_VELOCITY)
            end
        elseif right then
            self.facingLeft = false
            if self.onGround then
                if self.vx < 0 then self.vx *= foot.skid end
                self.vx = max(min(self.vx + accel, MAX_VELOCITY), foot.start)
            else
                self.vx = max(self.vx + AIR_RUN_VELOCITY, AIR_START_VELOCITY)
            end
        end
    end

    if self.onGround and not crawling and (self.crouching or not (left or right)) then
        self.vx *= foot.friction
    elseif not self.onGround and not (left or right) then
        self.vx *= foot.airDrag
    end

    if foot.swim then
        self:swim()
        return
    end

    -- jumping: buffered presses, coyote time, and a height you control
    if jump then
        self.jumpBuffer = JUMP_BUFFER_FRAMES
    elseif self.jumpBuffer > 0 then
        self.jumpBuffer -= 1
    end
    if self.airStep and jump and not self.onGround and self.coyote<=0 then
        self.airStep,self.jumpBuffer,self.vy=false,0,-JUMP_VELOCITY
        self.jumping,self.holdFrames=true,0
        BeatMark(self.x,self.y,"ring",12)
        Music.cue(660)
    elseif self.jumpBuffer > 0 and (self.onGround or self.coyote > 0) then
        if self.springPad then Duets.jump(self) end
        self.vy = abs(self.vx) > SPEED_OF_RUNNING and -SUPERJUMP_VELOCITY or -JUMP_VELOCITY
        self.jumpBuffer, self.coyote = 0, 0
        self.jumping, self.holdFrames = true, 0
        self.onGround = false
    elseif self.jumping then
        if isPressed(kA) and self.vy < 0 and self.holdFrames < JUMP_HOLD_FRAMES then
            self.vy -= JUMP_HOLD_BOOST       -- holding A carries the jump higher
            self.holdFrames += 1
        elseif not isPressed(kA) or self.vy >= 0 then
            if self.vy < -JUMP_CUT_VELOCITY then self.vy = -JUMP_CUT_VELOCITY end   -- let go early: a short hop
            self.jumping = false
        end
    end
    self:updateJet()
end

-- Jetpack boots (Settings "jetpack"): in the air, once the jump's own boost
-- is spent, holding A thrusts you up, burning fuel; the gauge fills back up
-- over Settings.jetRefill seconds (slower while you're in the air).
function Player:updateJet()
    if not Settings.on("jetpack") then return end
    local maxFuel = Settings.get("jetFuel") * 30
    self.jetFuel = math.min(self.jetFuel or maxFuel, maxFuel)
    local boosting = self.jumping and self.holdFrames < JUMP_HOLD_FRAMES and self.vy < 0
    local thrusting = isPressed(kA) and not self.onGround and not boosting and self.jetFuel > 0
    if thrusting then
        self.vy = max(self.vy - JET_THRUST, -JET_MAX_RISE)
        self.jumping = false
        self.jetFuel -= 1
        if self.jetFuel % 3 == 0 then
            Effects.smoke(self.position.x + (self.facingLeft and 2 or -2), self.position.y + 2, 2, 3)   -- the boots' flames
        end
    elseif self.jetFuel < maxFuel then
        local rate = maxFuel / (Settings.get("jetRefill") * 30)
        self.jetFuel = math.min(maxFuel, self.jetFuel + rate * (self.onGround and 1 or JET_AIR_REFILL))
    end
    -- the gauge, over your head while it isn't full
    if self.jetFuel < maxFuel then
        self.jetMeter = self.jetMeter or Meter("JET")
        local x, y = self.position.x, self.position.y - 46
        local left = -gfx.getDrawOffset()
        if y < 30 then
            x, y = x + (x - left < 200 and 52 or -52), self.position.y - 12
        end
        self.jetMeter:show(clamp(x, left + 34, left + 366), y, self.jetFuel / maxFuel, self.jetFuel < maxFuel * 0.25)
    elseif self.jetMeter then
        self.jetMeter:hide()
    end
end

-- underwater: every press of A is a stroke upward (from the ground too),
-- and the diver breathes out bubbles
function Player:swim()
    if self.strokeWait > 0 then self.strokeWait -= 1 end
    if justPressed(kA) and self.strokeWait == 0 then
        self.vy = min(self.vy, -SWIM_STROKE_VELOCITY)
        self.strokeWait = SWIM_STROKE_FRAMES
        self.onGround, self.jumping = false, false
        Effects.bubble(self.position.x, self.position.y - STAND_HEIGHT, 1)
    end
    self.breath += 1
    if self.breath >= BREATH_FRAMES then
        self.breath = 0
        local x = self.position.x + (self.facingLeft and -4 or 4)
        Effects.bubble(x, self.position.y - STAND_HEIGHT + 4, 2)
        Effects.bubble(x + 1, self.position.y - STAND_HEIGHT, 1)
    end
end

function Player:applyPhysics()
    local foot = self.foot or FOOTING.normal
    local gravity = GRAVITY_STEP * foot.gravity
    if self.vy > 0 then
        gravity *= FALL_GRAVITY
    end
    if self.jumping and abs(self.vy) < APEX_SPEED then
        gravity *= APEX_GRAVITY
    end
    local maxFall = foot.maxFall
    if self.crouching and not self.onGround and (foot == FOOTING.moon or Settings.get("airDuck") == "fast fall") then
        gravity *= FAST_FALL_GRAVITY   -- ducking drops you like a stone
        maxFall *= FAST_FALL_SPEED
    end
    self.vy += gravity
    if self.dashLeft>0 then
        self.dashLeft-=1
        self.vx=clamp(self.vx,-260,260)
    else self.vx = clamp(self.vx, -foot.maxRun, foot.maxRun) end
    self.vy = clamp(self.vy, -MAX_JUMP_VELOCITY, maxFall)
    if self.spring and self.spring>0 then
        if self.spring==7 then self.vy=-510 end
        self.spring-=1
        if self.vy<0 then self.vy-=45 else self.spring=0 end
    end

    -- advance the run animation faster when moving quickly
    local speed = abs(self.vx)
    if speed < 10 and not self.steering then   -- (while steering, a slow start on ice still counts)
        self.vx = 0
        self.runFrame = 1
    else
        self.runFrame += speed < 140 and 0.5 or 1
        if self.runFrame > 3.5 then self.runFrame = 1 end
    end

    local pos = self.position
    pos.x += self.vx * DT
    -- Ease into a ceiling with room for the outline and boss bar.
    local ceiling = STAND_HEIGHT + (self.bossWave and 24 or 6)
    if self.vy < 0 and pos.y < ceiling + 30 then
        self.vy = max(self.vy, -(pos.y - ceiling) * 8)
    end
    pos.y += self.vy * DT
    if pos.y < ceiling then pos.y, self.vy = ceiling, max(0, self.vy) end

    -- underwater: the surface is as high as you can swim
    local surface = foot.swim and Level.current.physics.surfaceY
    if surface and pos.y - STAND_HEIGHT < surface + 4 then
        pos.y = surface + 4 + STAND_HEIGHT
        if self.vy < 0 then self.vy = 0 end
    end

    if pos.x < PLAYER_MIN_X then
        pos.x, self.vx = PLAYER_MIN_X, 0
    elseif pos.x > PLAYER_MAX_X then
        pos.x, self.vx = PLAYER_MAX_X, 0
    end
end

function Player:moveAndCollide()
    local pos = self.position
    local collisions, count
    pos.x, pos.y, collisions, count = self:moveWithCollisions(pos.x, pos.y)

    self.onGround = false
    for i = 1, count do
        local c = collisions[i]
        local other = c.other
        if other.tag == "cloud" and c.type == gfx.sprite.kCollisionTypeSlide and c.normal.y < 0 then
            self.vy = 0                     -- landed on a cloud
            self.onGround = true
        elseif other.tag == "wall" then
            if c.normal.y < 0 then          -- feet hit the ground
                self.vy = 0
                self.onGround = true
            elseif c.normal.y > 0 then      -- head hit a ceiling
                self.vy = HEAD_BUMP_VELOCITY
            end
            if c.normal.x ~= 0 then         -- ran into a wall
                self.vx = 0
            end
        end
    end
    -- Sprite order is arbitrary. All floor contacts must be resolved
    -- before a falling crate decides whether the catch was airborne.
    for i=1,count do
        local other=collisions[i].other
        if other.tag=="crate" and self.onPickup then self.onPickup(other --[[@as Crate]]) end
    end
    if self.onGround then
        self.coyote = COYOTE_FRAMES
    elseif self.coyote > 0 then
        self.coyote -= 1
    end
end

-- only calls setImage when the frame actually changes
function Player:updateImage()
    local frame
    if self.crouching then
        frame = CROUCH
    elseif not self.onGround then
        frame = JUMP
    elseif self.vx == 0 then
        frame = STAND
    else
        frame = floor(self.runFrame + 1)
    end

    local flip = self.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped
    local stage = self:damageStage()
    local style = Settings.get("playerOutline")
    if frame ~= self.shownFrame or flip ~= self.shownFlip or stage ~= self.shownStage or style ~= self.shownStyle then
        self.shownFrame, self.shownFlip, self.shownStage = frame, flip, stage
        self:setImage(assert(stageImages(style)[stage]:getImage(frame)), flip)
        if style ~= self.shownStyle then
            self.shownStyle = style
            self.pad = OUTLINE_PAD[style]
            self:applyShape()   -- the margin moved the feet in the image
        end
    end
end

function Player:setCrouching(crouching)
    if crouching == self.crouching then return end
    self.crouching = crouching
    self:applyShape()
end

-- Collision box for standing or crouching, minus however far the player
-- has sunk into a foxhole. Sinking draws the sprite lower (its center moves
-- up the image) while the feet stay on the ground for collisions.
function Player:applyShape()
    local height = self.crouching and CROUCH_HEIGHT or STAND_HEIGHT
    local sink, pad = self.sink, self.pad or 0
    local imageH = STAND_HEIGHT + pad   -- (the outline margin is above and to the sides, not below)
    self:setCenter(0.5, (imageH - sink) / imageH)
    self:setCollideRect(pad, imageH - height, SPRITE_WIDTH, height - sink)
end

-- Hold down and crank backward to dig in: the player sinks up to
-- Settings.digDepth pixels and takes less damage. Moving or jumping
-- (`leaving`) climbs out.
function Player:updateDig(leaving)
    if self.dig > 0 and (leaving or not self.onGround) then
        self:climbOut()
        return
    end
    if Crank.docked or not self.onGround or not isPressed(kDown) or not Settings.on("dig") then return end
    if self.foot and self.foot.swim then return end   -- no digging underwater
    if Crank.focus == "dig" and Crank.change < 0 and self.dig < 1 then
        self.dig = min(1, self.dig - Crank.change / DIG_DEGREES)
        if not self.mound then self.mound = DirtMound() end
        if math.random() < 0.3 then
            Effects.smoke(self.position.x + math.random(-10, 10), self.position.y - 2, 1, 3)
        end
    end
    local sink = floor(self.dig * Settings.get("digDepth"))
    if sink ~= self.sink then
        self.sink = sink
        self:applyShape()
    end
    if self.mound then self.mound:place(self.position.x, self.position.y, self.sink) end
end

function Player:climbOut()
    self.dig, self.sink = 0, 0
    self:applyShape()
    if self.mound then
        self.mound:remove()
        self.mound = nil
    end
end

-- how much of a hit gets through: less the deeper the foxhole, and less
-- behind a hijacked vehicle's armour
function Player:damageTaken()
    local taken = 1 - (1 - Settings.get("digDamage")) * self.dig
    if self.vehicle then taken *= 1 - Settings.get("vehicleArmor") end
    return taken
end

-- riding a car or chopper (Settings "vehicleCrates"): any crate touching
-- `vehicle` is picked up (vehicles call this from carry)
function Player:collectCrates(vehicle)
    if not self.onPickup or not Settings.on("vehicleCrates") then return end
    for _, s in ipairs(vehicle:overlappingSprites()) do
        if s.tag == "crate" then self.onPickup(s --[[@as Crate]]) end
    end
end

-- climbing into a hijacked vehicle: says what it gives you
function Player:boarded(vehicle)
    self.vehicle = vehicle
    local lines = {}
    local gun, armour = Settings.get("vehicleGun"), Settings.get("vehicleArmor")
    if gun > 1 then lines[#lines + 1] = ("GUN x%g"):format(gun) end
    if armour > 0 then lines[#lines + 1] = ("ARMOUR +%d%%"):format(math.floor(armour * 100 + 0.5)) end
    lines[#lines + 1] = "A to exit"
    if self.onBoard then self.onBoard(table.concat(lines, "  /  ")) end
end

-- Called by enemy bullets and bombs (bullets always stop on the player).
-- With the shield perk active the hit does no damage.
function Player:hit(bullet)
    if PERKS.INVINCIBLE:isActive() or (Debug and Debug.godMode) then
        return
    end
    Blood(self.position.x, self.position.y)
    Sfx.playerHurt()
    self.health = max(0, self.health - bullet.ammo.damage * self:damageTaken())
    if self.onHurt then self.onHurt(bullet.ammo.source or "Enemy fire") end
end

function Player:heal(amount)
    self.health = min(self.health + amount, self.maxHealth)
end

-- glass cannon: less health for the whole run
function Player:setMaxHealth(n)
    self.maxHealth = n
    self.health = n
end

function Player:getHealth()
    return self.health
end

function Player:isDead()
    return self.health <= 0
end
