import 'effects'

local gfx <const> = playdate.graphics
local abs <const> = math.abs

local FALL_SPEED <const> = 1.3
local WALK_SPEED <const> = 0.8
local SHOOT_RANGE <const> = 150
local KEEP_DISTANCE <const> = 70       -- stops walking this close
local SHOOT_EVERY <const> = 70         -- frames
local CHEST_HEIGHT <const> = 26        -- shots fly this far above their feet: crouch under them
local HEALTH <const> = 10
local W <const>, H <const> = 11, 18
local AMMO <const> = {source = "Paratrooper", damage = 6, speed = 3, isPlayerShooting = false}

-- 11x18 soldier frames, facing right (flipped for left)
local function soldierImage(pose)
    local img = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillEllipseInRect(2, 0, 7, 5)        -- helmet
        gfx.fillRect(3, 4, 5, 2)                 -- face shadow
        gfx.fillRect(3, 6, 5, 6)                 -- body
        if pose == "shoot" then
            gfx.fillRect(7, 7, 4, 2)             -- rifle out front
        else
            gfx.drawLine(4, 7, 3, 11)            -- arm down
        end
        if pose == "walk1" then
            gfx.drawLine(4, 12, 2, 17)
            gfx.drawLine(6, 12, 8, 17)
        elseif pose == "fall" then
            gfx.drawLine(4, 12, 3, 17)
            gfx.drawLine(6, 12, 7, 17)
            gfx.drawLine(3, 6, 0, 2)             -- arms up holding the lines
            gfx.drawLine(7, 6, 10, 2)
        else
            gfx.drawLine(4, 12, 4, 17)
            gfx.drawLine(6, 12, 6, 17)
        end
        if pose == "dead" then
            img:clear(gfx.kColorClear)
            gfx.fillRect(0, 13, 11, 4)           -- lying down
            gfx.fillEllipseInRect(0, 12, 5, 5)
        end
    gfx.popContext()
    return img
end

local function chuteImage()
    local img = gfx.image.new(23, 14, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillEllipseInRect(0, 0, 23, 10)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(2, 2, 19, 10)
        gfx.setColor(gfx.kColorBlack)
        gfx.drawLine(2, 6, 7, 13)
        gfx.drawLine(20, 6, 15, 13)
    gfx.popContext()
    return img
end


local IMAGES <const> = {
    fall = soldierImage("fall"), walk1 = soldierImage("walk1"), walk2 = soldierImage("walk2"),
    shoot = soldierImage("shoot"), dead = soldierImage("dead"), chute = chuteImage(),
}

-- A soldier who parachutes in, walks toward the player and shoots at chest
-- height. Crouch or jump to dodge; any of the player's shots can kill them.
class("Paratrooper").extends(gfx.sprite)

function Paratrooper:init(x, y)
    Paratrooper.super.init(self)
    self.tag = "soldier"
    self.health = HEALTH
    ---@type fun(soldier: Paratrooper)? set by Game: scores the kill
    self.onKilled = nil
    self.state = "fall"
    self.facingLeft = false
    self.frame = 0
    self.sinceShot = SHOOT_EVERY / 2
    self.targetX, self.targetY = x, y
    self:setImage(IMAGES.fall)
    self:setCenter(0.5, 1)                      -- position = feet
    self:setCollideRect(0, 0, W, H)
    self:setZIndex(Z.PLAYER - 1)
    self:moveTo(x, y)
    self:add()

    self.chute = gfx.sprite.new(IMAGES.chute)
    self.chute:setCenter(0.5, 1)
    self.chute:setZIndex(Z.PLAYER - 1)
    self.chute:add()
end

function Paratrooper:setTarget(x, y)
    self.targetX, self.targetY = x, y
end

-- the point the player's gun aims at
function Paratrooper:aimPoint()
    return self.x, self.y - H / 2
end

function Paratrooper:isAlive()
    return self.state ~= "dead"
end

function Paratrooper:update()
    local scale = enemyTimeScale()
    self.frame += 1
    if self.state == "fall" then
        local _, _, collisions, count = self:moveWithCollisions(self.x, self.y + FALL_SPEED * scale)
        self.chute:moveTo(self.x, self.y - H + 2)
        for i = 1, count do
            if collisions[i].other.tag == "wall" and collisions[i].normal.y < 0 then
                self.state = "walk"
                self.chute:remove()
            end
        end
        if self.y > DISPLAY_HEIGHT + H then self:destroy() end
    elseif self.state == "walk" or self.state == "shoot" then
        self.facingLeft = self.targetX < self.x
        local flip = self.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped
        local dx = self.targetX - self.x
        local sameLevel = abs(self.targetY - self.y) < 12
        if abs(dx) < SHOOT_RANGE and sameLevel then
            self.state = "shoot"
            self:setImage(IMAGES.shoot, flip)
            self.sinceShot += scale
            if self.sinceShot >= SHOOT_EVERY then
                self.sinceShot = 0
                Bullet(self.x + (self.facingLeft and -6 or 6), self.y - CHEST_HEIGHT, self.facingLeft and 180 or 0, AMMO)
                Sfx.enemyGun()
            end
        else
            self.state = "walk"
        end
        if self.state == "walk" or abs(dx) > KEEP_DISTANCE then
            local step = (dx < 0 and -WALK_SPEED or WALK_SPEED) * scale
            -- gravity keeps them on the ground; walls stop them
            self:moveWithCollisions(self.x + step, self.y + 2)
            if self.state == "walk" then
                self:setImage((self.frame // 8) % 2 == 0 and IMAGES.walk1 or IMAGES.walk2, flip)
            end
        end
    elseif self.state == "dead" then
        self.deadFrames += 1
        if self.deadFrames > 45 then self:destroy() end
    end
end

-- Called by the player's shots. Returns false if it should pass through.
function Paratrooper:hit(shot)
    if self.state == "dead" then return false end
    local damage = shot.ammo.damage * (shot.damageScale or 1)
    damage *= playerDamageScale()
    self.health -= damage
    Effects.impact(self.x, self.y - H / 2)
    if self.health <= 0 then
        self.state = "dead"
        self.deadFrames = 0
        self:clearCollideRect()
        self.chute:remove()
        self:setImage(IMAGES.dead, self.facingLeft and gfx.kImageFlippedX or gfx.kImageUnflipped)
        if self.onKilled then self.onKilled(self) end
    end
    return true
end

function Paratrooper:destroy()
    self.chute:remove()
    self:remove()
    self.removed = true
end

function Paratrooper:collisionResponse(other)
    if other.tag == "wall" then return gfx.sprite.kCollisionTypeSlide end
    return gfx.sprite.kCollisionTypeOverlap
end
