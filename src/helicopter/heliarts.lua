-- The helicopters' new looks (Settings "heliLook" new), drawn in code,
-- facing left like the original art, each in an imagetable laid out like
-- the original's so the same animations, guns and hitboxes work:
--   1-4 rotors turning, 5 hit flash, 6-11 tilting nose-up (flying in and
--   out), 12 crashing (rotors stopped).
-- Each puts its gun housing where the gun hangs (MiniGun's mount: under
-- the nose at 40, 60), except the drone (its own mount, HeliArts.MOUNTS).
--
--   viper    the gunship: a slim two-seat attack helicopter, a long canopy,
--            stub wings with rocket rails, a chin turret
--   hornet   the scout: a tiny bubble helicopter on skids, a gunner in the
--            open door
--   lifter   the bomber: a long twin-rotor transport with a rear ramp
--   recon    the sniper: long-nosed, a sighting scope on the nose and a
--            mast sight over the rotor (its scope glints before it shoots:
--            HeliArts.SCOPE)
--   drone    a small quadcopter (the swarm)

local gfx <const> = playdate.graphics
local black <const>, white <const> = gfx.kColorBlack, gfx.kColorWhite

HeliArts = {}

local W <const>, H <const> = 136, 75   -- (the helicopter's frame)

-- the recon's scope lens (facing left, full size): where it glints
HeliArts.SCOPE = {x = 8, y = 40}
-- guns that don't hang under the nose
HeliArts.MOUNTS = {
    drone = {left = {x = 62, y = 47}, right = {x = 74, y = 47}, leftTilted = {x = 62, y = 47}, rightTilted = {x = 74, y = 47}},
}

-- ---------------------------------------------------------------- helpers

local function shaded(points, amount, flash)
    gfx.setColor(flash and black or white)
    gfx.fillPolygon(table.unpack(points))
    if not flash and amount > 0 then
        gfx.setColor(black)
        ditherBlack(amount, gfx.image.kDitherTypeBayer4x4)
        gfx.fillPolygon(table.unpack(points))
    end
    gfx.setColor(black)
    gfx.drawPolygon(table.unpack(points))
end

local function glass(x, y, w, h)
    gfx.setColor(white)
    gfx.fillEllipseInRect(x, y, w, h)
    gfx.setColor(black)
    ditherBlack(0.2, gfx.image.kDitherTypeBayer4x4)
    gfx.fillEllipseInRect(x, y, w, h)
    gfx.setColor(black)
    gfx.drawEllipseInRect(x, y, w, h)
    gfx.setColor(white)
    gfx.drawLine(x + 4, y + 3, x + 8, y + 2)   -- a glint
    gfx.setColor(black)
end

-- a main rotor centred on (cx, y), `half` px either way, turning (1..4)
local function rotor(cx, y, half, turn)
    ditherBlack(0.85, gfx.image.kDitherTypeBayer4x4)
    gfx.fillEllipseInRect(cx - half, y - 2, half * 2, 5)
    gfx.setColor(black)
    local blade = ({half, half * 2 // 3, half // 4, half * 2 // 3})[turn]
    gfx.fillRect(cx - blade, y - 1, blade * 2, 3)
    gfx.fillRect(cx - 3, y - 2, 6, 5)             -- the hub
end

-- the tail: a boom out to the right, a fin, a turning tail rotor
local function tail(fromX, y, amount, flash, turn)
    shaded({fromX, y - 4, 126, y - 7, 126, y - 2, fromX + 2, y + 6}, amount, flash)
    gfx.fillPolygon(121, y - 22, 127, y - 22, 130, y - 2, 123, y - 2)   -- fin
    local tr = ({{-6, 0}, {-4, -4}, {0, -6}, {4, -4}})[turn]
    gfx.drawLine(125 + tr[1], y - 14 + tr[2], 125 - tr[1], y - 14 - tr[2])
    gfx.drawCircleAtPoint(125, y - 14, 6)
end

local function skids(x1, x2, y, struts)
    gfx.setLineWidth(2)
    gfx.drawLine(x1, y, x2, y)
    gfx.drawLine(x1, y, x1 - 4, y - 3)
    for _, s in ipairs(struts) do gfx.drawLine(s[1], s[2], s[1] - 2, y) end
    gfx.setLineWidth(1)
end

-- ---------------------------------------------------------------- designs

local DRAW = {}

DRAW.viper = function(turn, flash)
    tail(86, 36, 0.4, flash, turn)
    -- the slim fuselage, pointed nose down to the left
    shaded({22, 46, 30, 38, 44, 32, 80, 30, 90, 36, 88, 46, 70, 52, 36, 52}, 0.4, flash)
    -- the long two-seat canopy, the gunner in front, the pilot behind
    glass(30, 24, 40, 13)
    gfx.drawLine(50, 24, 50, 37)
    gfx.fillRoundRect(60, 22, 24, 9, 3)          -- the engine hump
    gfx.setColor(white)
    for x = 64, 80, 5 do gfx.drawLine(x, 24, x, 28) end
    gfx.setColor(black)
    gfx.fillRect(70, 14, 4, 9)                   -- the mast
    -- stub wing and its rocket rails
    shaded({58, 42, 84, 42, 88, 46, 60, 46}, 0.6, flash)
    gfx.fillRect(62, 47, 20, 3)
    gfx.fillRect(64, 50, 16, 2)
    -- the chin turret's housing (the gun hangs from it)
    gfx.fillCircleAtPoint(40, 55, 5)
    skids(32, 86, 60, {{40, 52}, {78, 50}})
    rotor(72, 12, 62, turn)
end

DRAW.hornet = function(turn, flash)
    tail(76, 34, 0.3, flash, turn)
    -- the engine and body behind the bubble
    shaded({52, 26, 78, 26, 82, 32, 80, 48, 54, 50}, 0.35, flash)
    -- the big bubble canopy at the front
    glass(18, 18, 44, 36)
    gfx.drawLine(40, 18, 38, 54)                 -- its frame
    -- the door gunner, leaning out
    gfx.setColor(white)
    gfx.fillCircleAtPoint(48, 30, 4)
    gfx.setColor(black)
    gfx.drawCircleAtPoint(48, 30, 4)
    gfx.fillRect(45, 26, 7, 2)                   -- helmet
    gfx.fillRect(45, 34, 6, 10)                  -- body
    gfx.fillCircleAtPoint(40, 57, 3)             -- the gun's housing
    gfx.fillRect(64, 10, 4, 16)                  -- the mast
    skids(22, 78, 62, {{32, 54}, {70, 50}})
    rotor(66, 10, 60, turn)
end

DRAW.lifter = function(turn, flash)
    -- the long boxy body, cockpit to the left, the ramp to the right
    shaded({14, 46, 20, 30, 34, 24, 112, 24, 122, 30, 124, 50, 18, 54}, 0.4, flash)
    -- the rear rotor's tall pylon, the front one's short
    shaded({96, 24, 104, 6, 116, 6, 118, 24}, 0.5, flash)
    shaded({28, 24, 30, 14, 40, 14, 42, 24}, 0.5, flash)
    -- cockpit windows and a row of portholes
    glass(18, 30, 16, 10)
    gfx.setColor(white)
    for x = 46, 96, 10 do gfx.fillCircleAtPoint(x, 36, 2) end
    gfx.setColor(black)
    for x = 46, 96, 10 do gfx.drawCircleAtPoint(x, 36, 2) end
    gfx.drawLine(112, 26, 122, 50)               -- the rear ramp's seam
    gfx.drawLine(34, 52, 112, 52)                -- the belly line
    gfx.fillCircleAtPoint(40, 56, 4)             -- the gun's housing
    gfx.fillCircleAtPoint(30, 58, 3)             -- wheels
    gfx.fillCircleAtPoint(104, 58, 3)
    rotor(34, 12, 32, turn)
    rotor(108, 4, 30, (turn + 1) % 4 + 1)        -- (turning the other way)
end

DRAW.recon = function(turn, flash)
    tail(84, 36, 0.35, flash, turn)
    -- a long, thin nose with the sighting scope along it
    shaded({8, 44, 30, 36, 46, 30, 80, 30, 88, 36, 86, 48, 60, 52, 24, 50}, 0.35, flash)
    gfx.fillRect(8, 38, 24, 4)                   -- the scope
    gfx.setColor(white)
    gfx.fillRect(9, 39, 2, 2)                    -- its lens
    gfx.setColor(black)
    glass(36, 26, 26, 12)
    gfx.fillRect(66, 10, 4, 20)                  -- the mast...
    gfx.setColor(white)
    gfx.fillCircleAtPoint(68, 6, 5)              -- ...with the round mast sight on top
    gfx.setColor(black)
    gfx.drawCircleAtPoint(68, 6, 5)
    gfx.fillRect(64, 5, 4, 3)                    -- its dark window
    gfx.fillCircleAtPoint(40, 56, 4)             -- the gun's housing
    skids(30, 84, 60, {{38, 52}, {76, 50}})
    rotor(68, 14, 58, turn)
end

DRAW.drone = function(turn, flash)
    -- arms out to four rotors (two seen from the side, two behind them)
    gfx.setLineWidth(3)
    gfx.drawLine(30, 26, 106, 26)
    gfx.setLineWidth(1)
    for _, rx in ipairs({30, 106}) do
        gfx.fillRect(rx - 3, 20, 6, 8)           -- motor
        ditherBlack(0.7, gfx.image.kDitherTypeBayer4x4)
        gfx.fillEllipseInRect(rx - 26, 16, 52, 5)   -- rotor blur
        gfx.setColor(black)
        local half = ({24, 16, 6, 16})[turn]
        gfx.fillRect(rx - half, 17, half * 2, 3)
    end
    -- the body: a rounded pod, an eye of a camera at the front
    gfx.setColor(flash and black or white)
    gfx.fillRoundRect(48, 28, 40, 20, 6)
    if not flash then
        gfx.setColor(black)
        ditherBlack(0.5, gfx.image.kDitherTypeBayer4x4)
        gfx.fillRoundRect(48, 28, 40, 20, 6)
    end
    gfx.setColor(black)
    gfx.drawRoundRect(48, 28, 40, 20, 6)
    gfx.setColor(white)
    gfx.fillCircleAtPoint(54, 38, 5)             -- the camera
    gfx.setColor(black)
    gfx.drawCircleAtPoint(54, 38, 5)
    gfx.fillCircleAtPoint(54, 38, 2)
    -- landing legs
    gfx.drawLine(56, 48, 52, 56)
    gfx.drawLine(80, 48, 84, 56)
    -- a blinking light on top
    if turn % 2 == 1 then gfx.fillRect(66, 24, 4, 4) end
end

-- ---------------------------------------------------------------- tables

local function edged(img)
    local out = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(out)
        gfx.setImageDrawMode(gfx.kDrawModeFillWhite)
        for dy = -1, 1 do
            for dx = -1, 1 do
                if dx ~= 0 or dy ~= 0 then img:draw(dx, dy) end
            end
        end
        gfx.setImageDrawMode(gfx.kDrawModeCopy)
        img:draw(0, 0)
    gfx.popContext()
    return out
end

local function frame(design, turn, flash)
    local img = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(img)
        gfx.setColor(black)
        DRAW[design](turn, flash)
    gfx.popContext()
    return edged(img)
end

local function tilted(img, angle)
    local out = gfx.image.new(W, H, gfx.kColorClear)
    gfx.pushContext(out)
        img:drawRotated(W / 2, H / 2, angle)
    gfx.popContext()
    return out
end

local cache = {}

HeliArts.DESIGNS = {"viper", "hornet", "lifter", "recon", "drone"}

-- design: one of HeliArts.DESIGNS
function HeliArts.imagetable(design, scale)
    scale = scale or 1
    if not Assets.exporting then return Assets.scaledImagetable("baked/"..design, scale) end
    local key = design .. scale
    if cache[key] then return cache[key] end
    local frames = {}
    for i = 1, 4 do frames[i] = frame(design, i, false) end
    frames[5] = frame(design, 1, true)
    frames[6] = frames[1]
    for i = 7, 11 do frames[i] = tilted(frames[(i - 7) % 4 + 1], (i - 6) * 3) end
    frames[12] = tilted(frame(design, 1, false), -28)
    local tbl = gfx.imagetable.new(#frames)
    for i, img in ipairs(frames) do
        tbl:setImage(i, scale == 1 and img or img:scaledImage(scale))
    end
    cache[key] = tbl
    return tbl
end
