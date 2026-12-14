-- A small seedable random number generator (xorshift32) for gameplay
-- decisions: which helicopters come next and what crates contain, and for
-- procedural art. Visual effects use math.random instead, so sparks and
-- smoke never shift the gameplay sequence: the same seed always plays out
-- the same way (the daily challenge relies on this).
--
-- The Playdate's Lua uses 32-bit integers and single-precision floats, so
-- this only uses 32-bit bit operations (masked, so desktop Lua's 64-bit
-- integers give the exact same sequence) and 24-bit fractions.

Rng = {}
Rng.__index = Rng

local MASK <const> = 0xFFFFFFFF          -- -1 (no-op) on the Playdate's 32-bit integers
local FRACTION <const> = 16777216.0      -- 2^24: exact in a single-precision float

function Rng.new(seed)
    local r = setmetatable({}, Rng)
    r:seed(seed)
    return r
end

function Rng:seed(seed)
    local s = math.floor(seed) & MASK
    if s == 0 then s = 0x2545F491 end    -- xorshift must never start at 0
    self.state = s
end

function Rng:next()
    local x = self.state
    x = (x ~ (x << 13)) & MASK
    x = x ~ (x >> 17)
    x = (x ~ (x << 5)) & MASK
    self.state = x
    return x
end

-- like math.random: () -> [0,1), (n) -> 1..n, (a, b) -> a..b
function Rng:random(a, b)
    local r = (self:next() >> 8) / FRACTION   -- 24 random bits
    if not a then return r end
    if not b then a, b = 1, a end
    return a + math.floor(r * (b - a + 1))
end

function Rng:chance(p)
    return self:random() < p
end

function Rng:pick(list)
    return list[self:random(#list)]
end

-- The round's generators, one stream per kind of decision so that, for a
-- given seed, the helicopter sequence and the crate sequence each stay the
-- same however the player plays. Game reseeds them in newGame.
Rngs = {helis = Rng.new(1), crates = Rng.new(2)}

-- Keep random draws for decoration and music out of gameplay decisions.
local streams = {"tactics", "drops", "rides", "hazards", "spread", "wrecks"}
for _, key in ipairs(streams) do Rngs[key] = Rng.new(1) end

function seedRngs(seed)
    Rngs.helis:seed(seed)
    Rngs.crates:seed(seed * 7 + 13)
    local mix = Rng.new(seed)
    for _, key in ipairs(streams) do Rngs[key]:seed(mix:next()) end
end
