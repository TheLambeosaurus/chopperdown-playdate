import 'ammo/bullet'
import 'library/AnimatedSprite'
import 'settings'

local gfx <const> = playdate.graphics
local cos <const>, sin <const>, rad <const>, floor <const> = math.cos, math.sin, math.rad, math.floor

local ROTATION_STEP <const> = 4   -- (re-rotated only when the snapped angle changes: AnimatedSprite:setTurn)
local FRAME_MS <const> = 1000 / 30
-- barrel tip relative to the image center, before rotation (from the art:
-- the 60x40 cell's barrel ends at x=52, y=15)
local MUZZLE_FORWARD <const>, MUZZLE_SIDE <const> = 22, -5
local BARREL_X <const>, BARREL_Y <const> = 10, 5

-- where the gun hangs under a full-size helicopter, from its top-left
local MOUNT <const> = {
    left = {x = 40, y = 60},
    right = {x = 95, y = 60},
    leftTilted = {x = 50, y = 67},    -- nose-up while flying away
    rightTilted = {x = 85, y = 67},
}

-- Settings "heliGun" turret: a compact chin turret, drawn in code: a ball
-- that pivots at its own middle with a short three-barrel gun, tucked up
-- under the nose (the classic gun hung below the skids, out along the aim)
local TURRET_R <const> = 17           -- the image is 2R wide: the pivot in the middle
local TURRET_H <const> = 14
local TURRET_MUZZLE <const> = 15      -- barrel tip, from the pivot
local TURRET_MOUNT <const> = {
    left = {x = 40, y = 52},
    right = {x = 96, y = 52},
    leftTilted = {x = 48, y = 58},
    rightTilted = {x = 88, y = 58},
}

-- frames 1-6: the barrels spinning; 7: the hit flash
local function turretFrame(spin, flash)
    local img = gfx.image.new(TURRET_R * 2, TURRET_H, gfx.kColorClear)
    local cx, cy = TURRET_R, TURRET_H // 2
    local black, white = gfx.kColorBlack, gfx.kColorWhite
    gfx.pushContext(img)
        -- white edge round it all, so it reads on any sky
        gfx.setColor(white)
        gfx.fillRoundRect(cx, cy - 4, TURRET_MUZZLE + 2, 9, 2)
        gfx.fillCircleAtPoint(cx, cy, 7)
        -- the barrels: three, one of them catching the light as they spin
        gfx.setColor(black)
        gfx.fillRect(cx + 3, cy - 3, TURRET_MUZZLE - 3, 7)
        gfx.setColor(white)
        local lit = spin % 3
        for i = 0, 2 do
            if i ~= lit then gfx.drawLine(cx + 5, cy - 2 + i * 2, cx + TURRET_MUZZLE - 2, cy - 2 + i * 2) end
        end
        gfx.setColor(black)
        gfx.fillRect(cx + 9, cy - 4, 3, 9)                         -- the clamp ring
        gfx.fillRect(cx + TURRET_MUZZLE - 1, cy - 3, 2, 7)          -- the muzzle cap
        -- the ball turret
        gfx.setColor(flash and white or black)
        gfx.fillCircleAtPoint(cx, cy, 6)
        gfx.setColor(flash and black or white)
        gfx.drawCircleAtPoint(cx, cy, 3)
        gfx.fillRect(cx - 1, cy - 1, 2, 2)
    gfx.popContext()
    return img
end

local turretTables = {}
local function turretTable(scale)
    if turretTables[scale] then return turretTables[scale] end
    local t = gfx.imagetable.new(7)
    for i = 1, 7 do
        local img = turretFrame(i - 1, i == 7)
        t:setImage(i, scale == 1 and img or img:scaledImage(scale))
    end
    turretTables[scale] = t
    return t
end

-- The helicopter's gun. By default it aims at its target (the player) and
-- fires on the interval set by the difficulty. Attack patterns can fix its
-- angle (strafing), change the fire rate, or fire single shots (sniper).
-- `scale` shrinks it for smaller helicopters; `mount` (like MOUNT) puts it
-- somewhere else on whatever carries it (a boat's bow).
class("MiniGun").extends(AnimatedSprite)

-- the turret's frames for each size of helicopter, drawn at start-up
function MiniGun.prepare()
    for _, scale in ipairs({1, 0.6, 0.45}) do turretTable(scale) end
end

function MiniGun:init(fireIntervalMS, ammo, scale, mount)
    self.scale = scale or 1
    self.turret = Settings.get("heliGun") == "turret"
    if self.turret then
        self.mount = mount or TURRET_MOUNT
        self.barrelX, self.barrelY = 0, 0          -- (it pivots at its middle)
        self.muzzleForward, self.muzzleSide = TURRET_MUZZLE, 0
        MiniGun.super.init(self, turretTable(self.scale))
    else
        self.mount = mount or MOUNT
        self.barrelX, self.barrelY = BARREL_X, BARREL_Y
        self.muzzleForward, self.muzzleSide = MUZZLE_FORWARD, MUZZLE_SIDE
        MiniGun.super.init(self, Assets.scaledImagetable("images/guns/minigun", self.scale))
    end

    self.baseIntervalFrames = fireIntervalMS / FRAME_MS
    self.fireIntervalFrames = self.baseIntervalFrames
    self.ammo = ammo
    self.shooting = false
    self.sinceShot = 0
    self.angle = 90
    self.fixedAngle = nil
    self.shownAngle = nil
    self.paused = false   -- set by the helicopter while it's stunned

    self:addState("shoot", nil, nil, {tickStep = 3, frames = {1,2,3,4,5,6}, loop = true})
    self:addState("hit", nil, nil, {frames = {7,7,7}, loop = false, nextAnimation = "shoot"})
    self:setZIndex(Z.GUN)
    self:changeState("shoot", true)
end

function MiniGun:startShooting(intervalFrames)
    self.shooting = true
    self.sinceShot = 0
    self.fireIntervalFrames = intervalFrames or self.baseIntervalFrames
end

function MiniGun:stopShooting()
    self.shooting = false
end

-- nil = aim at the target; otherwise always point this way
function MiniGun:setFixedAngle(angle)
    self.fixedAngle = angle
end

function MiniGun:flashHit()
    self:changeState("hit", true)
end

-- heliX/heliY: helicopter's top-left corner; (targetX, targetY): what to aim at
function MiniGun:track(heliX, heliY, facingLeft, tilted, targetX, targetY)
    local mount
    local mounts = self.mount
    if facingLeft then
        mount = tilted and mounts.leftTilted or mounts.left
    else
        mount = tilted and mounts.rightTilted or mounts.right
    end
    local s = self.scale
    local x, y = heliX + mount.x * s, heliY + mount.y * s
    if not self.turret then
        local a = rad(self.angle)
        x, y = x + self.barrelX * s * cos(a), y + self.barrelY * s * sin(a)
    end
    self:moveTo(x, y)

    self.angle = self.fixedAngle or angleTo(self.x, self.y, targetX, targetY)
    -- Exact aim is used above and for every shot. The little turret
    -- only needs a coarser visual rotation when the frame is busy.
    local game = Debug.game
    local screenX = x + (game and game.offsetX or 0)
    self.offscreen = screenX < -32 or screenX > DISPLAY_WIDTH + 32 or y < -32 or y > DISPLAY_HEIGHT + 32
    if self.offscreen then return end
    local step = game and game.busy and 12 or ROTATION_STEP
    local snapped = floor(self.angle / step + 0.5) * step
    if snapped ~= self.shownAngle then
        self.shownAngle = snapped
        self:setTurn(snapped)
    end
end

-- where bullets come out: the barrel tip, rotated with the gun
function MiniGun:muzzle()
    local a = rad(self.angle)
    local c, s = cos(a), sin(a)
    local f, side = self.muzzleForward * self.scale, self.muzzleSide * self.scale
    return self.x + f * c - side * s, self.y + f * s + side * c
end

-- one shot now with the given ammo (the sniper's heavy round)
function MiniGun:fireOnce(ammo)
    local mx, my = self:muzzle()
    Bullet(mx, my, self.angle, ammo or self.ammo)
    Sfx.enemyGun()
end

function MiniGun:update()
    -- counted in frames so slow-mo slows the fire rate too
    if self.paused then return end   -- helicopter stunned
    if self.shooting then
        self.sinceShot += enemyTimeScale()
        if self.sinceShot >= self.fireIntervalFrames then
            self.sinceShot -= self.fireIntervalFrames
            self:fireOnce()
        end
    end
    -- Under pressure keep a quiet mount still. Hits and firing animate
    -- immediately, and tracking above always follows the live position.
    if not self.offscreen and (self.shooting or self.currentState ~= "shoot" or not Debug.game.busy) then
        updateEnemyAnimation(self)
    end
end
