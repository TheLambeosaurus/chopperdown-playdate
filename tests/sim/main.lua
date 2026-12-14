-- Entry point for the Simulator test build (see tests/run_sim_tests.sh).
-- Replaces src/main.lua: instead of starting the game it runs the tests in
-- simtests/*, which create a Game and drive it frame by frame.

import 'CoreLibs/object'
import 'CoreLibs/graphics'
import 'CoreLibs/sprites'
import 'CoreLibs/timer'
import 'CoreLibs/frameTimer'
import 'CoreLibs/easing'

-- must come before the game code: it installs the scripted buttons
import 'simtests/SimTest'

-- the same modules, in the same order, as src/main.lua
import 'utils'
import 'constants'
import 'save'
import 'sfx'
Sfx.muteAll()   -- never make noise while testing or watching
import 'game'
Music.muteAll()

import 'simtests/helpers'
import 'simtests/player_simtest'
import 'simtests/weapons_simtest'
import 'simtests/helicopter_simtest'
import 'simtests/perks_simtest'
import 'simtests/feedback_simtest'
import 'simtests/round3_simtest'
import 'simtests/phase1_simtest'
import 'simtests/phase2_simtest'
import 'simtests/phase3_simtest'
import 'simtests/phase4_simtest'
import 'simtests/debug_simtest'
import 'simtests/jeep_simtest'
import 'simtests/round5_simtest'
import 'simtests/levels_simtest'
import 'simtests/band_simtest'
import 'simtests/visibility_simtest'
import 'simtests/round_simtest'
import 'simtests/crank_simtest'
import 'simtests/weaponlook_simtest'
import 'simtests/rides_simtest'
import 'simtests/embers_simtest'
import 'simtests/swamp_simtest'
import 'simtests/sky_simtest'
import 'simtests/moon_simtest'
import 'simtests/perf_simtest'
import 'simtests/crateart_simtest'
import 'simtests/mapweapons_simtest'
import 'simtests/gunart_simtest'
import 'simtests/arcade_simtest'
import 'simtests/encore_simtest'
import 'simtests/live_simtest'
import 'simtests/tour_simtest'
import 'simtests/stage_simtest'

playdate.display.setRefreshRate(30)
math.randomseed(1234)   -- repeatable runs

-- the real game's frame (Game.frame), then the tests
local function frame()
    if SimTest.game then
        Game.frame(SimTest.game)
    else
        playdate.graphics.sprite.update()
    end
    SimTest.update()
end

function playdate.update()
    -- catch errors from sprites and timers too, so a crash is reported
    -- instead of leaving the Simulator on its error screen
    local ok, err = xpcall(frame, debug.traceback)
    if not ok then
        SimTest.fail(err)
    end
end
