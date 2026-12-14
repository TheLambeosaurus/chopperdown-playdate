import 'effects'

local gfx <const> = playdate.graphics

local GRAVITY <const> = 0.3
local DRIFT <const> = 0.6         -- share of the helicopter's speed a bomb keeps
local GROUND_Y <const> = 210      -- roughly where bombs land (for aiming)
local BLAST_SIZE <const> = 14
local BLAST_RADIUS <const> = 30   -- hurts the player this close to the impact
local DAMAGE <const> = 12

-- Dropped by the bomber (falls carrying part of the helicopter's speed),
-- or thrown by the jeep's general (given its own vx and vy). Explodes on
-- the ground, hurting the player if they're close.
class("Bomb").extends(gfx.sprite)

Bomb.GRAVITY = GRAVITY

-- Where a bomb dropped now from (x, y) at helicopter speed vx would land.
function Bomb.landingX(x, y, vx)
    local fallFrames = math.sqrt(2 * math.max(GROUND_Y - y, 0) / GRAVITY)
    return x + vx * DRIFT * fallFrames
end

-- vy given: thrown, with exactly (vx, vy); otherwise dropped from a helicopter
function Bomb:init(x, y, vx, vy)
    Bomb.super.init(self)
    self.tag = "bomb"
    if vy then
        self.vx, self.vy = vx, vy
    else
        self.vx, self.vy = (vx or 0) * DRIFT, 0
    end
    local img = gfx.image.new(8, 10, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(gfx.kColorWhite)
        gfx.fillEllipseInRect(0, 2, 8, 8)
        gfx.fillRect(1, 0, 6, 4)
        gfx.setColor(gfx.kColorBlack)
        gfx.fillEllipseInRect(1, 3, 6, 6)
        gfx.fillRect(2, 1, 4, 2)   -- tail fin
    gfx.popContext()
    self:setImage(img)
    self:setCollideRect(1, 1, 6, 8)
    self:setZIndex(Z.WEATHER + 2)
    self:moveTo(x, y)
    self:add()
end

function Bomb:update()
    local scale = enemyTimeScale()
    self.vy += GRAVITY * scale
    local _, _, collisions, count = self:moveWithCollisions(self.x + self.vx * scale, self.y + self.vy * scale)
    for i = 1, count do
        local tag = collisions[i].other.tag
        if tag == "wall" or tag == "player" then
            self:explode()
            return
        end
    end
    if self.y > DISPLAY_HEIGHT or isOutOfWorld(self.x, math.max(self.y, 0)) then
        self:remove()
    end
end

function Bomb:explode()
    Effects.blast(self.x, self.y, BLAST_SIZE)
    Sfx.smallBlast()
    local r = BLAST_RADIUS
    for _, s in ipairs(gfx.sprite.querySpritesInRect(self.x - r, self.y - r, r * 2, r * 2)) do
        if s.tag == "player" then
            (s --[[@as Player]]):hit({ammo = {source = "Bomb", damage = DAMAGE}})
        end
    end
    self:remove()
end

function Bomb:collisionResponse()
    return gfx.sprite.kCollisionTypeOverlap
end
