# Chopper Down

![A tour of the game: every map, the bosses, a hijacked jeep, map weapons and the creatures' band](docs/media/showcase.gif)

A side-scrolling arcade shooter for the [Playdate](https://play.date). You're on foot (in the jungle, a snowfield, on a coral reef, in the dragons' Ember Crags, in the Bayou, on the Cloud Isles and on the moon); attack helicopters keep coming, each one tougher than the last. Shoot them down, grab the crates they drop, and see how many you can take out.

## Controls

| Input | Action |
| --- | --- |
| ← / → | Run |
| ↓ | Crouch (ducks under paratroopers' shots). Works in mid-air too. Hold ↓ and press ←/→ to army crawl. |
| Ⓐ | Tap to jump, hold for jetpack lift, release to descend. Tap to swim on the reef. Press to exit a ride. |
| Ⓑ | Hold to fire. A tap up to two ticks early queues one shot. A hollow pip shows the queue. Tap Ⓑ during the first eight ticks of ↑ to fire once on release. Opening the tray clears that tap. |
| ↑ | Tap within two seconds of collecting a weapon to equip it. Otherwise tap to alternate between the last two weapons. Hold for nine frames to browse all gear with ← / →. Release to equip. Firing pauses while you choose. In the tray, tap Ⓑ to pin or unpin the highlighted partner. Release ↑ to stay equipped. An = means the pair takes priority over pickups. |
| ↓ in low gravity | Dive toward the landing marker. |
| Crank | Drive, interact with the nearest marked object, use a ↓ gesture, or spin the machine gun. Only one action gets each turn. |

The system menu shows controls and the current Daily code. **Sound** offers off, music (the default), cues (music with pickups, damage, chain and result sounds) and all. **Restart** starts a fresh run. **Mode** selects Normal, Daily, Practice, Soundcheck, Daily Set, Album, Remix or Encore. During Survival, Ⓐ confirms the change and Ⓑ keeps the run.

The HUD shows health, wave and five progress marks, the next expiring perk and dots for others, gear and ammo, reload or rising heat bars, the next weapon, chain and score. W means Normal, D means Daily and P means practice. Turn on **Reduce effects** in the jukebox after a run to quiet shake, flashes and trails.

### Performance logger

Release builds skip timing and log writes. Set `DEBUG_PANEL = true` or `DEBUG = true` in `src/utils.lua` to enable profiling. With profiling enabled, `src/perf.lua` times every frame, part by part (the gun, the player, helicopters, enemies and aim, the sky, the camera, the band, the HUD, sprite updates and drawing, timers). A frame that takes over its 33 ms budget (30 fps), or comes more than 40 ms after the last, is logged with what took the time, how many sprites of each kind were about, the memory and allocation, the level and the wave. The last 60 slow frames are kept with running totals and saved to `perflog.json` in the game's data folder when the system menu opens, at game over, or from the debug panel's **PERF** tab. That tab also shows the slow-frame count, the slowest part and the worst frame, and turns on a frame graph. To read the log from the Playdate (plugged in and unlocked), run `tools/perflog.sh`, or `tools/perflog.sh --sim` for the Simulator. It copies the log to `perflog.json` and prints where the time goes.

### Debug panel

In development builds, **debug** opens eight tabs during Survival. GAME, SPAWN, WORLD, BAND, RIDES, GUNS, CRANK and PERF each show the selected setting and its controls. A scroll bar shows where you are in long lists. Up/down picks a row, left/right changes it, A toggles or runs it, B closes. Up from a tab's first row reaches the tab bar, where left/right switch tabs and down goes back into the list.

- **Restart game** (the first row): a fresh run
- **Player:** god mode, infinite ammo, give all weapons, refill health
- **Spawning and waves:** jump to any wave, spawn any helicopter pattern, a scout, the boss, a paratrooper or the jeep, drop any crate, set the crate rate (0.5x-3x; 2x by default), kill all enemies
- **Display:** FPS counter, collision hitboxes, a stats line (sprites, memory, wave, enemies), force a sky
- **Time, crank and save:** game speed (0.5x, 1x, 1.7x), freeze enemies, treat the crank as docked, unlock everything, reset save data

- **Crank settings (saved):** the crank experiments below, each switchable, with its tuning values

Set `DEBUG_PANEL = true` in `src/utils.lua` for a development build. This replaces Restart. **Reset assists** switches off temporary help. **Reset tuning** restores settings after confirmation. **Reset save data** also erases records and career progress. Moving away cancels confirmation. Opening the panel during play or using assists marks the run as practice and excludes it from scores and career stats. Release builds pin gameplay tuning to the standard rules and preserve saved sound and visual choices.

### Crank controls

Prompts appear even when docked. Ⓑ still works with the crank stationary or slightly moving. Development builds can adjust these controls under **CRANK SETTINGS**.

| Setting | What the crank does | Tuning |
| --- | --- | --- |
| Gatling machine gun | A ready Ⓑ tap fires immediately. Hold it and the faster of rotation and Ⓑ sets the pace. Spinning too fast can jam it. The bar shows heat. Dock to use Ⓑ normally. Both docking and swapping let the jam cool for 45 ticks. In `crank+B` mode, rotation requires Ⓑ. | degrees per shot, overheat speed |
| Dig in | Hold ↓ and crank backward to sink into a foxhole (default 8 px, about half your width). You take less damage and a smaller target. Hold ↓ and press ←/→ to crawl along with the foxhole (half speed, MOVES "dug in: crawl at"); jumping, or moving without ↓, climbs out. | depth, damage taken |
| Ride the wrecked jeep | A destroyed jeep (or the general's Bv206 or sub) stays behind. Walk into it and crank to climb in: crank forward to drive the way it faces, backward to reverse, faster cranking = more throttle. ←/→ turn it around when stopped, Ⓐ hops out. Runs over soldiers and jeeps; runs out of gas. | top speed |
| Air-raid siren crate | A new crate. Picking it up plants a siren (grabbed in mid-air, it drops to the ground in reach); stand by it and crank steadily (it wails, pitch rising with speed) to call in a B-52 (with a wingman) that carpet-bombs everything on screen. | seconds of cranking |
| Steer crate chutes | Hold ↓ and crank forward to drift falling crates right. In the air you can also crank backward to drift them left. | strength |
| Hotwire wrecks | Crank fast next to a wreck to start it, then fly your own rescue chopper: the d-pad flies, B fires its door minigun (your only gun while you fly; RIDES "Chopper minigun"), Ⓐ bails out. `boss` makes only the boss leave a flyable wreck. The first Normal wave guarantees a ride. About a third of other gunship wrecks can be started (they throw off sparks); the boss's always can, and every general's ride can be taken. | flight time, share you can hotwire |

Crank aiming, charged shots (rail gun, a-bomb), steering rockets, the night flashlight and the harpoon's reel (tug-of-war, cranking a hooked helicopter down) were tried and removed (the harpoon takes a helicopter straight down), and every gun auto-aims (WEAPONS "Auto-aim": `smart` leads moving targets, keeps the one it has unless another's clearly better, and prefers what's on screen and in front of you; `nearest` aims straight at the closest).

### Other experiments

More saved switches below the crank settings in the debug panel, also in `src/settings.lua`:

| Section | Setting | Choices (default first) |
| --- | --- | --- |
| Visibility | Helicopter body | `white` (the outline art filled in), `shaded` (a light grey), `see-through` (the old look) |
| | white edge | `on` (a 1 px white rim round the helicopter), `off` |
| | Player outline | `black+white` (a black ring, then a white one), `black`, `off` |
| | Bullets | `outlined` (white rim), `big` (bigger core too), `classic` |
| | enemy shots | `round` (told apart from yours), `square` |
| Helicopters | Hover time | 3x (1x is 2 s, growing 0.1 s with every kill up to 5 s; 2x, 3x or 4x as long) |
| | then | `swing over` (cross to the other side of you, still on screen and shooting, and hover again), `fly off` (the old swoop off screen and back) |
| Vehicles | Gun damage riding | 1.5x (1x, 2x or 3x): your shots while in a hijacked jeep, Bv206, sub or helicopter |
| | Armour riding | 25% less damage taken (0%, 15% or 50%) |
| Moves | Jetpack boots (hold A) | `on` (in the air, keep holding Ⓐ to fly up on a JET gauge: 2 s of fuel that refills in 4 s, slower in the air), `off` |
| Moves | Army crawl (down+left/right) | `on` (hold ↓ and press ←/→ to creep along, 45 px a second; dug in too, at half speed), `off` |
| Moves | Duck in the air | `on` (hold ↓ mid-air to tuck up and dodge; you still steer), `fast fall` (also drops you fast), `off` |
| Weapons | Weapon balance | `new` (every gun has a job: the machine gun does 20 damage a second, uzis 100, the shotgun 60 up close with pellets losing punch at range, grenades 35 and the RPG 60 a hit with blast damage round them, the rail goes through everything in a line, the harpoon only does 150 to Hinds and bosses, and the a-bomb's blast hurts everything near it), `classic` (the old numbers: 10, 320, no blast damage) |
| Weapons | Map weapons | `on` (each map's own weapon in a gold crate once a visit; it never runs out), `off` |
| Weapons | Crates | `new` (every crate and its icon drawn in code: wooden weapon crates, metal power-up cases, gold map-weapon crates), `classic` |
| Weapons | Guns and shots | `new` (new art for every gun but the harpoon, drawn in front of the player: a white rim, recoil, muzzle flashes, spent cases and back-blast; tracer bullets; a rocket with a flickering exhaust flame and puffs of smoke; a tumbling grenade that flashes as its fuse runs down; a fat a-bomb with box fins that wobbles as it falls; a coiled rail flash on a successful pierce), `classic` |
| Harpoon | Harpoon gun and rope | `new` (a chunkier gun with a line reel; a twisted line that droops as it pays out and pulls taut when it hooks, shuddering while a hooked helicopter pulls), `classic` |
| | Harpoon aimer | `lock-on` (dots that stop at the first thing the harpoon would hit, with a lock-on box round it; put away while reloading), `dashes` (the old aim line) |
| Maps | Toucans | `new` (the jungle's toucans drawn in code), `classic` (the original sheet) |
| Creatures' band | A band for each map | `on` (Ember Crags has the dragons, the Bayou the swamp jug band, Cloud Isles the winged ones, the moon the moon folk, the other maps the legends; each band's count is saved on its own), `off` (the legends everywhere) |
| | Band song | `by map` (the default): each map's own songs take turns (Mountain King, Skaters' Waltz and Jingle Bells on the snowfield; Tico-Tico, Day-O and The Elephant with the first three in the jungle; Drunken Sailor, the Sailor's Hornpipe and Aquarium on the reef; Scotland the Brave, Night on Bald Mountain and Danse Macabre in Ember Crags; the Saints, Turkey in the Straw and Cotton-Eyed Joe in the Bayou; Ride of the Valkyries, Flight of the Bumblebee and Morning Mood on Cloud Isles; Clair de Lune, Also sprach Zarathustra and Hey Diddle Diddle on the moon). `by wave` plays all 24 in turn, or pick any one song |
| | by wave: switch every | 2 waves (1, 2, 3 or 5) |
| | Time between creatures | 5 s (2, 5, 10, 20 or 40): once one's in the cave, the next sets off this long after |
| | Creatures walk and climb | 2x (1x, 1.5x, 2x or 3x the old pace) |

## How a run goes

Wave one gives you more time between enemy shots. The first Normal takedown leaves a sparking wreck to hotwire and, with crates enabled, drops Uzis nearby. The third craft makes a low pass. Cross the bridge on wave two for the gold boomerang. Watch for skid trails on snow, follow bubbles on the reef and look for rising sparks before a heat vent lifts you. Try shooting a full gas bubble near a trooper. A gust arrow shows the wind at your landing spot on Cloud Isles. Complete all seven maps from wave one to earn the circuit badge.

- **Survival has no final wave.** Bring down five enemy craft to clear a regular wave. Every fifth wave ends when you defeat the boss. A new wave brings a banner, a health crate and a change of sky.
- **Difficulty** carries over between maps. As you bring down more craft, standard gunships gain health, fire faster and hover longer. Health tops out at 400 after 15 takedowns. Hover time is the last stat to reach its limit, after 30 takedowns. From there the challenge comes from the mix of enemies and terrain.
- **Levels** change every 2 waves:
  - **Jungle** (waves 1-2): eight screens long, left to right:
    - a camp
    - a rope bridge over a gap
    - temple ruins with a ziggurat to climb
    - a waterfall pool, with a tunnel behind the falls where the spray hides you
    - a log across a ravine
    - the enemy outpost, with sandbags, a watchtower and a helipad

    Its tiles are drawn in code (mossy earth, carved stone, ferns, monsteras, banana plants, vines), and the map is a text grid in `src/levels/jungle.lua`. Palm trees stand along it. Behind it are mountains, palms and a waterfall beside the cave mountain; the backdrop scrolls slower on a long level, so the cave stays in view.
  - **Snowfield** (3-4): ice you slide on, snowdrifts that slow you down, and a log bridge over a crevasse.
  - **Coral reef** (5-6, with the boss): underwater, where you swim with A. There's a sunken ship to stand on, sharks cruising past, and bubbles. Patrol boats (and small speedboats for the scouts) ride the surface instead of helicopters, firing down from the bow and dropping depth charges; they sink when you shoot them. The boss here is a battleship (below).
  - **Ember Crags** (7-8): the dragons' land. A burnt village, black volcanic rock split by lava pits (fall in and it burns you and bounces you out), a drawbridge over a castle's lava moat, a ruined courtyard with a broken tower to climb, and crags up toward the dragons' mountain. Heat vents puff hot air you can ride up. Ravens sit in the dead trees and take off when you come near; salamanders potter on the rocks. Behind it a volcano smokes, a ruined castle stands on a hill, and bones are piled outside the dragons' cave. Its weather is clear or ash fall.
  - **The Bayou** (9-10): a muddy swamp. Murky pools you wade through slowly; lily pads hold you up for a moment, then sink; an alligator lies in the big pool like a log and snaps when you wade close. Swamp gas bubbles up in the pools: shoot a fat bubble and it goes up in a fireball that hurts any helicopter, soldier or jeep near it (and you, if you're close). A boardwalk on stilts crosses the big pool, past a shack. Herons flap off when you come near, dragonflies dart about and frogs plop into the water. Cypresses hung with moss behind, a tin lean-to over the cave. Its weather is fog (a white haze over everything but a clear patch round you) or rain.
  - **Cloud Isles** (11-12): islands floating in the sky. Clouds hold you up when you land on them from above, and you jump up through them; some drift, carrying you along. Gusts of wind shove you sideways (a windsock shows which way, and streaks blow across the screen). Fall off the bottom and a cloud catches you and puts you back where you last stood, a little hurt. A chain bridge, a beanstalk with a giant's boot at the top, puffball flowers, a snagged kite, and geese flying over in a V. Far isles pour waterfalls into nothing, a sky whale drifts by, and the band's mountain floats on the clouds.
  - **The moon** (13-14), the Sea of Tranquility: low gravity, so you jump high and float down. Lunar landers on thrusters come instead of helicopters (there's no air for a rotor), and no paratroopers. A landing site with the first bootprint in the dust, a crater with a golf ball in it, a moon base of glass domes, an antenna and a flag, a crashed lander you can climb on, and crystal slopes. The moon rabbit hops about, a rover trundles and beeps, the cow jumps over the moon now and then (the Earth hangs in the black, starry sky), and the dish runs away with the spoon.
  - Wave 15 takes you back to the Jungle for a boss fight. Maps repeat every 14 waves, so it takes 70 waves for the map and boss schedules to line up again.
- **The creatures' band:** now and then a mythical creature walks across the background, playing a medieval instrument, to the mountain with the cave in it. It throws a grapple hook over the peak, climbs the rope hand over hand up to it, and unhooks it at the top; the mountain opens up so you can see inside. Bigfoot comes first: he ties a fixed rope on the left peak and lets it down a crack into the cave, then lights a fire. Everyone after him crosses the ridge to that rope, slides down it and steps off onto their ledge. The next one sets off a few seconds after the last is inside. They stay in view, playing and singing, each adding a part of the song, and the band keeps playing what it has so far, over and over, until all eleven play the whole thing together. Each map can have its own band (debug panel "A band for each map"): in Ember Crags it's the dragons, eleven of every shape and size (an old bearded one leads them in on the pan flute, Big Red plays the bagpipe, and there's a stubby drummer, a fat one on the hurdy-gurdy, a skinny lutenist, a two-headed crumhorn player, a giraffe-necked harpist, a wyvern with a tambourine, a long noodle on the shawm, a sea serpent with a psaltery and a just-hatched baby on the recorder); their cave has a nest of eggs, scorch marks, a hoard of gold, and a knight's sword and helmet. In the Bayou it's the swamp jug band: a bullfrog blowing a jug leads them in, then an alligator on the accordion, a weedy swamp monster on a bass drum, the legends' goblin and troll, a possum on the banjo, a snapping turtle on a washtub bass, a crawdad on a washboard, a mosquito on a kazoo, a tree frog on the fiddle and a will-o'-the-wisp on a tin whistle, in a mud cave under cypress roots lit by jars of fireflies (a rocking chair, fishing nets, old jugs, an alligator skull). On Cloud Isles it's the winged ones: the wind spirit on pan pipes, a cloud sheep with a bagpipe of its own wool, a thunderbird drummer (lightning on the beat), an owl on the hurdy-gurdy, a harpy on the lute, a roc on the crumhorn, a pegasus with a harp, a bat with a tambourine, the legends' griffin and phoenix, and a hummingbird at a psaltery, in a hollow inside the floating mountain lit by a star in a lantern. On the moon it's the moon folk: a tall alien on the theremin leads them in, then little green twins sharing a space bagpipe, the moon rabbit pounding rice cakes for the drum, a robot cranking a music box, a long-lost astronaut on the ukulele, a blob alien on the tuba, a three-eyed alien with a laser harp, the cow that jumped over the moon with a cowbell, a keytar alien, a crater crab on crystal chimes and a moon moth on the flute, in a lava tube lit by glowing geodes (a wheel of cheese, a flag, old bootprints, a satellite dish for a stage). Each member is drawn playing the part you hear. Everywhere else it's the legends above. Each band's count is saved separately. The Jungle has seven songs and each other map has three. The debug panel picks one, or has them take turns every few waves. Progress is saved across runs.
- **Helicopters** come as gunships or small, fast scouts, with different attack patterns that unlock wave by wave: hovering (they stay over you a while, then swing across to your other side), strafing runs, bombers and snipers (watch for the dotted aim line). From wave 3 there are two at once. From wave 2, gunships drop paratroopers. From wave 4 a **Hind** may come instead: a heavy, dark rocket gunship that hangs off to one side of you, lights up its rocket pods as a warning, then fires a fan of three rockets at you (dodge them); it moves to your other side every third salvo, and takes more hits to bring down (250 points).
- **A boss** shows up every 5 waves: a twin-rotor heavy gunship, armoured all over its hull. Its weak points hang underneath. The chin turret sweeps bursts across you, and two rocket pods fire slow rockets that home in a little; each part flashes before it fires. Wreck all three and the belly hatch blows open: the core is exposed, and the boss comes lower, charges past and drops bombs. Shoot the core to bring it down.
  - **On the reef** the boss is a battleship riding the surface, its big guns above the waves and its weak points below them where you swim: torpedo tubes in the bow (a pair of torpedoes that find your depth), a sonar dome under the bow (it pings, then the big guns fire a salvo that plunges into the water around you) and the screws at the stern (they churn, then it rolls depth charges fused for your depth). Wreck those and the armoured keel plate blows off the magazine; she rams back and forth dumping charges until you hit it and sink her.
- **The general's jeep** (from wave 3): a cigar-chomping general drives up steps and hops walls to reach you, charges, and lobs grenades while a gunner in the back fires bursts. It only hurts if its front hits you on the ground, so jump it. Shoot the gunner off for 150, or the jeep for 300. On the snowfield he drives a Bv206 tracked carrier (the gunner rides in the roof hatch); on the reef he crawls the sea floor in an NR-1 research sub on its wheels and fires torpedoes; in Ember Crags he rides a half-track and hoses you with a flamethrower when you're close in front of it; in the Bayou he skims along in an airboat with a big caged fan; on Cloud Isles he hops about in a gyrocopter; on the moon he drives a moon buggy in a fishbowl helmet. Hijack any of them: riding, your gun hits harder and you take less damage, and B sprays a gatling mounted on it (infinite ammo, two rounds a frame, your only gun while you drive; RIDES tab "Car gatling"). Crates the car or chopper touches are picked up (RIDES "Collect crates riding"). A crate of a gun you already carry adds its ammo ("+6 RPG AMMO"). Hotwire a helicopter wreck and you fly your own white rescue chopper, sitting in its open door.
- **Scoring** rewards fast finishes, mid-air kills (+75), harpoons and crashes. Each kill builds the chain up to ×5. Taking damage breaks it. Catch a falling drop on foot while airborne with another craft still fighting for +250 once per downed craft. The run modifier applies to the catch. The chain applies to kills only. Each wave allows one general's vehicle spawn.
- **Crates** normally fall in pairs per helicopter (the debug panel's crate rate changes this). They sometimes land far away or on the bridge, vanish after 8 seconds, and helicopters will shoot them.
- **Wrecks** of downed gunships burn on the ground for a while. Crouch behind them for cover.
- **Rockets and the a-bomb** flatten scenery (plants, pines, snowmen, coral, bridge rails) and scatter snowdrifts.

## Between runs

| Result | Local scores |
| --- | --- |
| ![A third-place run with 450 points to the next rank](docs/media/screenshots/run-result.png) | ![The same score highlighted on the Standard board](docs/media/screenshots/local-scores.png) |

**Ⓐ retries immediately.** The result shows your board, local rank, gap, best, wave, downs, longest chain, last hit and the next reward. Extra unlocks are marked in Awards. Once you have everything, try reaching the reef with 40 health, clearing the circuit or improving your best wave. These goals do not change scores.

| From results | What you can do |
| --- | --- |
| Ⓑ Scores | Browse boards with ← / →. ↓ shows starter details. On the local Daily board, press ↓ again for the gap, nearby scores and change since your first attempt. ↑ on the current board signs your run. Move between letters with ← / →, change letters with ↑ / ↓ and save with Ⓐ. Ⓑ backs out. Ⓐ retries directly from the board. |
| ↓ Loadout in Normal | Select rules and starter with ↑ / ↓, change with ← / → and launch with Ⓐ. Standard, Glass cannon (triple damage and half health), No crates (double score, no drops of any kind) and Late start (wave 3, ×1.5) have separate boards. |
| ↑ Jukebox | Browse with ← / →. Ⓐ previews a full band. Press Ⓐ again to set or clear the Normal opener for that map. Use ↑ / ↓ for Reduce effects, Awards, Postcards and Play mode. |
| ↓ in Daily | View Awards. Daily uses Standard and the machine gun. Retrying keeps your Normal choices saved. |

**Local scores** work offline. Each board keeps five entries plus your latest score, even below fifth. Ties share rank and earlier entries keep their slots. Initials carry forward until changed. Awards preserves the previous shared high as a legacy best. Practice runs are unranked.

**Daily** uses the GMT date at the start of the run. Compare a screenshot with friends using the same code, such as `D20261213-R6`. Try as often as you like. The game keeps your first attempt and best for each of the last seven played dates. A run that ends after midnight stays on its original local board. Retry starts today's challenge.

R6 starts fresh boards for airborne scoring, starter timing and movement combos. Daily Set codes end in -3. Look for a rising note on eligible crates. Ground pickups give the item, and airborne catches also earn the bonus and can restore Remix wings. The previous boards stay archived in the save. Existing career progress, unlocked equipment, bands and the legacy high carry over.

**Hosted Daily** is disabled in the sideload build. Eligible Season or Catalog builds need a descending daily board registered for the game's bundle ID with midnight GMT resets enabled by Panic. Set `Records.catalogDailyID` in `src/records.lua` to that board ID for the eligible build. Local saves finish before the asynchronous request. The SDK may queue offline scores and show cached results. See [Panic’s Scoreboard API guide](https://help.play.date/catalog-developer/scoreboard-api/) and the [playtest checklist](docs/playtest.md).

**Rematch** replays the last seed, starter, modifier and ordered crate pool. Normal Retry refreshes the pool with new unlocks. Select Play mode on the jukebox and press ← from Practice. The game compares first down, wave two, first duet and first boss clear with your fastest times on that seed, starter, crate pool and rules. Negative times mean faster. A duet or air catch can take the highlight spot on the result. Peak paid shows the largest chain multiplier actually used. The live HUD shows the next multiplier.

### Soundcheck, Daily Set and Remix

Open **Mode → soundcheck** from the system menu, or press ↑ twice after a run and change Play mode with ← / →. Ⓐ starts the selected activity.

| Soundcheck | Daily Set scores |
| --- | --- |
| ![Three borrowed pairs and a 45 second clock](docs/media/screenshots/soundcheck.png) | ![Local Daily Set times](docs/media/screenshots/daily-set.png) |

- **Soundcheck** gives you 45 active seconds for Storm relay, Glass bell and Return duet. Tap Ⓑ to play, release ↑ to swap, then tap Ⓑ again. Wait for the ice on the first two. Swap quickly on Return duet. Each success brings in three more musicians. The clock pauses during their responses. The game saves your fastest full set and its splits.
- **Daily Set** cycles through 14 three-stage tours by GMT date. Each has an opening combo, a movement challenge and a closing duet. The 45-second clock pauses for the band. Compare the S code. More stages cleared wins, then the lower time at the last clear. Ties share rank. Ⓑ opens the local board and Ⓐ lets you sign your latest result there. Use ← / → on the title to practice the previous six days. Replaying old sets leaves the board unchanged. A complete tour unlocks ↑ on the result for a 20-second coda built around the same movement challenge, with a best time for that route. Press → after clearing any set to pass it to a friend. Ⓑ returns to the tour.
- **Remix** starts at the returning wave 15 boss. Audition both arrangements with ← / → at the opening, after that fight and on each map change. **Air catches** gives you a wing on the HUD for an extra jump. Catch a falling crate to refill it and a second to hear the harmony. **Precision** gives you a dash and Rail ammo after duets. Chill a boss part and hit the same part with Rail. Reverse direction to use the dash while ready. Each choice features a different musician. Remix has its own personal best.

On these modes’ titles or results, ↓ exits and Ⓐ plays. None of them changes Survival records, career stamps or permanent band membership.

### Play my encore

After a run press ↑ twice, then ← twice from Practice. Choose **Encore** with Ⓐ. The jukebox keeps up to three different highlights from your latest recorded run. Reversals set the bass, catches play a high note and duets answer in a second voice. The two-bar strip stays visible with sound off. A house take is available until you record a run.

| Jukebox | Completed encore |
| --- | --- |
| ![Three recorded cues and the two-bar pattern](docs/media/screenshots/encore-library.png) | ![Completed sequence of three challenges](docs/media/screenshots/encore-finish.png) |

Press ↑ to save one favorite per map. If the slot contains a different take, check its last move and time, then press ↑ again to replace it. Press ↓ to hear the phrase again or ← / → to browse. Ⓐ opens the recording. **Mode → encore** goes straight to the last sequence.

**Play the call** with Ⓐ. The spacing between highlights shapes the beat. Follow the pointer to the solid note. Complete the move within three ticks of that beat for harmony. You have ten seconds per move. A miss keeps the music going. On one map, reverse, jump into the Uzi crate, then answer both barrels with the starter in one chase. Other combinations automatically change setups. The result shows the active time and signed timing error for each move. Ⓐ retries, Ⓑ returns and ↓ exits. For individual drills with no beat grading, press ↑ on the title.

| Connected chase | Signed match |
| --- | --- |
| ![Air Catch with the beat strip](docs/media/screenshots/encore-live.png) | ![A local match with timing errors](docs/media/screenshots/match.png) |

**Pass the Playdate** with → on a take's title or solo result. Both players get the same recording and borrowed gear. Use arrows to edit initials and Ⓐ to sign each performance. Most moves wins, then the lower sum of absolute timing errors on moves both players cleared. Ⓐ starts a rematch. Press ← on an encore title to browse saved matches. The most recent 24 distinct recordings keep their signed results independently of favorites. Matches are local and separate from Survival and Daily Set scores.

### Band practice and postcards

From the results screen press ↑, then ↑ again to highlight **Play mode**. Leave it on Practice and press Ⓐ. You can also choose **Mode → practice** in the system menu. Switching from a live game ends that attempt after confirmation. ↓ leaves practice and starts a fresh run in your prior mode.

| Return duet | A saved duet between two bands |
| --- | --- |
| ![Practice inputs for Return duet](docs/media/screenshots/return-duet.png) | ![Rimshot in the postcard album](docs/media/screenshots/postcards.png) |

Press Ⓐ to start. Tap Ⓑ to throw, ↑ to swap, then Ⓑ to chill the target before the return. A doubled return gives 105 damage in the drill. The four stages run at 15, 20, 25 and 30 ticks per second. Ⓐ advances or retries. On a stage result, ← / → selects a stage. Turn the crank or hold ↑ to review the last success. Practice leaves records, postcards and band membership alone.

In a regular run, find the gold boomerang on wave two and Frost on wave four. Keep the pair handy with a tap of ↑. Each map has a three-note response. A duet layers two voices. The three dots fill on completion. A left arrow by the next item offers a return swap for 2.5 seconds, even through one pickup. A pinned pair takes priority. With sound off, the name of the move still appears on screen.

| Duet | What earns it |
| --- | --- |
| Return duet | Throw, swap to Frost and shatter on the way back. |
| Storm relay | Strike a chilled target with lightning. |
| Firestorm | Strike a target still burning from the flamethrower. |
| Bottled lightning | Strike a target still burning from a mortar pool. |
| Cold landing | Start the pull, wait for the stripe, chill, then resume the pull. |
| Backbeat reply | Connect both Uzi sides, then use the starter on the same target within two seconds. |
| Glass bell | Wait for Frost to land, then play Rail. |
| Skate and catch | Reverse direction on Snow as a returning boomerang crosses a new target. |
| Wake chorus | Curve a torpedo into a boat, then swim through the three rings within six seconds. |
| Steam lift | Use rising Flame on a chilled craft near a vent. Hold Ⓐ in the steam for an extra lift. |
| Jug skip | Bring a boomerang back through a burning pool and into a full gas bubble. |
| Rimshot | Follow both Uzis with a Shotgun Starburst on the marked craft. The next falling crate drifts closer. |
| String section | Throw the boomerang and switch to Rail. Play the flash at the return diamond for one orbit. |
| Ice floe | Curve into a chilled Reef boat with the torpedo. Tap Ⓐ in the rising ring for a lift or swim past it. |
| Pendulum | Throw the boomerang, jump and hook with the harpoon. Hold a direction at the apex catch to swing. |
| Pickup line | Mark a craft with both Uzis, then send the boomerang through it. Cross a falling box on the return to tow it closer. Jump for the catch. |
| Skip beat | Bank a grenade and send the center of a Shotgun spread through the rising ripple. Press Ⓐ on the ring to spring up. |
| Live wire | Hook a craft and play Storm on the bright knot. Reverse as the second note reaches you for a dash. |
| Moon bounce | Release Tractor at the stripe. Catch the rising craft with RPG splash. Press Ⓐ in the hollow moon ring for a rebound. |
| Lunar cadence | Steer a tractor landing within five pixels of the center notch. The wider zone still earns Moon landing. |

The Storm tray marks a matching partner with a star when the target is chilled or burning. On bosses, three marks beside each warning part count down. A notch on the bracket shows whether you have the right part. A hit on the final beat leaves a dent and sounds an accent. Break a part on its final beat to make the next attack rest. The musician and bar show the timing with sound off.

**Jukebox → Postcards** has 37 moves. Browse with ← / →. Ⓐ rehearses a locked move or plays a saved response. ↓ drills either one with borrowed gear for 30 seconds. On the title or result, ↑ switches between the first take and a moving variation. A clear banks the time immediately. Keep moving for 25 ticks or release and tap Ⓐ to skip. After a try, Ⓑ toggles a ghost of your previous position. Hold ↓ + Ⓑ for 12 ticks to restart mid-attempt. Exit from the result with ↓. Stamps only save at the end of ranked runs, at most one per card per run. Discover the move, repeat it on a recently moving target or while moving for terrain and vehicle tricks, then play it after three uninterrupted seconds without taking damage. Damage on the finishing tick counts. Older cards start at one stamp. Return duet preserves the fastest recorded timing.

With eleven members, press ↑ on a postcard to pin or unpin a musician's request. One stamp reveals the part, two unlock the alternate rhythm and three unlock the solo. Preview even locked parts in rehearsal. Play a full band in the jukebox and cycle ← / → to feature collected soloists. ↓ stops the preview.

In Precision Remix, follow the ice pip and chevron. A quick switch to Rail favors that part for 36 ticks after chilling. Reverse direction deliberately to return to nearest-part aiming. A successful duet restores a Rail shot and readies a dash.

After a band reaches eleven members, the next feat selects a featured musician for the next song. Each band's walk resumes when it returns in that run. Jungle cycles through all seven songs across visits. Three steady crank rotations or a clean starter burst complete a short rhythm on the HUD.

## Crates

Ordinary drops can include the harpoon and other gear before you unlock them as starters. Three harpoon kills unlock it as starting gear. A-bomb drops still require 40 kills in Normal.

- **Weapons:** uzis (a short burst that shreds), shotgun (close up), grenade launcher (blasts troops and jeeps), RPG (heavy hits, with a blast), rail gun (stuns, and goes through everything in a line), a-bomb (a huge blast) and harpoon (drags a gunship or scout down in one hit; a Hind or boss just takes 150). Picking up a weapon you already have adds ammo.
- **Map weapons (gold crates):** each map has its own weapon, dropped in a gold crate halfway through each visit (the map's second wave), a little way off so you have to go for it. Gold crates last 20 seconds and helicopters can't shoot them. Map weapons never run out: their ammo refills on its own, so once you have one it stays with you map after map for the rest of the run (another gold crate tops it up).
  - **Jungle: boomerang.** Thrown out in an arc to the target and back to your hand, hitting on the way out and again on the way back. You have two.
  - **Snowfield: frost cannon.** Three shrinking ice marks show the shatter window. A direct hit from a different weapon deals double damage. Burn ticks, gas and splash leave the bonus intact.
  - **Reef: torpedoes.** Each steers itself to the nearest enemy; boats take double.
  - **Ember Crags: flamethrower.** A short cone of fire while you hold Ⓑ, setting everything in it burning for three seconds. Its fuel refills when you let go.
  - **Bayou: moonshine mortar.** Lobs a jug high that bursts into a burning puddle; troops and jeeps that cross it catch fire.
  - **Cloud Isles: storm caller.** Each spark shows one reachable target. Bolts can fork from a previous hit.
  - **Moon: tractor beam.** Hold it on a helicopter to drag it down; when it hits the ground it's wrecked ("BEAMED DOWN"). Move left or right to nudge the drop toward the striped crater. Bosses take damage.
- **Power-ups:** health, shield, 3x damage, slow-mo (slows enemies) and infinite ammo. Timed power-ups count down in the HUD.

## Screenshots

| | | |
|---|---|---|
| <img src="docs/media/screenshots/combo.png" width="260" alt="A run at a x5 combo"><br>A run at a x5 combo | <img src="docs/media/screenshots/jungle-outpost.png" width="260" alt="The jungle's enemy outpost"><br>The jungle's enemy outpost | <img src="docs/media/screenshots/snowfield.png" width="260" alt="The snowfield"><br>The snowfield |
| <img src="docs/media/screenshots/reef.png" width="260" alt="Under the coral reef"><br>Under the coral reef | <img src="docs/media/screenshots/ember-crags.png" width="260" alt="Lava pits in Ember Crags"><br>Lava pits in Ember Crags | <img src="docs/media/screenshots/bayou.png" width="260" alt="The Bayou's boardwalk"><br>The Bayou's boardwalk |
| <img src="docs/media/screenshots/cloud-isles.png" width="260" alt="Caught by a cloud on Cloud Isles"><br>Caught by a cloud on Cloud Isles | <img src="docs/media/screenshots/moon.png" width="260" alt="The moon base"><br>The moon base | <img src="docs/media/screenshots/hind.png" width="260" alt="A Hind's rocket salvo"><br>A Hind's rocket salvo |
| <img src="docs/media/screenshots/boss.png" width="260" alt="The boss gunship"><br>The boss gunship | <img src="docs/media/screenshots/boss-core.png" width="260" alt="Its core exposed"><br>Its core exposed | <img src="docs/media/screenshots/battleship.png" width="260" alt="The reef's boss: a battleship"><br>The reef's boss: a battleship |
| <img src="docs/media/screenshots/hijacked-jeep.png" width="260" alt="A hijacked jeep's gatling"><br>A hijacked jeep's gatling | <img src="docs/media/screenshots/rescue-chopper.png" width="260" alt="Flying your own rescue chopper"><br>Flying your own rescue chopper | <img src="docs/media/screenshots/storm-caller.png" width="260" alt="Cloud Isles' storm caller"><br>Cloud Isles' storm caller |
| <img src="docs/media/screenshots/band.png" width="260" alt="The creatures' band in its cave"><br>The creatures' band in its cave | <img src="docs/media/screenshots/dragon-band.png" width="260" alt="The dragons' band in Ember Crags"><br>The dragons' band in Ember Crags | <img src="docs/media/screenshots/loadout.png" width="260" alt="Game over: the next run's loadout"><br>Game over: the next run's loadout |

## Building

Requires the [Playdate SDK](https://play.date/dev/).

```sh
pdc src ChopperDown.pdx
open ChopperDown.pdx   # opens in the Playdate Simulator
```

For the hardware build, run `tools/build_release.sh`. It uses GNU Make and the ARM embedded toolchain (arm-none-eabi-gcc with newlib) to compile the vehicle projectile accelerator and stages it alongside the Lua game. The build also needs a host C compiler, Lua 5.4 and FFmpeg to render the full band from the scores as streaming mono ADPCM loops (about 10 MB). Solo lines, partial lineups and musical cues still play live. The plain pdc command above uses the portable Lua implementation and live synthesis. Both use the same artwork and hit handling.

Set `DEBUG = true` in `src/utils.lua` to turn on logging and the FPS counter.

To put it on a Playdate plugged in over USB (unlocked), run `tools/install.sh`: it builds, copies the game over, and launches it. Every install resets every map's band to 0 (the high score and settings are kept).

## Tests

```sh
tests/run_all.sh          # type check, unit tests (seconds), then the Simulator tests (~10 min)
tests/run_typecheck.sh    # LuaLS type check (.luarc.json, Playdate type stubs, types/)
tests/run_unit_tests.sh   # plain Lua 5.4, no Simulator
SIM_TEST_FILTER=boss tests/run_sim_tests.sh   # only Simulator tests whose name contains "boss"
SIM_BUNDLE_ID=com.example.mine tests/run_sim_tests.sh   # run beside another checkout's tests
tests/run_autoplay.sh [invincible] [allguns]   # watch a bot play forever
```

`tools/make_showcase.sh` records the GIF at the top (`docs/media/showcase.gif`, needs ffmpeg): the autoplay bot plays a scripted tour of the game (`tests/showcase/showcase_main.lua`) in the Simulator. The screenshots in `docs/media/screenshots` are from `tests/run_sim_tests.sh`.

## Releases

See the [Catalog art audit](docs/catalog-art-audit.md), [designer brief and file register](docs/catalog-art-handoff.md) and [release checks](docs/playtest.md) before submission. The existing [store artwork, screenshots and demo GIFs](docs/media/store) are reference material for the previous version.

Releases are on the [Releases](https://github.com/t1miller/chopperdown-playdate/releases) page, as tags `vX.Y.Z`. Each has `ChopperDown-vX.Y.Z.pdx.zip` to sideload at [play.date/account/sideload](https://play.date/account/sideload/) (or unzip and open in the Simulator). Every release keeps the bundle ID (`com.trent.chopperdown`) and raises the build number, so it installs over the last one and keeps its saves. `CHANGELOG.md` lists what each release changed.

How a release is made:
1. All changes reach `main` through pull requests, which need the **Tests** and **Build** checks to pass (`.github/workflows/ci.yml`).
2. **Actions > Cut release > Run workflow** (or `gh workflow run cut-release.yml -f bump=minor`), choosing patch, minor or major. It sets the new version in `src/pdxinfo` and raises its `buildNumber` by one, adds the pull requests merged since the last release to `CHANGELOG.md` (`tools/cut_release.sh`) and opens a "Release vX.Y.Z" pull request. It bumps the last release's tag, or before the first tag the version in `src/pdxinfo` (1.1, so a minor bump makes 1.2.0).
3. Run the Simulator tests, try the pull request's build (its CI run's **ChopperDown.pdx** artifact) on a Playdate, and check `DEBUG_PANEL` in `src/utils.lua` is set the way the release should ship; then merge.
4. Merging tags the commit `vX.Y.Z` and publishes the GitHub Release with the changelog entry and the `.pdx.zip` (`.github/workflows/publish-release.yml`).

`tools/build_release.sh` builds that package locally into `build/release/`, exactly as `src/` and `src/pdxinfo` describe it.

To fix a release when `main` already has unreleased changes, branch `release/X.Y` from the `vX.Y.Z` tag, merge the fix there through a pull request, build and release it by hand (`tools/build_release.sh`, `gh release create`), then bring the fix into `main` as well.

## Code layout

| Path | What's there |
| --- | --- |
| `src/main.lua` | Entry point and frame loop |
| `src/game.lua` | One round of play: spawning, scoring, game over |
| `src/constants.lua` | Screen, map, and z-order constants |
| `src/utils.lua` | Logging, math helpers, image cache |
| `src/save.lua` | Settings and saved progress |
| `src/records.lua` | Versioned local boards and optional hosted Daily |
| `src/mastery.lua` | Postcard goals, earned moves and musical replies |
| `src/practice.lua` | Four Return duet stages and crank review |
| `src/live.lua` | Session transitions, postcard rehearsals and Remix |
| `src/soundcheck.lua` | Timed solo and daily sets |
| `src/encore.lua` | Recorded highlights, two-bar playback and map favorites |
| `src/stage.lua` | Continuous encores, beat grading and local matches |
| `src/duets.lua` | Crate tows, ripples, tether notes and rebounds |
| `src/ui/guidance.lua` | Control prompts, landing marks, aim brackets and pause help |
| `src/sfx.lua` | Synthesized sound effects (no audio files) |
| `src/music/` | The creatures' songs (Sumer is icumen in, Hidden Past and the Agincourt Carol, 11 parts each) and their sequencer |
| `src/gun_ammo_types.lua` | Weapon and ammo definitions |
| `src/perk_types.lua` | Timed power-ups |
| `src/player/` | Player movement and physics |
| `src/director.lua` | Waves, what spawns next, the sky |
| `src/score.lua` | Points, combo and bonuses |
| `src/progress.lua` | Stats between runs, unlocks, modifiers, daily seed |
| `src/rng.lua` | Seedable random numbers (daily challenge) |
| `src/crank.lua` | Crank input, read once per frame |
| `src/settings.lua` | Experiment switches and tuning (debug panel, saved) |
| `src/vehicles/` | The rideable jeep (Bv206, sub) and the hotwired helicopter |
| `src/sky.lua` | Rain, snow, ash and fog overlays |
| `src/effects.lua` | Impacts, blasts, smoke, pop-ups, banners, aim lines, shake |
| `src/helicopter/` | Helicopter kinds, attack patterns, bombs, crash, explosion, wrecks, pilot, the patrol boat art |
| `src/enemies/` | Paratroopers, the general's rides (jeep, Bv206, NR-1 sub and its torpedoes) and the boss (the gunship, and the battleship on the water) |
| `src/gun/` | Player gun, the helicopter's minigun, the map weapons' guns drawn in code |
| `src/ammo/` | Bullets, projectiles and their trails, the rail beam, the harpoon |
| `src/weapons/` | The weapon balance (new/classic), blast and burn damage, the map weapons |
| `src/map/` | Tilemap, crates (drawn in code: crateart.lua), toucans, the air-raid siren |
| `src/ui/` | HUD strip and the game-over/loadout screen |
| `tools/` | Art generators (Pillow): the helicopter fill mask, the new harpoon gun (`harpoon_art.py`), the new guns and their shots (`weapon_art.py`); `install.sh`, the release scripts `build_release.sh` and `cut_release.sh`, and `make_showcase.sh` (the README's GIF) |

## Credits

The creatures' band plays an arrangement of "Hidden Past" by Kevin MacLeod (incompetech.com), licensed under Creative Commons: By Attribution 4.0 (https://creativecommons.org/licenses/by/4.0/). It was transcribed from the recording, shortened to 24 bars and arranged for the band's eleven parts. The game credits him in the "THE BAND PLAYS" pop-up. Sumer is icumen in and the Agincourt Carol are traditional; the carol follows Aaron Pavao's public-domain edition. The maps' songs (src/music/tunes/) are traditional tunes and classical pieces long in the public domain (Grieg, Saint-Saëns, Waldteufel, Mussorgsky, Wagner, Rimsky-Korsakov, Debussy, Richard Strauss, Zequinha de Abreu, James Lord Pierpont), short arrangements written for the band.
