import 'enemies/jeep'
import 'crank'
import 'settings'
import 'effects'

local gfx <const> = playdate.graphics
local abs <const>, rand <const> = math.abs, math.random
local isPressed <const>, justPressed <const> = playdate.buttonIsPressed, playdate.buttonJustPressed

local STEP_UP <const> = Jeep.STEP_UP
local THROTTLE <const> = 0.25         -- px/frame of speed per degree/frame of cranking
local ACCEL <const> = 0.15            -- how quickly the speed follows the crank
local BOARD_DEGREES <const> = 30      -- crank this much while touching it to get in
local PARKED_FRAMES <const> = 20 * 30 -- an empty jeep stays this long
local FUEL_FRAMES <const> = 30 * 30   -- then it runs dry under you
local RAM_SPEED <const> = 2.5         -- faster than this, it runs enemies over
local RAM_DAMAGE <const> = 40
local HOP_OUT_VY <const> = -260

-- What's left of the general's jeep, snow carrier or sub (Settings
-- "jeepRide"). Walk up to it and crank to climb in. Crank forward (clockwise) to drive the way it
-- faces, backward to reverse; how fast you crank is the throttle. Left and
-- right turn it around, A hops out. Runs enemies over, and runs out of
-- fuel after a while.
class("RideJeep").extends(gfx.sprite)

function RideJeep.enabled()
    return Settings.on("jeepRide")
end

-- modelName: which of Jeep.MODELS it was ("jeep" by default)
function RideJeep:init(x, y, facingLeft, modelName)
    RideJeep.super.init(self)
    self.model = Jeep.MODELS[modelName or "jeep"]
    local m = self.model
    self.tag = "ridejeep"
    self:setTag(STREAM_PASS_THROUGH)
    Crank.watch(self)
    self.clearsOnLevelChange = true
    self.facingLeft = facingLeft
    self.speed, self.vy = 0, 0
    self.frame = 0
    self.wheel = 0
    self.boarding = 0
    self.state = "parked"     -- "parked", "driven" or "gone"
    self.lifeLeft = PARKED_FRAMES
    self.fuel = FUEL_FRAMES
    self.hinted = false
    self:setImage(m.empty[1], facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped)
    self:setCenter(0.5, 1)
    self:setCollideRect(4, m.h - m.bodyTop, m.w - 8, m.bodyTop)
    self:setZIndex(Z.PLAYER - 1)
    self:moveTo(x, y)
    self:add()
    self.fuelMeter = Meter("FUEL")
    self.fuelMeter:hide()
end

function RideJeep:touchingPlayer()
    for _, s in ipairs(self:overlappingSprites()) do
        if s.tag == "player" then return s --[[@as Player]] end
    end
end

function RideJeep:update()
    self.frame += 1
    if self.state == "driven" then return end   -- carry() drives it, from the player's step

    -- parked: settle on the ground, smoke, wait for the player
    self:fall()
    if self.frame % 11 == 0 then Jeep.puff(self --[[@as any]], self.x + rand(-8, 8), self.y - self.model.bodyTop, 2, 4) end
    self.lifeLeft -= 1
    if self.lifeLeft <= 0 then self:destroy() return end
    if self.lifeLeft < 60 then self:setVisible(self.lifeLeft % 6 >= 3) end

    local player = Crank.focus == self and self:touchingPlayer()
    if player and not player.vehicle and not Crank.docked then
        self.boarding += abs(Crank.change)
        if self.boarding >= BOARD_DEGREES then self:board(player) end
    else
        self.boarding = 0
    end
end

function RideJeep:board(player)
    self.state = "driven"
    self.boarding = 0
    self:setVisible(true)
    player:climbOut()
    player:boarded(self)
    player.vx, player.vy = 0, 0
    player:setZIndex(Z.PLAYER - 2)   -- sits down behind the bodywork
end

-- gravity and the ground; returns true when on the ground
function RideJeep:fall()
    -- The collision box ends at the wheels. A solid tile directly under
    -- the centre proves support without another sweep through the player,
    -- crates and bullets. Gaps and overhangs still use the full box.
    if self.vy == 0 and self.y < DISPLAY_HEIGHT and Map.current:groundY(self.x) == self.y then
        return true
    end
    self.vy += self.model.gravity
    local _, _, collisions, count = self:moveWithCollisions(self.x, self.y + self.vy)
    local onGround = false
    for i = 1, count do
        local c = collisions[i]
        if c.other.tag == "wall" and c.normal.y ~= 0 then
            self.vy = 0
            onGround = c.normal.y < 0 or onGround
        end
    end
    if self.y > DISPLAY_HEIGHT + self.model.h then self:destroy() end
    return onGround
end

-- On level road one conservative query can rule out both a collision
-- and a pickup. Any other object in the sweep (including wrecks and
-- crates) leaves movement and collection to the normal collision path.
local function clearRoad(ride, player, x, y, dx, m)
    local goal = x + dx
    if ride.vy ~= 0 or y >= DISPLAY_HEIGHT or goal < m.w/2 or goal > WORLD_MAX_X-m.w/2
        or Map.current:groundY(goal) ~= y then return false end
    local hits = gfx.sprite.querySpritesInRect(math.min(x,goal) - m.w/2, y-m.h, m.w + abs(dx), m.h)
    for i=1,#hits do
        if hits[i] ~= ride and hits[i] ~= player then return false end
    end
    return true
end

-- Called from Player:step while the player is in it: drives, then sits
-- the player in the seat.
function RideJeep:carry(player)
    if justPressed(playdate.kButtonA) or self.fuel <= 0 or self.state == "gone" then
        if self.fuel <= 0 then Popup(self.x, self.y - self.model.h - 10, {"OUT OF GAS"}) end
        self:hopOut(player)
        return
    end
    self.fuel -= 1

    -- left/right turn it around (only when nearly stopped)
    if abs(self.speed) < 1 then
        if isPressed(playdate.kButtonLeft) then self.facingLeft = true end
        if isPressed(playdate.kButtonRight) then self.facingLeft = false end
    end
    local dir = self.facingLeft and -1 or 1
    local top = Settings.get("jeepSpeed")
    local target = Crank.docked and 0 or clamp(Crank.change * THROTTLE, -top, top)
    self.speed += (target - self.speed) * ACCEL

    -- drive: up steps, but never off into a void like the pit
    local move = self.speed * dir
    local heading = move >= 0 and 1 or -1
    if abs(move) > 0.1 and not Jeep.groundAhead(self --[[@as any]], heading) then
        move, self.speed = 0, 0
    end
    local x0, y0, m = self.x, self.y, self.model
    local clear = clearRoad(self, player, x0, y0, move, m)
    if clear then
        self:moveTo(x0+move, y0)
    else
        local _, _, collisions, count = self:moveWithCollisions(x0+move, y0)
        for i = 1, count do
            if collisions[i].other.tag ~= "wall" then self:runOver(collisions[i].other) end
        end
        if abs(move) > 0.5 and abs(self.x - x0) < abs(move) * 0.5 then
            if not Jeep.blockedAt(self --[[@as any]], self.x + heading * 6, self.y - STEP_UP) then
                self:moveTo(self.x + heading * 4, self.y - STEP_UP + 1)   -- up the step
            else
                self.speed = 0
            end
        end
    end
    local travel = self.x - x0
    if abs(travel) > 1 then
        if self.lastMove and travel * self.lastMove < 0 and RunClock.frame - self.lastMoveTick < 12 then
            for _, h in ipairs(Debug.game.helicopters) do
                if abs(h:centerX() - self.x) < 75 and h.y < self.y
                    and (h.phase == "aim" or h.phase == "strafe" or h.phase == "bomb") then
                    Effects.smoke(self.x - heading * 14, self.y - 2, 4, 5)
                    Mastery.earn("jeep")
                    break
                end
            end
        end
        self.lastMove, self.lastMoveTick = travel, RunClock.frame
    end
    if not clear then
        local minX, maxX = m.w / 2, WORLD_MAX_X - m.w / 2
        if self.x < minX or self.x > maxX then self:moveTo(clamp(self.x, minX, maxX), self.y) end
        self:fall()
    end
    if self.state == "gone" then
        self:hopOut(player)
        return
    end

    -- wheels turn with the speed; exhaust when you gun it
    self.wheel += abs(self.speed) / 4
    local flip = self.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped
    local pose = math.floor(self.wheel) % 2 + 1
    if pose ~= self.shownWheel or flip ~= self.shownFlip then
        self.shownWheel, self.shownFlip = pose, flip
        self:setImage(m.empty[pose], flip)
    end
    if abs(target) > 2 and self.frame % (Debug.game.busy and 12 or 4) == 0 then
        Jeep.puff(self --[[@as any]], self.x - heading * m.w / 2, self.y - 6, 1, 4)
    end
    self.fuelMeter:show(self.x, self.y - m.h - 26, self.fuel / FUEL_FRAMES, self.fuel < 5 * 30)

    -- the player rides in the seat
    player.facingLeft = self.facingLeft
    player.position.x, player.position.y = self.x + m.seat.x * dir, self.y + m.seat.y
    player.vx, player.vy = 0, 0
    player.onGround = true
    player:setCrouching(true)        -- the crouch frame reads as sitting
    player:moveTo(player.position.x, player.position.y)
    if not clear then player:collectCrates(self) end
end

-- anything on foot in the way gets run over
function RideJeep:runOver(other)
    if abs(self.speed) < RAM_SPEED then return end
    local tag = other.tag
    if (tag == "soldier" or tag == "jeep" or tag == "gunner") and other.isAlive and other:isAlive() then
        other:hit({ammo = {damage = RAM_DAMAGE}})
        Effects.shake(6, 3)
    end
end

function RideJeep:hopOut(player)
    player.vehicle = nil
    player:setZIndex(Z.PLAYER)
    player:setCrouching(false)
    player.vy, player.vx = HOP_OUT_VY, 0
    player.onGround = false
    player.position.y = self.y - self.model.bodyTop - 2
    self.fuelMeter:hide()
    if self.state ~= "gone" then
        self.state = "parked"
        self.speed = 0
        self.lifeLeft = math.min(self.lifeLeft, 5 * 30)
        if self.fuel <= 0 then self.lifeLeft = 60 end
    end
end

-- the level changed under it: drop the player where they are
function RideJeep:eject()
    local player = Player.current
    if player and player.vehicle == self then self:hopOut(player) end
    self:destroy()
end

function RideJeep:destroy()
    Crank.forget(self)
    self.state = "gone"
    self.fuelMeter:remove()
    self:remove()
end

function RideJeep:collisionResponse(other)
    if other.tag == "wall" then return gfx.sprite.kCollisionTypeSlide end
    return gfx.sprite.kCollisionTypeOverlap
end
