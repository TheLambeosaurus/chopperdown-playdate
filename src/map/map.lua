import 'levels/levels'
import 'map/toucan'
import 'map/background'
import 'map/river'
import 'map/snowdrift'
import 'map/reef'
import 'map/embers'
import 'map/bayou'
import 'map/cloudisles'
import 'map/moonbase'

local gfx <const> = playdate.graphics
local rand <const> = math.random

-- A level on screen: its scrolling tilemap, wall colliders, background,
-- and whatever critters and hazards the level adds (see levels/*.lua).
-- Everything it creates is tracked so the level can be swapped mid-game.
class("Map").extends(gfx.sprite)

function Map:init(level)
    Map.super.init(self)
    Map.current = self   -- explosions find the map through this
    Level.current = level
    self.level = level
    self.firePools, self.wake = nil, nil
    self.scenery = {}
    self.parts = {}      -- sprites this level added
    self.timers = {}     -- timers this level started

    self.tiles = level.tiles()
    self.columns = level.columns or Levels.COLUMNS
    setWorldColumns(self.columns)
    self.tilemap = gfx.tilemap.new()
    local tileset = level.tileset
    if type(tileset) == "function" then
        level.tilesetImages = level.tilesetImages or tileset()   -- drawn in code, once
        self.tilemap:setImageTable(level.tilesetImages)
    else
        self.tilemap:setImageTable(Assets.imagetable(tileset))
    end
    self.tilemap:setTiles(self.tiles, self.columns)

    self:setCenter(0, 0)
    self:setZIndex(Z.MAP)
    -- Keep tile IDs and wall sprites for gameplay. Composite the static
    -- terrain once instead of walking the visible cells on every scroll.
    self.terrain = gfx.image.new(self.columns * TILE_SIZE, DISPLAY_HEIGHT, gfx.kColorClear)
    gfx.pushContext(self.terrain)
    self.tilemap:draw(0,0)
    gfx.popContext()
    self:setImage(self.terrain)
    self:setUpdatesEnabled(false)
    self:add()

    self.wallIds = {}   -- tile ids that are solid
    local passable = Levels.set(level.passable)
    for _, id in ipairs(self.tiles) do
        if id ~= 0 and not passable[id] then self.wallIds[id] = true end
    end
    -- Only passable scenery is destructible. Cache the first solid row
    -- for each column and the highest one for the crate broad phase.
    self.floorY, self.highestFloor = {}, DISPLAY_HEIGHT
    for col = 1,self.columns do
        for row = 1,Levels.ROWS do
            if self.wallIds[self.tiles[(row-1)*self.columns+col]] then
                local y = (row-1)*TILE_SIZE
                self.floorY[col] = y
                self.highestFloor = math.min(self.highestFloor,y)
                break
            end
        end
    end
    for _, wall in ipairs(gfx.sprite.addWallSprites(self.tilemap, level.passable)) do
        wall.tag = "wall"
        self.parts[#self.parts + 1] = wall
    end
    if level.background then self:addPart(Background(level.background)) end
    if Background.waterfall(level.background) then self:addPart(Waterfall()) end
    if level.setup then level.setup(self) end
end

function Map:addPart(sprite)
    self.parts[#self.parts + 1] = sprite
    return sprite
end

-- Scenery tied to one stretch of terrain sleeps outside the camera.
-- Solid objects, enemies, pickups and hazards always keep updating.
function Map:decorate(sprite, left, right)
    self:addPart(sprite)
    local list = self.scenery
    list[#list+1] = {sprite=sprite, left=left, right=right, awake=true}
    return sprite
end

function Map:focus(camera)
    if self.focusX and math.abs(camera-self.focusX) < 24 then return end
    self.focusX = camera
    local left, right = camera-64, camera+DISPLAY_WIDTH+64
    for _, part in ipairs(self.scenery) do
        local awake = part.left < right and part.right > left
        if awake ~= part.awake then
            part.awake = awake
            part.sprite:setUpdatesEnabled(awake)
        end
    end
end

-- removes the level and everything it added (for a level swap)
function Map:destroy()
    for _, t in ipairs(self.timers) do t:remove() end
    for _, sprite in ipairs(self.parts) do sprite:remove() end
    self:remove()
end

function Map:spawnToucans()
    self:addPart(Toucan(-30, 30, 3))
    self:addPart(Toucan(-30, 90, 5))
    local perched = self:addPart(Toucan(50, 145, 0))   -- on the left plant
    self.timers[#self.timers + 1] = perched:startIdling()

    -- now and then another one flies across, wherever you are
    local delay = rand(20000, 30000)
    self.timers[#self.timers + 1] = playdate.timer.keyRepeatTimerWithDelay(delay, delay, function()
        local camX = -gfx.getDrawOffset()
        self:addPart(Toucan(camX - 30, rand(10, 90), rand(3, 7)))
    end)
end

-- Palm trees standing on the ground behind the action: {x, height, lean}
-- each (lean: how far the crown leans over, negative to the left).
local palmCache = {}
function Map:addPalms(list)
    for _, p in ipairs(list) do
        local x, h, lean = p[1], p[2], p[3]
        local key = h .. "/" .. lean
        local reach = math.ceil(h * 0.42)
        local w = reach * 2 + math.abs(lean) + 16
        local footX, tall = w // 2 - lean // 2, h + reach + 8
        if not palmCache[key] then
            local img = gfx.image.new(w, tall, gfx.kColorClear)
            gfx.pushContext(img)
                Background.drawPalm(footX, h + reach + 6, h, lean, 0.4)
            gfx.popContext()
            palmCache[key] = img
        end
        local img = palmCache[key]
        local palm = gfx.sprite.new(img)
        palm:setCenter(footX / w, (h + reach + 6) / tall)
        palm:setZIndex(Z.PALMS)
        palm:moveTo(x, self:groundY(x))
        palm:setUpdatesEnabled(false)
        palm:add()
        self:addPart(palm)
    end
end

-- a shallow pool you wade through: water in front of you, ground under it
function Map:addPool(x1, x2, surfaceY)
    self.pool = self:decorate(Water(x1, x2, surfaceY, true), x1,x2)
end

-- a waterfall pouring from (x, top) down to `bottom`, in front of
-- everything: walk behind it and you're hidden in the spray
function Map:addCascade(x, top, bottom)
    self.cascade = self:decorate(Cascade(x, top, bottom), x,x+40)
end

-- water between x1 and x2 below surfaceY, with a couple of sharks
function Map:addRiver(x1, x2, surfaceY)
    self.water = self:decorate(Water(x1, x2, surfaceY), x1,x2)
    self.sharks = {}
    for i = 1, 2 do
        self.sharks[i] = self:decorate(Shark(self.water), x1-70,x2+70)
    end
end

-- the top of the ground (first wall tile from the top) in the column at x
function Map:groundY(x)
    return self.floorY[math.floor(x / TILE_SIZE) + 1] or DISPLAY_HEIGHT
end

-- snowdrifts at these x positions, sitting on the ground
function Map:addDrifts(xs)
    self.drifts = {}
    for _, x in ipairs(xs) do
        self.drifts[#self.drifts + 1] = self:addPart(Snowdrift(x, self:groundY(x)))
    end
end

-- Ember Crags: lava in the pits ({x1, x2} each, its surface at lavaY),
-- heat vents at ventXs, ravens on these perches ({x, y}), salamanders on
-- these stretches of rock ({x1, x2})
function Map:addEmbers(pits, lavaY, ventXs, perches, rocks)
    self.lava, self.vents = {}, {}
    for _, pit in ipairs(pits) do
        self.lava[#self.lava + 1] = self:addPart(LavaPit(pit[1], pit[2], lavaY))
    end
    for _, x in ipairs(ventXs) do
        self.vents[#self.vents + 1] = self:addPart(HeatVent(x, self:groundY(x)))
    end
    self.ravens = {}
    for i = 1, 3 do self.ravens[i] = self:addPart(Raven(perches)) end
    for _, r in ipairs(rocks) do self:decorate(Salamander(r[1], r[2], self), r[1],r[2]) end
end

-- The Bayou: murky pools ({x1, x2, surfaceY, floorY} each), lily pads on
-- them ({x, y}), swamp gas bubbling up at gas ({x, surfaceY}), an alligator
-- in each of the pools numbered in gators, a heron on these spots ({x, y}),
-- dragonflies round these points and frogs ({x, y, waterX})
function Map:addBayou(spec)
    self.pools = {}
    for _, p in ipairs(spec.pools) do
        self.pools[#self.pools + 1] = self:addPart(MurkyWater(p[1], p[2], p[3], p[4]))
    end
    self.pads = {}
    for _, p in ipairs(spec.pads or {}) do self.pads[#self.pads + 1] = self:addPart(LilyPad(p[1], p[2])) end
    self.gas = {}
    for _, g in ipairs(spec.gas or {}) do self.gas[#self.gas + 1] = self:addPart(SwampGas(g[1], g[2])) end
    self.gators = {}
    for _, i in ipairs(spec.gators or {}) do self.gators[#self.gators + 1] = self:addPart(Gator(self.pools[i])) end
    if spec.heron then self.heron = self:addPart(Heron(spec.heron)) end
    for _, d in ipairs(spec.dragonflies or {}) do self:decorate(Dragonfly(d[1], d[2]), d[1]-55,d[1]+55) end
    for _, f in ipairs(spec.frogs or {}) do self:decorate(Frog(f[1], f[2], f[3]), math.min(f[1],f[3]), math.max(f[1],f[3])) end
end

-- Cloud Isles: clouds ({x, topY, w, drift} each), the wind and a windsock
-- at x, the cloud that catches you when you fall, and geese
function Map:addSky(spec)
    self.clouds = {}
    for _, c in ipairs(spec.clouds) do
        self.clouds[#self.clouds + 1] = self:addPart(Cloud(c[1], c[2], c[3], c[4]))
    end
    self.wind = self:addPart(Wind())
    if spec.windsock then self:addPart(Windsock(spec.windsock, self:groundY(spec.windsock), self.wind)) end
    self.rescue = self:addPart(SkyRescue())
    self:addPart(Geese())
end

-- the moon: moon rabbits and rovers on these stretches ({x1, x2}), the cow
-- jumping over the moon, and the dish running away with the spoon
function Map:addMoon(spec)
    for _, r in ipairs(spec.rabbits or {}) do self:decorate(MoonRabbit(r[1], r[2], self), r[1],r[2]) end
    for _, r in ipairs(spec.rovers or {}) do self:decorate(Rover(r[1], r[2], self), r[1],r[2]) end
    self.cow = self:addPart(CowJump())
    self.dish = self:addPart(DishAndSpoon(self))
end

-- the murky pool at x, if any (you wade through it slowly)
function Map:wadeAt(x)
    for _, w in ipairs(self.pools or {}) do
        if w:contains(x) then return w end
    end
    return nil
end

-- the snowdrift at x, if any
function Map:driftAt(x)
    for _, d in ipairs(self.drifts or {}) do
        if not d.scattered and d:contains(x) then return d end
    end
    return nil
end

-- sharks cruising by, and bubble vents at these x positions
function Map:addReefLife(ventXs)
    self.reefSharks = {self:addPart(ReefShark()), self:addPart(ReefShark())}
    self.vents = {}
    for _, x in ipairs(ventXs) do
        self.vents[#self.vents + 1] = self:decorate(BubbleVent(x, self:groundY(x)), x,x)
    end
end

-- Flattens destructible scenery within `radius` of (x, y). Only see-through
-- tiles are affected, so the walls don't change. Returns how many tiles
-- were destroyed.
function Map:blast(x, y, radius)
    local destroyed = 0
    local c1, c2 = math.floor((x - radius) / TILE_SIZE) + 1, math.floor((x + radius) / TILE_SIZE) + 1
    local r1, r2 = math.floor((y - radius) / TILE_SIZE) + 1, math.floor((y + radius) / TILE_SIZE) + 1
    local rows = #self.tiles // self.columns
    for row = math.max(r1, 1), math.min(r2, rows) do
        for col = math.max(c1, 1), math.min(c2, self.columns) do
            local cx, cy = (col - 0.5) * TILE_SIZE, (row - 0.5) * TILE_SIZE
            local index = (row - 1) * self.columns + col
            if (cx - x) ^ 2 + (cy - y) ^ 2 <= radius * radius and self.level.destructible[self.tiles[index]] then
                self.tiles[index] = 0   -- empty: the background shows through
                self.tilemap:setTileAtPosition(col, row, 0)
                if destroyed == 0 then gfx.pushContext(self.terrain) end
                gfx.setColor(gfx.kColorClear)
                gfx.fillRect((col-1)*TILE_SIZE,(row-1)*TILE_SIZE,TILE_SIZE,TILE_SIZE)
                destroyed += 1
            end
        end
    end
    if destroyed > 0 then gfx.popContext() self:markDirty() end
    for _, d in ipairs(self.drifts or {}) do
        if not d.scattered and math.abs(d.x - x) < radius + 20 and math.abs(d.y - y) < radius + 10 then
            d.scattered = true
            d:scatter()
        end
    end
    return destroyed
end

-- The top of the first wall below (x, fromY), or nil (a pit).
function Map.floorBelow(x, fromY)
    local best
    for _, s in ipairs(gfx.sprite.querySpritesInRect(x, fromY, 1, DISPLAY_HEIGHT - fromY)) do
        if s.tag == "wall" then
            local _, top = s:getBounds()
            if top >= fromY and (not best or top < best) then best = top end
        end
    end
    return best
end

function Map:tileAt(x, y)
    local col, row = math.floor(x / TILE_SIZE) + 1, math.floor(y / TILE_SIZE) + 1
    return self.tiles[(row - 1) * self.columns + col]
end
