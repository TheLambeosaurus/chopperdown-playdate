import 'effects'

local gfx <const> = playdate.graphics
local rand <const> = math.random

local LIFETIME_FRAMES <const> = 50
local GRAVITY <const> = 0.45
local MAIN_BLAST_SIZE <const> = 34
-- smaller blasts that go off across the hull after the first one
local FOLLOW_UPS <const> = {{frame = 4, size = 16}, {frame = 9, size = 13}}

local SHEETS <const> = {
    left = Assets.imagetable("images/helicopter-explosion-left"),
    right = Assets.imagetable("images/helicopter-explosion-right"),
}
local CHUNK <const> = 3   -- the sheet's tiles go in chunks this many across (fewer sprites)

-- the sheet's tiles joined into chunks, CHUNK tiles across: {image, x, y}
local chunkCache = {}
local function chunks(sheet)
    if chunkCache[sheet] then return chunkCache[sheet] end
    local columns, rows = sheet:getSize()
    local tileW, tileH = sheet[1]:getSize()
    local out = {}
    for row = 0, rows - 1 do
        for col = 0, columns - 1, CHUNK do
            local n = math.min(CHUNK, columns - col)
            local img = gfx.image.new(tileW * n, tileH, gfx.kColorClear)
            gfx.pushContext(img)
                for k = 0, n - 1 do sheet[row * columns + col + k + 1]:draw(k * tileW, 0) end
            gfx.popContext()
            out[#out + 1] = {img, col * tileW, row * tileH}
        end
    end
    chunkCache[sheet] = out
    return out
end

-- The helicopter blowing apart: a fireball and shake, follow-up blasts,
-- and the hull broken into tiles that are thrown up and out, then fall.
class("Explosion").extends(gfx.sprite)

function Explosion:init(x, y, facingLeft)
    Explosion.super.init(self)

    local sheet = facingLeft and SHEETS.left or SHEETS.right
    local columns, rows = sheet:getSize()
    local tileW, tileH = sheet[1]:getSize()
    self.width_, self.height_ = columns * tileW, rows * tileH
    self.originX, self.originY = x, y
    local centerX, centerY = self.width_ / 2, self.height_ / 2

    self.pieces = {}
    for i, chunk in ipairs(chunks(sheet)) do
        local offsetX, offsetY = chunk[2], chunk[3]
        local w = chunk[1]:getSize()
        local piece = gfx.sprite.new(chunk[1]) --[[@as DebrisPiece]]
        piece:setCenter(0, 0)
        piece:setZIndex(Z.EXPLOSION)
        piece:moveTo(x + offsetX, y + offsetY)
        piece:setUpdatesEnabled(false)
        piece:add()
        -- thrown away from the middle and upward, harder near the center
        local fromCenter = (offsetX + w / 2 - centerX) / centerX   -- -1 .. 1
        piece.vx = fromCenter * rand(2, 5) + (rand() - 0.5) * 2
        piece.vy = -rand(2, 7) + (offsetY - centerY) / centerY * 2
        self.pieces[i] = piece
    end

    Effects.blast(x + centerX, y + centerY, MAIN_BLAST_SIZE)
    self.frame = 0
    self:add()
end

function Explosion:update()
    self.frame += 1

    for _, blast in ipairs(FOLLOW_UPS) do
        if self.frame == blast.frame then
            Effects.blast(self.originX + rand(10, self.width_ - 10), self.originY + rand(10, self.height_ - 10), blast.size)
        end
    end

    local done = self.frame >= LIFETIME_FRAMES
    for i = #self.pieces, 1, -1 do
        local piece = self.pieces[i]
        if done or isOutOfWorld(piece.x, piece.y) then
            piece:remove()
            table.remove(self.pieces, i)
        else
            piece.vy += GRAVITY
            piece.vx *= 0.98   -- a little air drag
            piece:moveBy(piece.vx, piece.vy)
        end
    end
    if done then
        self:remove()
    end
end
