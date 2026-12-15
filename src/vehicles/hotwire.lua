import 'library/AnimatedSprite'
import 'helicopter/art'
import 'vehicles/playerheliart'
import 'crank'
import 'settings'
import 'effects'

local gfx <const> = playdate.graphics
local abs <const>, max <const> = math.abs, math.max
local isPressed <const>, justPressed <const> = playdate.buttonIsPressed, playdate.buttonJustPressed

-- hotwiring a wreck (Settings "hotwire")
local FAST_DEGREES <const> = 12          -- only cranking faster than this (deg/frame) turns the engine over
local START_DEGREES <const> = 1440       -- four fast turns get it running
local FADE <const> = 0.006               -- progress lost per frame when you stop
local REACH <const> = 40                 -- how close the player must be

-- flying it
local ACCEL <const>, DRAG <const>, MAX_SPEED <const> = 0.6, 0.9, 5
local TAKEOFF_FRAMES <const> = 30
local MIN_Y <const>, MAX_Y <const> = 0, 140
local DOOR_X <const>, DOOR_Y <const> = PlayerHeliArt.DOOR_X, PlayerHeliArt.DOOR_Y   -- where you sit

Hotwire = {}

-- can a wreck from this kind ("gunship" or "boss") be hotwired?
function Hotwire.allowed(kind)
    local mode = Settings.get("hotwire")
    return mode == "any" or (mode == "boss" and kind == "boss")
end

-- One frame of a player trying to hotwire `wreck` (a Wreck with
-- .hotwire progress). Crank fast nearby to fill the meter; stopping lets it
-- drain. Returns true when the engine catches.
function Hotwire.update(wreck)
    local player = Player.current
    local near = Crank.focus == wreck and player and not player.vehicle and not Crank.docked
        and abs(player.position.x - wreck.x) < REACH and abs(player.position.y - wreck.y) < 30
    if not near then
        wreck.hotwire = max(0, wreck.hotwire - FADE)
        if wreck.meter then wreck.meter:hide() end
        return false
    end
    if not wreck.meter then
        wreck.meter = Meter("HOTWIRE")
    end
    local turned = abs(Crank.change)
    if turned >= FAST_DEGREES then
        wreck.hotwire += turned / START_DEGREES
        if math.random() < 0.3 then Effects.smoke(wreck.x + math.random(-10, 10), wreck.y - 14, 2, 5) end
    else
        wreck.hotwire = max(0, wreck.hotwire - FADE)
    end
    wreck.meter:show(wreck.x, wreck.y - wreck.height - 10, wreck.hotwire, false)
    if wreck.hotwire >= 1 then
        wreck.meter:remove()
        PlayerHeli(wreck.x, wreck.y, player)
        return true
    end
    return false
end

-- --------------------------------------------------------- player's heli

-- A hotwired helicopter the player flies for Settings.hotwireSeconds: the
-- d-pad flies it, your gun fires from the door as usual, A bails out.
-- When the fuel runs out you drop out and it flies off. Drawn as your own
-- rescue chopper (vehicles/playerheliart), tilting as it flies.
class("PlayerHeli").extends(gfx.sprite)

function PlayerHeli:init(x, groundY, player)
    PlayerHeli.super.init(self)
    self.frames = PlayerHeliArt.frames()
    self.turn, self.tilt = 1, 2
    self:setImage(self.frames[2][1])
    self.tag = "playerheli"
    self:setTag(STREAM_PASS_THROUGH)
    self.clearsOnLevelChange = true
    self:setCenter(0, 0)
    self:setZIndex(Z.HELICOPTER)
    self.vx, self.vy = 0, 0
    self.phase = "takeoff"
    self.frame = 0
    self.fuelFrames = Settings.get("hotwireSeconds") * 30
    self.fuel = self.fuelFrames
    self.facingLeft = false
    self:moveTo(x - self.width / 2, groundY - self.height)
    self:setCollideRect(4, 4, self.width - 8, self.height - 8)   -- (for picking up crates it flies into)
    self:add()
    self.fuelMeter = Meter("FUEL")
    self.player = player
    player:climbOut()
    player:boarded(self)

    Effects.shake(8, 2)
end

function PlayerHeli:face(left)
    self.facingLeft = left
end

-- spins the rotors, tilts with the speed (nose into the way it's going)
function PlayerHeli:updateAnimation()
    self.turn = self.turn % 4 + 1
    local forward = self.facingLeft and -self.vx or self.vx
    self.tilt = forward > 1.5 and 1 or (forward < -1.5 and 3 or 2)
    self:setImage(self.frames[self.tilt][self.turn], self.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped)
    -- downwash kicking up dust when it's low
    if self.turn == 1 and Map.current then
        local cx = self.x + self.width / 2
        local ground = Map.current:groundY(cx)
        if ground - (self.y + self.height) < 50 then Effects.smoke(cx + math.random(-30, 30), ground - 3, 3, 4) end
    end
end

-- Called from Player:step while the player is aboard.
function PlayerHeli:carry(player)
    self.frame += 1
    if self.phase == "takeoff" then
        self:moveBy(0, -2)
        if self.frame >= TAKEOFF_FRAMES then self.phase = "fly" end
    else
        if justPressed(playdate.kButtonA) or self.fuel <= 0 then
            if self.fuel <= 0 then Popup(self.x + self.width / 2, self.y + self.height, {"OUT OF FUEL!"}) end
            if self.fuel > 0 then player.bailUntil = RunClock.frame + 35 end
            self:bailOut(player)
            return
        end
        self.fuel -= 1
        local ax = (isPressed(playdate.kButtonRight) and 1 or 0) - (isPressed(playdate.kButtonLeft) and 1 or 0)
        local ay = (isPressed(playdate.kButtonDown) and 1 or 0) - (isPressed(playdate.kButtonUp) and 1 or 0)
        self.vx = clamp((self.vx + ax * ACCEL) * DRAG, -MAX_SPEED, MAX_SPEED)
        self.vy = clamp((self.vy + ay * ACCEL) * DRAG, -MAX_SPEED, MAX_SPEED)
        if ax ~= 0 then self:face(ax < 0) end
        local x = clamp(self.x + self.vx, TILE_SIZE, WORLD_MAX_X - self.width)
        local y = clamp(self.y + self.vy, MIN_Y, MAX_Y)
        self:moveTo(x, y)
    end
    self:updateAnimation()
    self.fuelMeter:show(self.x + self.width / 2, math.max(26, self.y - 8), self.fuel / self.fuelFrames, self.fuel < 3 * 30)

    player.facingLeft = self.facingLeft
    player.position.x = self.x + self.width * DOOR_X
    player.position.y = self.y + self.height * DOOR_Y
    player.vx, player.vy = 0, 0
    player.onGround = false   -- airborne kills count
    player:setCrouching(true)  -- sitting in the door
    player:moveTo(player.position.x, player.position.y)
    player:collectCrates(self)
end

function PlayerHeli:bailOut(player)
    player.vehicle = nil
    player:setCrouching(false)
    player.vx, player.vy = self.vx * 20, 0
    player.onGround = false
    self.fuelMeter:remove()
    self.phase = "leave"
end

-- after the player bails out it flies off on its own
function PlayerHeli:update()
    if self.phase ~= "leave" then return end
    self:updateAnimation()
    self:moveBy(self.facingLeft and -4 or 4, -2)
    if self.y < -self.height - 10 or self.x < -self.width or self.x > WORLD_MAX_X + 10 then
        self:remove()
    end
end

-- the round ended or the level changed mid-flight: drop the player where they are
function PlayerHeli:eject()
    if self.player.vehicle == self then self:bailOut(self.player) end
    self:remove()
end
