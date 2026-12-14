---@diagnostic disable: need-check-nil -- tests reach into game objects directly; a nil there fails the test with a traceback
-- The creatures' band: mythical creatures climb a rope up the mountain,
-- cross to the fixed rope on the left peak and slide down it into the cave,
-- one at a time, each adding its instrument to the song,
-- until they all play together around the fire. They play
-- Sumer is icumen in, Hidden Past or the Agincourt Carol. (Music is muted in tests; Music.state
-- says what would play.)

local gfx <const> = playdate.graphics

local function setup(members)
    local game = H.freshGame()
    SimTest.waitUntil(function() return game.player.onGround end, 60, "player on the ground")
    resetPerks()
    PERKS.INVINCIBLE:activate()
    H.pinHelicopter(game)
    if members then game.band:setMembers(members) end
    return game
end

-- jumps the creature on its way in to its slide down into the cave, and
-- waits for it to get there
local function walkIn(band)
    local before = band.members
    band:skipTo("descend")
    SimTest.waitUntil(function() return band.members == before + 1 end, 150, "creature lets itself down into the cave")
end

SimTest.add("band: bigfoot comes first, ropes his way over the peak and down into the cave, and stays there", function()
    local game = setup()
    local band = game.band
    SimTest.expectEq(band.members, 0, "nobody in the cave yet")
    SimTest.expect(band:current() == nil and not band.walkerSprite:isVisible(), "nobody walking at first")
    SimTest.expect(band.waitLeft + RunClock.frame >= 1 * 30 and band.waitLeft + RunClock.frame <= 2 * 30, "bigfoot comes right away: " .. band.waitLeft)
    SimTest.expect(not Music.state.playing, "no music before him")
    SimTest.expect(not band.cutawaySprite:isVisible(), "the cave's closed")
    SimTest.screenshot("130_band_cave")

    band.waitLeft = 1
    SimTest.waitFrames(2)
    local w = band:current()
    SimTest.expectEq(w and w.name, "bigfoot", "bigfoot first")
    SimTest.expectEq(Song.PARTS[1].instrument, "panflute", "playing the pan flute")
    SimTest.expect(Music.state.playing, "his part plays")
    SimTest.expectEq(Music.state.members, 1, "only his part")
    SimTest.expectEq(Music.state.featured, 1, "loud: he's out here")
    SimTest.expect(band.walkerSprite:isVisible(), "walker shown")
    SimTest.expect(band.walkerSprite:getZIndex() < Z.MAP, "behind the level")
    SimTest.expectEq(w.phase, "walk", "walking")

    -- walks toward the mountain
    local caveX, floorY = Background.cave(Level.current.background)
    local d0 = math.abs(w.x - caveX)
    SimTest.waitFrames(40)
    SimTest.expect(math.abs(w.x - caveX) < d0 - 10, ("walking to the cave: %.1f -> %.1f"):format(d0, math.abs(w.x - caveX)))
    SimTest.expect(not band.ropeSprite:isVisible(), "no rope out yet")

    -- stops at the mountain's foot and throws a rope over the peak
    local outline = Background.caveOutline()
    local footX = w.dir > 0 and outline[1][1] or outline[#outline][1]
    w.x = caveX + footX - w.dir * 20
    SimTest.waitUntil(function() return w.phase == "throw" end, 60, "stops at the foot of the mountain to throw")
    SimTest.expect(math.abs(w.x - caveX) > 60, "out at the foot, not at the cave mouth")
    SimTest.waitFrames(26)
    SimTest.expect(band.ropeSprite:isVisible(), "the grapple's flying, rope trailing")
    SimTest.expect(band.ropeSprite.grapple ~= nil, "a grapple hook on the end")
    SimTest.screenshot("131_band_throw")
    SimTest.waitUntil(function() return w.phase == "climb" end, 60, "the rope caught: climbing")
    SimTest.waitFrames(45)
    SimTest.expect(band.walkerSprite.y < floorY - 20, "up the mountainside: feet at " .. band.walkerSprite.y)
    SimTest.expect(band.ropeSprite:isVisible(), "on the rope")
    -- the rope he threw: from his hands up to the grapple on the peak,
    -- nothing trailing down behind him
    local peakY = math.max(outline[4][2], outline[6][2])   -- (the lower of the two peaks)
    local ropeTop, ropeBottom = band.ropeSprite.y, band.ropeSprite.y + band.ropeSprite.height
    SimTest.expect(ropeBottom < band.walkerSprite.y, ("no rope below him: rope ends at %d, feet at %d"):format(
        ropeBottom, band.walkerSprite.y))
    SimTest.expect(ropeTop <= floorY + peakY + 2, "it goes up to the peak: " .. ropeTop)
    SimTest.expect(band.ropeSprite.grapple ~= nil, "hooked on with the grapple")
    SimTest.expect(band.ropeSprite.hands ~= nil, "his hands on it")
    SimTest.expect(band.ropeSprite:getZIndex() > band.walkerSprite:getZIndex(), "in front of him: he's holding it")
    SimTest.expect(not band.cutawaySprite:isVisible(), "the cave's still closed")
    SimTest.screenshot("132_band_climb")

    -- on the peak, the mountain opens up to show the cave; he unhooks the grapple
    SimTest.waitUntil(function() return w.phase == "top" end, 300, "reaches the peak")
    SimTest.waitFrames(8)
    SimTest.expect(band.walkerSprite.y < floorY - 70, "on top: feet at " .. band.walkerSprite.y)
    SimTest.expect(band.cutawaySprite:isVisible(), "the cave opens up")
    SimTest.expect(band.ropeSprite.y + band.ropeSprite.height < floorY - 5, "reeling the grapple in")
    SimTest.screenshot("133_band_peak")
    -- first in: he ties the fixed rope on the left peak and lets it down
    SimTest.waitUntil(function() return w.phase == "tie" end, 200, "ties the fixed rope")
    local ax, ay = Background.caveOutline()[4][1], Background.caveOutline()[4][2]
    local screenX = caveX - Background.scroll() + ax
    SimTest.expect(math.abs(band.walkerSprite.x - screenX) <= 2, "on the left peak")
    SimTest.waitFrames(20)
    SimTest.screenshot("133_band_tie")
    SimTest.waitUntil(function() return w.phase == "descend" end, 60, "going in")
    SimTest.waitFrames(12)
    SimTest.expect(math.abs(band.walkerSprite.x - (caveX - Background.scroll() + ax)) <= 2, "sliding down the fixed rope")
    SimTest.expect(band.walkerSprite.y > floorY + ay + 10, "on the way down")
    SimTest.screenshot("134_band_descend")
    SimTest.waitUntil(function() return w.phase == "ledge" end, 90, "steps off onto his ledge")
    SimTest.expectEq(band.walkerSprite.y, floorY + Band.SPOTS[1][2], "at the top ledge's height")
    SimTest.waitUntil(function() return band.members == 1 end, 150, "down in the cave")
    SimTest.expect(band:current() == nil, "inside now")
    SimTest.expect(Music.state.playing, "the music keeps going once he's in")
    SimTest.expectEq(Music.state.members, 1, "his part, from the cave")
    SimTest.expectEq(Save.get("band"), 1, "saved")
    SimTest.waitFrames(3)
    SimTest.expect(not band.ropeSprite:isVisible() and not band.walkerSprite:isVisible(), "rope and walker gone")
    SimTest.expect(band.cutawaySprite:isVisible(), "and he stays where you can see him, by the fire")
    SimTest.screenshot("135_band_fire")
end)

SimTest.add("band: the next creature only comes once the one before is inside", function()
    local game = setup(1)
    local band = game.band
    band.waitLeft = 1
    SimTest.waitFrames(2)
    SimTest.expectEq(band:current().name, "dragon", "the dragon is next")
    SimTest.expectEq(Music.state.members, 2, "bigfoot's part, from the cave, and the dragon's")
    SimTest.expectEq(Music.state.featured, 2, "the dragon plays loud")
    band.waitLeft = 1
    SimTest.waitFrames(30)
    SimTest.expectEq(band:current().index, 2, "still the dragon: no one else while it walks")
    SimTest.expect(not Debug.summonCreature(), "can't summon another while one walks")
    band:skipTo("climb")
    SimTest.waitFrames(40)
    SimTest.expectEq(band:current().index, 2, "the dragon does the same: up the rope")
    SimTest.screenshot("136_band_dragon_climb")
    walkIn(band)
    SimTest.expectEq(band.members, 2, "two in the cave")
    local gap = Settings.get("bandGap") * 30
    SimTest.expect(band.waitLeft >= gap * 0.8 and band.waitLeft <= gap * 1.2, "a short gap before the next: " .. band.waitLeft)
    SimTest.expect(Music.state.playing and Music.state.members == 2 and Music.state.featured == nil, "both keep playing in the gap")
    SimTest.waitFrames(60)
    SimTest.expect(Music.state.playing, "still playing")
    SimTest.expect(Debug.summonCreature(), "debug: summon the next now")
    SimTest.expectEq(band:current().name, "minotaur", "the minotaur next")
end)

SimTest.add("band: everyone climbs their own rope, then slides down the one fixed rope", function()
    local game = setup(2)
    local band = game.band
    local caveX, floorY = Background.cave(Level.current.background)
    local outline = Background.caveOutline()
    for _, dir in ipairs({-1, 1}) do
        Debug.summonCreature()
        local w = band:current()
        w.dir = dir
        band:skipTo("climb")
        SimTest.waitFrames(30)
        SimTest.expect(band.ropeSprite:isVisible() and band.ropeSprite.hands ~= nil, w.name .. " climbs its rope")
        if dir < 0 then SimTest.screenshot("136_band_climb_right") end
        SimTest.waitUntil(function() return w.phase == "top" end, 300, w.name .. " on the peak")
        if dir < 0 then
            -- from the right: across the ridge to the left peak
            SimTest.waitUntil(function() return w.phase == "ridge" end, 60, "crosses the ridge")
            SimTest.waitFrames(15)
            SimTest.screenshot("136_band_ridge")
        end
        SimTest.waitUntil(function() return w.phase == "descend" end, 200, w.name .. " goes in")
        SimTest.expect(w.phase ~= "tie", "(the rope's already tied)")
        SimTest.waitFrames(6)
        local ropeX = caveX - Background.scroll() + outline[4][1]
        SimTest.expect(math.abs(band.walkerSprite.x - ropeX) <= 2, w.name .. ": down the same fixed rope")
        SimTest.waitUntil(function() return band:current() == nil end, 150, w.name .. " in")
    end
    SimTest.expectEq(band.members, 4, "both in")
    SimTest.waitFrames(3)
    SimTest.screenshot("136_band_fixed_rope")
end)

SimTest.add("band: comes together quickly: a few seconds between creatures, faster on foot (settings)", function()
    local game = setup(3)
    local band = game.band
    SimTest.expectEq(Settings.get("bandGap"), 5, "5 seconds between them by default")
    SimTest.expectEq(Settings.get("bandSpeed"), 2, "twice the old pace")
    Debug.summonCreature()
    local w = band:current()
    local x0 = w.x
    SimTest.waitFrames(10)
    SimTest.expect(math.abs(w.x - x0) >= 9, "walks a pixel a frame: " .. math.abs(w.x - x0))
    Settings.set("bandSpeed", 3)
    x0 = w.x
    SimTest.waitFrames(10)
    SimTest.expect(math.abs(w.x - x0) >= 14, "faster if set: " .. math.abs(w.x - x0))
    walkIn(band)
    Settings.set("bandGap", 2)
    Debug.summonCreature()
    walkIn(band)   -- (the gap is drawn when the last one gets in)
    SimTest.expect(band.waitLeft <= 2 * 30 * 1.2, "2 seconds if set: " .. band.waitLeft)
    Settings.reset()
end)

SimTest.add("band: everyone who's in stays in view, playing and singing", function()
    local game = setup(5)
    SimTest.waitFrames(3)
    SimTest.expect(game.band.cutawaySprite:isVisible(), "the cave's open")
    SimTest.screenshot("137_band_five")
    SimTest.waitFrames(10)
    SimTest.screenshot("137_band_five_b")
end)

SimTest.add("band: plays different songs, one picked in the settings or taking turns by wave", function()
    local game = setup(3)
    SimTest.expectEq(Settings.get("bandSong"), "by map", "the map's songs by default")
    Settings.set("bandSong", "by wave")
    Settings.set("songWaves", 2)
    game.director.wave = 1
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "sumer", "waves 1-2: Sumer is icumen in")
    SimTest.expect(Music.state.playing and Music.state.members == 3, "the same three play it")
    game.director.wave = 3
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "hidden past", "waves 3-4: Hidden Past")
    SimTest.expectEq(Music.credit(), "Kevin MacLeod", "credited when it's announced")
    SimTest.expect(Music.credit("sumer") == nil, "(traditional songs need no credit)")
    game.director.wave = 5
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "agincourt", "waves 5-6: the Agincourt Carol")
    SimTest.expect(Music.credit() == nil, "(traditional: no credit line)")
    game.director.wave = 7
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, Music.SONGS[4].key, "then the maps' songs")
    Settings.set("songWaves", 1)
    game.director.wave = 2
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "hidden past", "every wave, if set so")
    game.director.wave = 3
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "agincourt", "(wave 3: the third song)")
    Settings.set("bandSong", "tico tico")
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "tico tico", "one song, whatever the wave")
    Settings.set("bandSong", "sumer")
    game.director.wave = 1
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "sumer", "Sumer from wave 1")
    -- a new run starts on the right song
    game:newGame()
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "sumer", "still Sumer in a new run")
    Settings.reset()
end)

SimTest.add("band: eleven creatures, each with its own instrument and part", function()
    local creatures, instruments = {}, {}
    for _, p in ipairs(Song.PARTS) do
        creatures[p.creature], instruments[p.instrument] = true, true
        for pose = 1, 4 do
            local img = Creatures.image(p.creature, pose)
            local w, h = img:getSize()
            SimTest.expect(w >= 28 and h == 32, p.creature .. " image size")
        end
    end
    local n = 0
    for _ in pairs(creatures) do n += 1 end
    SimTest.expectEq(n, 11, "eleven creatures")
    n = 0
    for _ in pairs(instruments) do n += 1 end
    SimTest.expectEq(n, 11, "eleven instruments")
    local drawn = {}
    for _, name in ipairs(Creatures.NAMES) do drawn[name] = true end
    for key, band in pairs(Bands.LIST) do
        SimTest.expectEq(#band.members, 11, key .. ": eleven members")
        for _, name in ipairs(band.members) do SimTest.expect(drawn[name], key .. ": a drawing for " .. name) end
    end

    -- every creature in every pose, zoomed, for a visual check
    if SimTest.outDir and playdate.simulator then
        local sheet = gfx.image.new(4 * 36 + 8, 11 * 36 + 8, gfx.kColorWhite)
        gfx.pushContext(sheet)
            for i, p in ipairs(Song.PARTS) do
                for pose = 1, 4 do
                    Creatures.image(p.creature, pose):draw(4 + (pose - 1) * 36, 4 + (i - 1) * 36)
                end
            end
        gfx.popContext()
        playdate.simulator.writeToFile(sheet:scaledImage(3), SimTest.outDir .. "/129_band_creatures.png")
    end
end)

local function probe(song)
    Settings.set("bandSong", song)   -- (the game's band picks the song each frame)
    Music.setSong(song)
    Music.startSilentProbe()
    SimTest.waitFrames(45)
    local tracks, step, sounding = Music.probe()
    local maxSounding = sounding
    for _ = 1, 30 do
        SimTest.waitFrames(1)
        local _, _, n = Music.probe()
        if n > maxSounding then maxSounding = n end
    end
    Music.stopSilentProbe()
    SimTest.expectEq(tracks, 11, song .. ": a track per creature")
    SimTest.expect(step > 40, song .. ": the song moves along: step " .. step)
    SimTest.expect(maxSounding >= 3, song .. ": notes are sounding: up to " .. maxSounding .. " voices")
    SimTest.expect(not Music.isEnabled(), "and tests stay muted")
end

SimTest.add("band: the sequencer really plays every song: steps advance and notes sound (at zero volume)", function()
    probe("tico tico")
    probe("sumer")
    probe("hidden past")
    probe("agincourt")
    Settings.reset()
end)

SimTest.add("band: the last one in completes the band: all around the fire, playing the whole song", function()
    local game = setup(10)
    local band = game.band
    SimTest.expect(Debug.summonCreature(), "summon the last")
    SimTest.expectEq(band:current().name, "phoenix", "the phoenix last, with the melody")
    SimTest.expectEq(Music.state.members, 11, "all parts")
    walkIn(band)
    SimTest.expect(band:isComplete(), "complete")
    SimTest.expect(Music.state.playing and Music.state.featured == nil, "everyone loud")
    SimTest.expectEq(Music.state.members, 11, "the whole song")
    SimTest.expectEq(Music.state.loops, nil, "over and over")
    SimTest.waitFrames(3)
    SimTest.expect(band.cutawaySprite:isVisible(), "all of them in the cave")
    SimTest.screenshot("138_band_finale")
    -- in every level
    game:loadLevel("snow")
    game.sky:set("clear")
    SimTest.waitFrames(3)
    SimTest.expect(band.cutawaySprite:isVisible(), "still there in the snow")
    SimTest.screenshot("139_band_finale_snow")
    game:loadLevel("reef")
    SimTest.waitFrames(3)
    SimTest.screenshot("139_band_finale_reef")
    SimTest.waitFrames(90)
    SimTest.expect(Music.state.playing and band.cutawaySprite:isVisible(), "they keep playing")
end)

SimTest.add("band: the gathering is saved across runs and levels", function()
    local game = setup(3)
    game:newGame()
    SimTest.waitFrames(3)
    SimTest.expectEq(game.band.members, 3, "three still in the cave")
    SimTest.expect(game.band.cutawaySprite:isVisible(), "still there, by the fire")
    -- a creature walking keeps walking through a level change
    Debug.summonCreature()
    game:loadLevel("snow")
    SimTest.waitFrames(3)
    SimTest.expectEq(game.band:current().index, 4, "still walking")
    SimTest.expect(game.band.walkerSprite:isVisible(), "shown in the snow")
    SimTest.screenshot("139_band_snow_walk")
    -- the band plays from the start of a run (it doesn't wait for anyone)
    game:newGame()
    SimTest.waitFrames(2)
    SimTest.expect(Music.state.playing and Music.state.members == 3, "playing right away")
    game.band:setMembers(11)
    game:newGame()
    SimTest.waitFrames(2)
    SimTest.expect(Music.state.playing and Music.state.members == 11, "a finished band plays the whole song right away")
    Save.set("band", 0)
end)

SimTest.add("band: by map, each map's own songs take turns", function()
    local game = setup(3)
    Settings.set("bandSong", "by map")
    Settings.set("songWaves", 2)
    for _, name in ipairs(Director.LEVELS) do
        local songs = Levels[name].songs
        SimTest.expect(songs and #songs >= 3, name .. ": its own songs")
        for _, key in ipairs(songs) do SimTest.expect(Music.byKey[key] ~= nil, name .. ": knows " .. key) end
    end
    game:loadLevel("snow")
    game.director.wave = 1
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "mountain king", "the snowfield's first")
    game.director.wave = 3
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "skaters waltz", "then its second")
    game:loadLevel("embers")
    SimTest.waitFrames(2)
    SimTest.expectEq(Music.state.song, "bald mountain", "another map, its own songs")
    Settings.reset()
end)
