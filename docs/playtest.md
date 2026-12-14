# Chopper Down playtest

## Two runs on a Playdate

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
