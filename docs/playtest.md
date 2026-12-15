# Chopper Down playtest

## Patch review · 14 December 2026

Keep the feature set and map layouts fixed for the next patch. The working build still uses v1.3.0 build 4. Run the release workflow only after review. Catalog submission also needs the [art, sound and writing checks](catalog-art-handoff.md#producer-and-developer-sign-off).

The opening hint now draws above targeting marks and below danger cues. Compare the first landing and first pickup at 1× while a craft crosses the prompt. Check that the player can read the action, equip the item and see the prompt clear. Recheck boss warning counts, facing changes, smoke movement, vehicle boarding, ramps, gaps and dismounts.

Local checks passed with 2,886 unit assertions, clean Lua diagnostics and 319 of 319 Simulator tests each for the Lua and native builds. The Simulator harness advanced most tests in batches of up to 40 frames. Audio probes and banner timing used single updates. A separate normal-speed capture verified the opening prompt. Both debug flags were off in the packaged build.

### Playdate measurements

Tested v1.3.0 source and the patch in separate native test apps with the same scripted input, audio streaming and full band. Each ran 1,081 frames including setup. Each row below measures 240 frames, excluding the scene entry interval from FPS. Long gaps count intervals over 40 ms. One pair per seed gives a spot check. The small changes may be run-to-run variation.

| Scene | Seed | v1.3.0 FPS | Patch FPS | Long gaps before → after |
|---|---|---:|---:|---:|
| Boss | 127 | 28.22 | 28.40 | 21 → 16 |
| Boss | 845 | 27.08 | 27.30 | 48 → 37 |
| Jeep | 127 | 25.15 | 25.34 | 79 → 72 |
| Jeep | 845 | 24.35 | 24.26 | 110 → 114 |

To repeat, use a disposable bundle and save. Seed Lua and the new run, wait 30 frames, clear the sky and set wave 16. Enable invincibility and unlimited ammo. For the forced boss, hold B and alternate right and left every 30 frames. Restart with the same seed for the jeep. Board immediately, spawn a hover, hold B and alternate crank changes of +14° and −14° every 30 frames. Both builds finished aboard with identical scores per seed. Test apps were removed and the installed game's save checksum stayed unchanged.

An earlier 4,019-frame hardware tour of the work in progress averaged 30.05 FPS at the opening, 29.57 in Jungle, 27.57 in Snowfield, 29.06 in Reef, 27.41 in Ember Crags, 27.84 in Bayou, 29.09 in Cloud Isles and 29.88 on the Moon. That longer scenario reached 24.98 FPS at the boss and 20.61 in the jeep. It used different encounters and is unsuitable for a direct comparison.

### Performance follow-up

The next pass used the patch above as its baseline. The Playdate profile attributed about 28 ms per dense jeep frame to sprite updates and drawing. Under load the game now shows one tracer per vehicle volley and less smoke. All rounds still move and register hits. The native build can check empty space once for a group of rounds. Animation, scrolling and boss updates skip redundant work. The default minimum garbage collection time dropped from 2 ms to 1 ms. The memory guard and saved preferences remain in place.

These are single runs of the same 240-frame wave 16 scripts on hardware, with profiling disabled. Long gaps are frame intervals over 40 ms.

| Scene | Seed | Patch FPS | Optimized FPS | Long gaps before → after |
|---|---:|---:|---:|---:|
| Boss | 127 | 28.40 | 29.16 | 16 → 9 |
| Boss | 845 | 27.30 | 28.38 | 37 → 19 |
| Jeep | 127 | 25.34 | 27.27 | 72 → 31 |
| Jeep | 845 | 24.26 | 26.78 | 114 → 49 |

Both jeep runs ended aboard with scores of 3,900 and 6,275, matching the baseline. A separate 600-frame run averaged 27.66 FPS, included three stalls and ended on foot. The short 120-frame samples on all seven maps averaged between 29.38 and 30.17 FPS. The full 2,551-frame device test recorded zero memory guard steps. All temporary device copies were removed and the installed save checksum stayed unchanged.

The optimized build passed 2,886 unit assertions, Lua diagnostics and 322 of 322 Simulator tests in each of Lua and native mode. An accelerated 25,200-frame native Simulator run cycled through all seven maps twice with invincibility, all equipment and the busy setting forced on. It finished without errors or memory guard steps. Its virtual clock makes it useful for checking stability only.

The local archive `build/performance-qa/ChopperDownPerformance.pdx.zip` uses a separate bundle ID and fresh save on first launch. The five numbered apps below predate this performance pass.

### Frame pacing on the jeep and boss

Use `build/frame-pacing/ChopperDownPacing.pdx.zip` for this revision. It has its own save. The map layouts and art files are unchanged. During heavy action, rain, snow and ash pause while riding or fighting a boss. Fog remains active. Sustained vehicle fire holds its firing pose and nearby impacts can share a puff. An idle enemy mount stops animating but still tracks the player. Check that aiming, pickups, HUD readouts and countdowns remain clear on the LCD.

On level ground a single check for nearby objects lets a driven jeep skip the full collision and pickup checks on empty road. An obstruction or change in elevation restores the full checks. Normal parachutes share a precalculated drop curve while scripted sessions keep their custom timers. Boss countdowns reuse four small images.

The baseline below is the optimized build from the preceding section. Each Playdate sample used the same wave 16 controls and 240 frames. The median interval was 33 ms for all four runs. The 95th percentile shows the interval that 95% of measured frames met or beat.

| Scene | Seed | Previous FPS | New FPS | Gaps over 40 ms | 95th percentile | Worst interval |
|---|---:|---:|---:|---:|---:|---:|
| Boss | 127 | 29.16 | 29.96 | 9 → 1 | 36 ms | 42 ms |
| Boss | 845 | 28.38 | 29.48 | 19 → 4 | 38 ms | 58 ms |
| Jeep | 127 | 27.27 | 29.34 | 31 → 10 | 40 ms | 61 ms |
| Jeep | 845 | 26.78 | 29.28 | 49 → 9 | 40 ms | 62 ms |

The first device log ended after the first pair. The repeat ended at frame 926 during the second jeep encounter. The table uses the three completed encounters from the repeat and a separate cold launch for jeep 845. The latter has the same seed and inputs but a different cache and memory history. Both jeep runs finished aboard with the same scores as before. Long gaps fell from 108 to 24 overall. Sustained 30 FPS remains unverified, especially in extended fights.

Both Simulator builds passed 325 of 325 checks, including a new obstacle on level road, overlapping pickups and contacts, precipitation recovery and staggered parachutes compared with SDK timers through touchdown. All 2,886 unit assertions passed and Lua diagnostics were clean. In a separate 8,581-frame native Simulator comparison across 12 seeds, scores and end-of-run boarding status matched the previous optimized build. Those runs forced busy mode and used accelerated time.

Longer Simulator stress tests crossed the 4 MB collection threshold on both builds. In two 25,200-frame tours with seed 845 the guard ran on 2,185 frames before and 2,951 afterward. Retained Lua memory after collection was 4,158 and 4,198 KB respectively. The bot encountered different enemies, so the difference cannot be attributed to this change alone. Check a long uninterrupted hardware session before release.

### Survival playthrough

Survival has no final wave. The maps repeat every 14 waves and bosses arrive every five. A 70-wave run covers two boss fights on each of the seven maps. Wave 71 starts the next cycle in the Jungle with the score and difficulty intact.

I used the autoplay bot in isolated native Simulator builds with a simulated 30 Hz clock and muted audio. The bot moved and fired with damage disabled through wave 70, without skipping waves or granting gear. I restored damage at wave 71 and checked that death and retry returned the player to wave 1 with zero points. This checks progression and transitions. The accelerated run cannot establish hardware frame pacing or how hard the game feels.

The first tests exposed drawing warnings when a boomerang trail or a boss hit flash crossed the screen edge. I changed the effects to draw into small transparent images so the screen clips the finished image. I also removed a zero-width fill when the boss health bar empties. The Reef replay and ten runs with damage enabled produced no further warnings. The ten runs took 29,280 frames in total and matched the original death frames and scores. The best reached wave 6.

The final replay with seed 81432800 cleared all 70 waves, defeated 14 bosses and restarted after death on wave 71. It matched the earlier run with that seed at every wave transition, including frame counts and scores. The final score was 659,200. The full 158,961 frames included the restart and produced no drawing warnings, stalls or fall rescues.

Both Lua and native Simulator builds passed 326 of 326 checks, including Soundcheck, Daily Set, Remix transitions and clipping at the left edge. All 2,966 unit assertions passed and Lua diagnostics were clean.

### Still open

- [ ] Run the five unaided sessions below. Use a separate test bundle with a fresh profile per participant. Leave the owner's save alone. Record both attempts before giving hints.
- [ ] Play the dense jeep encounter by hand on device. Check steering, fairness and cue visibility with fewer tracers. Look for hitches during dismounts. The densest scenes still fall short of 30 FPS.
- [ ] Complete Soundcheck from title to results manually. The scripted tour reached play before its time limit. Check transitions, speaker mix, resume and a cold restart with a test save.
- [ ] Repeat the device checks with the approved art and final audio. Recapture store media from that build.

## Two runs on a Playdate

For this patch the local archive `build/catalog-qa/ChopperDown-5-playtests.zip` contains five separate test apps. Unzip it on the computer. Copy the numbered `CDTestN.pdx` folder for each participant into the device's Games folder in disk mode, then eject. Use the same number for that person's two runs. Each number has its own save and is fresh only on first use. The game files match the local patch except for `pdxinfo`. Skip `tools/install.sh` for these tests because it changes band progress in the regular game.

Start five new players on fresh Normal runs. Let each play twice without instructions. Record what they actually do before asking what they noticed. Count a pickup as equipped only when the weapon changes.

| Player | Moved before damage | Equipped a drop | Used the crank | Boarded a wreck | Chose retry | Last hit understood |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | | | | | | |
| 2 | | | | | | |
| 3 | | | | | | |
| 4 | | | | | | |
| 5 | | | | | | |

Aim for four players to equip a drop and three to discover a crank action within two runs. If they miss the cue, ask where they were looking at that moment. Check whether the player can still see their character, tell heat from reload and see where a wind gust will carry them. Try a long jump, a short tap and a mid-air release on the Moon.

## Compare openings

Alternate which version each player sees first. Use matching starting gear, difficulty and seed. Change only the third arrival between a hover and the low pass. Record time to first deliberate equipment choice, wave reached, last hit and voluntary retries. Then keep the opening fixed and compare the air bonuses separately. Look for deliberate catches and changes in route.

## Friendly Daily

1. Confirm everyone sees the same D code, including the rules suffix. Play three attempts each. Use different initials if passing the device around.
2. Ask which score would move each player up a place. Check that tied scores share rank. Verify the first score and best after quitting and reopening offline.
3. Change mode and cancel once. Then confirm it and verify Normal kept the selected gear. Leave a Daily open across midnight GMT and check that the completed run keeps its start date.
4. For a development build, enable an assist briefly and then disable it. The run should display P and stay off the board. Check that a clean restart restores ranked play.
5. For an eligible hosted build, test Wi-Fi and offline behavior on a registered board. Retry before the reply arrives. Ensure the next result never shows a previous run's rank. Keep Simulator and hardware results separate.

## Audio and display

On the built-in speaker, compare music, cues and all with a complete band. Check that the pickup, advancing chain and lost chain are distinct. Toggle Reduce effects and check a busy boss fight and the Bayou in fog. Check the pause card with the menu open and verify docked crank prompts. Inspect the frame log after a busy encounter using `tools/perflog.sh`.

## Return duet and feedback

Give each player two minutes in Band practice. Repeat with sound off. In Normal, watch whether they deliberately pair the wave-two and wave-four gold drops. Record how many can repeat the duet unaided and how many choose another attempt. Aim for at least three out of five on the first measure.

1. With five weapons, hold Ⓑ and ↑ for nine frames, browse every slot and release. Repeat with the crank moving. Check that only the committed weapon spends ammo and that rapid taps recall the last pair. Repeat after a pickup with both boomerangs away.
2. Watch for a low-pass arrow while standing by a ride and carrying a fresh pickup. Check the boarding icon, quick timer and boss markers after a turn. Try the tray with the player near the top and bottom of the screen.
3. Check the coil after a pierce, the triple spark before a fork and the sliding shadow on the Moon. Check scene clarity with fog, the system Reduce Flashing preference and the in-game Reduce effects option.
4. Confirm that a completed Normal or Daily run saves its musical response. Try the same moves in practice and compare scores, postcards and band members before and after.

### Scripted Encore checks

A stationary target lost 105 health in the main game and at all four practice tempos. On the overhead stage, delaying Frost to tick 14 produced 75 damage and a one-tick retry hint. The tests also check the 99,999,999 HUD, an uninterrupted browse with Ⓑ held, same-frame ammo, the three-node fork, both boss orientations, a single neighboring gas reaction and bounded Moon steering. The audio check scheduled the new synth phrases at zero volume. Listen to the mix on a device before judging it.

## Earlier Arcade Simulator observations

Each test used a separate save. These are scripted input checks, not player preference data.

For six Daily seeds from 20261211 through 20261216, the script held B and reversed direction every 45 frames. The comparison kept opening difficulty and scoring fixed, and stopped on death, wave two or 2,550 simulation ticks. A second script held B without moving.

| Opening | Dodging reached wave two | Stationary reached wave two |
| --- | --- | --- |
| Five hovers | 5 of 6 | 0 of 6 |
| Long pass on the third arrival | 2 of 6 | 0 of 6 |
| Short pass on the third arrival, used in this build | 3 of 6 | 0 of 6 |

The shorter pass keeps a change of pace and gives the player longer to see the third craft. Test whether the difficulty increase over five hovers feels fair to new players.

For seed 20261213 the original review used a shorter 1,950-tick limit. Repeating that limit with the new build gave these results. Each script kept the starting equipment.

| Input | Original points | New points | New downs |
| --- | ---: | ---: | ---: |
| Hold B | 400 | 300 | 2 |
| Hold B and reverse every 45 frames | 600 | 1,000 | 4 |
| Hold B and hop for 9 frames every 24 | 650 | 500 | 3 |
| Turn the crank 18 degrees per frame | 400 | 500 | 3 |

Changing just the airborne finish bonus back to 250 in a test build left these four results unchanged. None of these scripts landed an airborne finish on this seed. The broader score difference involves multiple changes. Separate tests exercise airborne finishes, returns to empty gear, cooldowns and one catch per pair of falling drops.

The Daily replay test compares 330 steps at 15 and 50 Hz with additional visual random draws. Health, sampled craft positions and phases, points, initial vehicle delay and final crate details matched. This checks repeatability for this input sequence. Hardware performance and subjective control feel still need a device playtest.

## Live update

Use ten new players for the next comparison. Start five with Band practice, five with Soundcheck. Switch the order for the second exercise. Give each player the same moving encounter, both items and an unrelated drop without explaining the solution. Repeat with audio muted. Record intentional pair recovery separately from an accidental swap. Look for at least six players completing an unaided duet, more voluntary retries and no increase in unintended shots.

| Player | First mode | Unaided duet | Recovered pair | Voluntary retry | Extra shots | Muted result |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Practice | | | | | |
| 2 | Soundcheck | | | | | |
| 3 | Practice | | | | | |
| 4 | Soundcheck | | | | | |
| 5 | Practice | | | | | |
| 6 | Soundcheck | | | | | |
| 7 | Practice | | | | | |
| 8 | Soundcheck | | | | | |
| 9 | Practice | | | | | |
| 10 | Soundcheck | | | | | |

On device, check the hollow queue pip and pinned link in bright light. Check the boss count with sound off. Compare the drum accent for three steady turns with three connected starter shots. Check that the optional steam boost can be declined. Finish a Daily Set with two phrases, sign it, then beat it with a slower three-phrase finish. Replay yesterday and verify the board stays put.

Use an isolated development save to inspect the debug reset controls. Cancel a confirmation by moving away. Check that Reset assists leaves the current run unranked and Reset tuning leaves records intact.

## R5 hardware pass

- With sound muted, tap Ⓑ on the first tick of ↑. Release ↑ after two ticks, eight ticks and a tray opening. Expect one shot, one shot and silence. Repeat while the destination is reloading.
- After a duet, cross an unrelated pickup and use the return arrow. Repeat with a pinned pair. Check the three dots and the third note together.
- Try all four new postcards. Decline Ice floe and Pendulum once each. Check that a missed String section still returns the boomerang. Watch the next crate after Rimshot.
- Rehearse Cold landing with the reach stripe. Try the moving variation, restart with ↓ + Ⓑ and toggle the ghost. Check that first-tick clears stay visible.
- Record a reversal, an airborne pickup and a duet. Compare the muted strip and the audible answer. Save a band favorite, quit, reopen and play all three stages. Check that the score board and career stay fixed.
- During a boss warning, hit a healthy part on the last beat, then break another on the last beat. Verify one dent followed by one skipped attack. Try both Remix arrangements before wave 15 starts.
- In Daily Set, verify the timer pauses for the band and the solo encore has a separate best. With a test save, check that a 40th down leaves Rematch draws intact and gives a fresh Retry the new crate.
- Check the physical speaker mix, crank reversals, moving-target visibility with reduced effects and frame times on a busy Reef scene. These need device testing.

## R6 hardware pass

Use an isolated save and check the R6 and S…-3 codes before comparing scores.

- Stand under a marked drop, walk into another and jump into a third. Check pickup, score, wing refill and the recorded note separately. Repeat on clouds.
- Tap Ⓑ once while slowly turning the crank. Hold Ⓑ and speed up through ten degrees per tick. Listen for gaps. Jam, dock for two seconds, then undock. Repeat with a gear swap.
- Have a second player try Pickup line, Skip beat, Live wire and Moon bounce with sound off. Check that each effect can be declined. Compare the first and moving rehearsals. Check that the result excludes the 25-tick follow-through.
- In Precision, chill a part and move toward a second one. Try an immediate swap and then a deliberate reversal. Check the pip in direct light and the fallback prompt when Rail runs dry.
- Save Jungle, Snow and Reef favorites. Change the last interval of a recording, inspect the replacement warning, and compare the two calls. Try the connected chase and the free drills. Miss the middle move and continue. Check the speaker against the visual beat and the feel of the three-tick timing window.
- Pin a full band's request, preview it in rehearsal and earn the moving and clean stamps in separate runs. Listen for the alternate beat and cycle through featured parts.
- Sign both sides of a match, replace the favorite, relaunch and rematch from history. Finish a Daily Set and pass the coda. Check for score or career changes after each handoff.

### Simulator results for R6

Button replays completed the linked Turnaround, Air catch and Backbeat chase on each of the seven maps without replacing the player. Walking into a falling crate at five different offsets collected the item with zero airborne credits. One-tick Ⓑ presses fired once at each of nine sampled speeds from 2° to 45° per tick. A separate test let a full jam cool while docked and while another item was equipped. All 14 calendar routes and their codas cleared across the year boundary.

Three additional mixed recordings kept the same song throughout. Times below count active gameplay at 30 ticks per second and exclude the playable follow-through after a clear.

| Recorded moves | Completed | Active ticks |
| --- | --- | --- |
| Pickup line, Skip beat, Live wire | 3/3 | 139 |
| Moon bounce, Reef swim, Backbeat reply | 3/3 | 107 |
| String section, Pendulum, Cold landing | 3/3 | 190 |

The automated runs used isolated saves. They check in-game outcomes and timing. Physical controls, speaker balance and hardware frame times still need the device pass above.
