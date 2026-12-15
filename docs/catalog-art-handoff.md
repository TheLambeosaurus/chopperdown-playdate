# Chopper Down • Playdate art commission

**Scope for an estimate · 14 December 2026 · based on v1.3.0, build 4**

> **Read the [Catalog art audit](catalog-art-audit.md) first.** The producer confirmed that the original 2024 sprites are their own work and that AI designed the 2026 visuals through code. Quote the reduced scope in the audit. Sections 2–6 below describe the full game for technical reference. The **Audit action** column identifies 25 PNGs to retire and 32 to replace under the recommended plan. The code-drawn art in the audit is additional.

Please quote original, human-made 1-bit pixel art for a 400×240 Playdate game. The game has seven environments, five bands, two bosses and eight modes. The goal is to replace anything created with generative AI and resolve every asset of uncertain origin before a Playdate Catalog submission. This document is an internal production brief. Keep it out of the game and store copy.

## How to quote the job

| Milestone | Deliverables | Price separately |
|---|---|---|
| 1 • Paid style test | One Jungle scene with the original player and helicopter, one new musician and one marked pickup at actual size | An extra revision after testing on hardware |
| 2 • Actors and vehicles | Supporting cast, four specialized enemy craft, rescue craft, two bosses and seven rides | Optional damage overlays and alternate silhouettes for the classic helicopter |
| 3 • Items and effects | Seven map equipment families and icons, nine missing pickup designs, moving effects and feedback | Hand animation beyond the reusable masters listed below |
| 4 • Environments | Seven panoramas, **112** ordered terrain tiles, wildlife, hazards and weather | Environmental animation and alternate treatments |
| 5 • Music | **50 unique musicians × four poses = 200 frames**, five interiors, lighting, ropes and notes | Portraits only if the existing scaled poses fail the legibility test |
| 6 • Interface and launch | HUD and menu graphics, launcher, title treatment, four Catalog and four web exports | Optional itch.io adaptations |

The file register contains **126 source PNGs**, including **12 font pages**. Many assets in sections 2–6 exist partly or entirely as drawing code. Repeated poses, flips, rotations, masks, scaled copies, composites and exported cells should be priced once per original design plus any necessary cleanup. Credit the style test toward later milestones.

**Before starting** — Confirm the list of retained classic looks, the rights to the title lettering and any original artist files. Start with blank canvases. Use the running game to understand scale, movement and affordances. Avoid tracing, painting over, editing or generating variations of questionable art. No generative imagery, AI inpainting or AI-generated intermediate designs for this commission. This is a conservative production choice. The source tree alone cannot prove how an image was made.

**Deliver each milestone** — Supply editable layered sources, final PNGs, a small animation preview, author and date, references and permissions for any incorporated third-party material, and a signed statement of the process used. Agree on commercial use, editing, distribution, store promotion and credits in writing. Keep sketches and version history. Record asset ID, author, source link, usage rights, integration commit and approval in the producer's ledger.

## 1 • File and animation conventions

- Target 400×240, black and white, hard pixels, no antialiasing or semitransparent edges. Use clear pixels outside sprites. Dither deliberately. Check light and dark silhouettes, dense foliage, fog and movement on the LCD. Provide a true 1× view.
- Use the exact case and grid in the [file register](#file-register). For `name-table-W-H.png`, W and H are one cell. Read across each row, then down, starting at 1. No gutters, spacing, trimmed cells or altered anchors. Keep icons separate from animation tables.
- For Lua-only art, deliver a labelled folder per group with an agreed ID and sequence. Use `id-table-W-H.png` or individual numbered transparent PNGs plus anchor and frame notes. The developer will connect the files to the game. Do not draw text into variable UI fields.
- The developer owns cropping, packing, mirroring, rotation, tinting, timing, compositing, collision registration, saving, compilation and QA. Supply human-authored masters and verify derived output. Mark which side faces forward and supply a contact sheet for every sequence.

## 2 • People, craft and vehicles

### Player and supporting cast

- [x] **P01 • Player** — `images/player`, 17×30, feet at bottom centre. Cells 1 stand, 2–4 run, 5 jump, 6 crouch. Preserve head clearance, grip and foot line. The same frames cover crawling, swimming, riding, jumping and the ghost. Check both directions. Reuse the verified 2024 sheet.
- [ ] **P02 • Damage** — Optional overlays on the six base poses at five health stages, 30 displayed combinations including the originals. Stages add helmet crack and dirt, second crack and torn clothes, bruising and missing helmet edge, then bandage and further wear. Supply an outline/mask plan for light and dark ground. See `player/player.lua` for outlines, dirt mound, crouch anchor and hit flash. Reuse the drifting 15×15 hit flecks in `player/blood.lua`.
- [ ] **P03 • Paratrooper** — Five 11×18 cells for descent, two walking frames, firing and defeat. Separate 23×14 chute. `enemies/paratrooper.lua`.
- [ ] **P04 • Crew** — 8×7 cockpit pilot in rest, raised-hand and extended-hand poses. Separate 14×14 gunner. Draw the general, cigar and each driver's seat with the occupied vehicle variants. `helicopter/pilot.lua`, `enemies/jeep.lua` and `enemies/generalrides.lua`.

### Aircraft and boats

| ID | Subject | Cell and delivered sequence |
|---|---|---|
| A01–04 | Viper, Hornet, Lifter, Recon | Four separate 136×75 sheets, 12 cells each |
| A05 | Drone | 136×75, 12 cells. Check the small in-game scale |
| A06 | Hind | 136×75, 24 cells. Second set of 12 shows warning lights |
| A07 | Patrol boat | 120×50, 12 cells. Bob and foam in 1–4, hit in 5, repeated sailing poses 6–11, sinking in 12 |
| A08 | Lunar lander | 136×75, 12 cells with animated propulsion, hit, tilt and crash |
| A09 | Rescue craft | 104×62, four rotor poses at each of three tilts (+8°, level, −8°). Check visible passenger and open door |
| A10 | Common attachments | 34×14 turret, six cycling frames and one hit pose. 11×11 glint, warning line and 8×10 falling object |
| A11 | Wreck and breakup | Ground wreck, scorch and sparks. Two 162×60 facing-specific breakup images, each sliced as 9×3 cells of 18×20. Keep the 3-cell debris groups aligned |
| A12 | Classic body | 136×75 × 12 and a matching fill mask if retained. The ground wreck currently uses cell 12 even with the modern look |

For the common left-facing 12-cell layout use four moving poses, one hit, a repeat of the first pose, five tilt steps and one crash. Supply clean masters for scale changes and test at 100%, 60% and 45% where applicable. Keep cockpit, pilot window and attachment alignment consistent. See `helicopter/{heliarts,hindart,boatart,landerart,art,wreck,explosion,patterns,bomb}.lua`, `gun/minigun.lua` and `vehicles/playerheliart.lua`.

### Bosses

Both hulls need four moving frames. Supply separate overlays for intact, warning and broken parts, plus protected, open, glowing and destroyed core states. Member offsets are measured from the left-facing hull's top left. The engine mirrors the entire arrangement. Keep damage and countdown cues distinct in monochrome.

| ID | Hull | Overlays in pixels, given as size @ x,y |
|---|---|---|
| B01 | Twin rotor 200×96 | Turret 24×17 @ 22,70 · front pod 32×17 @ 62,71 · rear pod 32×17 @ 112,71 · core 18×20 @ 94,70 |
| B02 | Battleship 232×98, waterline y=62 | Tubes 26×14 @ 14,64 · sonar 24×14 @ 52,84 · screws 32×22 @ 194,66 · core 24×14 @ 112,84 |
| B03 | Shared signals | 360×14 status strip, conductor reused from the current band, shield/lock, part health and broken symbols, three countdown pips, 28×12 part badge, dent and 8×10 ice diamond |
| B04 | Moving effects | 18×9 two-frame exhaust animation, 9×11 depth charge, underwater trail, surface spray, glow, smoke and breakup |

See `enemies/boss.lua` and `enemies/battleship.lua`. Reuse matching parts and shared effects.

### Seven rides

Each model has two moving poses with the general present and the same two poses vacant. **28 displayed cells** before mirroring. Separate driver layers are fine. Preserve the ground line, rider seat and companion attachment points. Include movement of wheels, tracks, fan, rotor or propulsion as appropriate.

| ID | Map | Model | Cell |
|---|---|---|---|
| V01 | Jungle | Jeep | 48×30 |
| V02 | Snowfield | Bv206 | 78×34 |
| V03 | Coral Reef | NR-1 | 88×32 |
| V04 | Ember Crags | Half-track | 80×36 |
| V05 | Bayou | Airboat | 80×40 |
| V06 | Cloud Isles | Gyrocopter | 76×40 |
| V07 | Moon | Moon buggy | 78×36 |

- [ ] **V08** — Shared exhaust, underwater bubbles, 17×7 underwater projectile and 22×22 flame puff. Include fuel, boarding and hotwire indicators under UI. See `enemies/{jeep,generalrides}.lua` and `vehicles/{ridejeep,hotwire}.lua`.
- [ ] **V09** — Siren pickup and wind-up post (24×44), call-in plane (150×40 body, 1 px rim), smaller wingman at 60%, and 6×11 falling object. Cover the alternate case and parachute if retained. `map/siren.lua`.


## 3 • Equipment, pickups and moving effects

### Equipment sheets and icons

Every family needs a separate HUD icon and 14 sheet cells. Cells 1–7 are the first sequence (ready, five action frames, spent), 8–14 the flipped sequence. Match the current vertical flip and pivot when rotating. Maintain consistent positioning across animation cells. The first seven families below use `images/guns/*-new`, the eighth uses `harpoongun`, and the remaining seven live in `baked/`. Dimensions are in the file register. Preview the icon against a black strip at 1×.

| ID | Family / file stem | Additional visual masters |
|---|---|---|
| G01 | Starter · `machinegun` | Short tracer. Shared with both player vehicles |
| G02 | Dual · `uzi` | Paired silhouettes and alternating streaks |
| G03 | `shotgun` | Small pellet streak and grouping mark |
| G04 | `grenadelauncher` | 17×17 tumbling object, 16 angles unlit then 16 lit |
| G05 | `bazooka` | 33×33 rocket, 72 headings × three exhaust phases, phase varies fastest |
| G06 | `railgun` | Flash, line, coil, arcs, pierce and fading trace |
| G07 | `abombgun` | 27×27 object, 72 headings × two light states, state varies fastest |
| G08 | `harpoongun` | 20×9 harpoon, sagging and taut rope, knots, twists and tension meter |
| G09 | `BOOMERANG` | Painted spinning object (eight rotations) and 16×10 outward/return arrows |
| G10 | `FROST` | Ice ball and 40×22 chilled indicator with depleting snowflakes |
| G11 | `TORPEDO` | Underwater object (24 headings), bubbles and two 22×22 wake rings, ordinary and floe |
| G12 | `FLAMER` | Animated expanding flame stream, hot ring and dissipating edge |
| G13 | `MORTAR` | Jug (eight rotations), shatter and 54×16 burning puddle, loop and fade |
| G14 | `STORM` | Main and branching lightning segments, spark nodes and fade |
| G15 | `TRACTOR` | Moving beam, bands, endpoint and landing shadow |

- [ ] **G16 • Common effects** — Player and enemy shot shapes (classic, outlined, enlarged, round and square), three streak lengths, dark/light rims, 32 derived orientations, and `puff-new` with eight exhaust and three spark cells. Keep small threats distinct from harmless particles.
- [ ] **G17 • Impacts** — 13×13 contact puff, six states. Three blast sheets with 24 cells each at 60×60, 108×108 and 156×156. Supply burst, ring, sparks, rise and smoke layers. Test reduced flashing, where playback can begin at cell 4.
- [ ] **G18 • Environment and rhythm effects** — Rising dithered smoke at multiple radii, dust, embers, skid, 36×30 splash, bubbles at three sizes, dotted aim line, star, split star, dash, ring and double ring. Supply key states and masks for scaling, fading and reduced effects.

The artist supplies the shapes and motion designs. Engineering can transform human-authored masters into rotations and repeated cells. Do not bill the 216 rocket cells as 216 independent designs. Review `gun/gunart.lua`, `gun_ammo_types.lua`, `ammo/*.lua`, `weapons/mapweapons.lua`, `effects.lua` and `native/stream.c`. Confirm which assets are drawn directly even after a sheet is replaced.

### Pickup kit

- [ ] **C01** — Three 30×30 case bodies, each paired with a different 93×129 canopy. Provide wood with striped canopy, handled power-up with plain canopy and double-rimmed rare case with stars. Keep a clear silhouette edge. Place the landed box at **(33,99)** inside the chute image. Supply separate canopy, cords, case and item layers.
- [ ] **C02** — Seven ordinary equipment symbols for G02–G08. G01 is the default starter. It has no regular drop.
- [ ] **C03** — Six utility symbols for health, invincibility, infinite ammunition, triple damage, time slow and siren. Include a generic unknown-item fallback.
- [ ] **C04** — Seven rare equipment symbols for G09–G15. Check the rare pickup flag, star corners and air-catch note.
- [ ] **C05** — Test the **20 collectible items** assembled as both falling and landed images. Icons are composed inside a 22×22 field. Reuse the case kit for the 40 combinations. Review `map/crateart.lua`, `map/crate.lua`, `map/siren.lua` and `duets.lua`. Existing classic PNGs are an additional path.

## 4 • Seven worlds

### Scenery and moving layers

Deliver seven opaque **640×240** panoramas plus separate foreground and animated components. Each panorama scrolls behind a 400×240 window. Preserve the cave mouth floor at **(320,150)** and the rope peaks from `map/background.lua`. Test the seam where the background repeats, all levels of cave occupancy, terrain edges and white sky contrast.

**Landmarks** — Preserve the Jungle bridge and waterfall, Reef shipwreck and Moon skyline. The mountain around the band cave repeats across all seven worlds. Vary its silhouette and material while keeping the opening easy to find. Start by testing a quieter cliff behind the Jungle palms and a cleaner boundary between safe footing and lava in Ember Crags.

| ID | Panorama | Separate sprites or animated layers |
|---|---|---|
| M01 | Jungle, tree line, ridges, cliff, cave | Palm crowns/trunks at seven distinct height and lean combinations, 20×86 distant waterfall ×4, 26×136 near cascade ×4, pool and river ripple cycles ×8, fin 9×8, jumping shark 28×13, toucan |
| M02 | Snowfield, mountain ranges, pine layers, cave | 46×12 snowdrift, scatter and slide particles, falling snow |
| M03 | Reef, light shafts, underwater rocks, sea mount, surface | Swimming shark 64×26, vent bubbles, surface and underwater overlays. Preserve the waterline across the cave |
| M04 | Ember Crags, volcano, smoke, crags, castle, bones | Lava sparks, vent opening 20×6, warning puffs and steam column, raven 16×12 perched + two flap states, salamander 16×6 ×2, ash |
| M05 | Bayou, cypress, stilt shack, lean-to, cave | Murky water panels, lily pad 24×6, gas swell and burst 22×22, gator 44×12 ×2, heron 26×30 ×3, dragonfly 12×7 ×2, frog 12×9 ×2, fog |
| M06 | Cloud Isles, distant islands, clouds, whale, kite | Platforms 50, 56 and 60 px wide ×16 high, rescue puff (reuse smoke), left/right wind streaks, 40×34 windsock, V formation using 14×8 goose ×2 |
| M07 | Moon, stars, Earth, ridges and craters | Rabbit 16×14 ×2, rover 26×18 ×2, cow 24×14, dish and spoon 34×16 ×2, low-gravity dust and landing cue |

- [x] **M08 • Toucan** — Reuse the original 64×47 ×24 PNG. Flight 1–4, perch 5–6, squawk 7–9, perch 10–12, look up 13–18 and down 19–24. The developer needs to switch off the current `map/toucanart.lua` design.
- [ ] **M09 • Overlays** — Rain, snow, ash, fog with player cutout, wind, water ripples and splash. Provide small repeatable patterns, edge masks and animation keys. Preserve visibility of targets and timing marks. See `sky.lua` and `map/{background,map,river,snowdrift,reef,embers,bayou,cloudisles,moonbase}.lua`.

### Terrain sheets

One **20×20** cell per ID in the following order. Export each map separately. ID 0 is empty. Align ledges, slopes, bridge sections, tree halves and multi-cell props. Keep breakable decorations independent of solid terrain. Source order is in `levels/<map>.lua`. The old `background_tiles` sheet does not contain these sets.

- [ ] **jungle · 33 tiles** — 1 moss, 2 moss l, 3 moss r, 4 moss lr, 5 earth, 6 earth stone, 7 earth l, 8 earth r, 9 earth under, 10 stone top, 11 stone, 12 stone glyph, 13 deck, 14 rail, 15 log, 16 sandbags, 17 planks, 18 strut, 19 fern, 20 grass, 21 bush, 22 flower, 23 mushrooms, 24 rock, 25 monstera top, 26 monstera, 27 banana top, 28 banana, 29 pillar top, 30 pillar, 31 vines, 32 flag, 33 earth root.
- [ ] **snow · 11 tiles** — 1 snow, 2 earth, 3 ice, 4 log, 5 pine top, 6 pine mid, 7 pine trunk, 8 snowman body, 9 snowman head, 10 rock, 11 icicles.
- [ ] **reef · 18 tiles** — 1 sand top, 2 sand, 3 rock top, 4 rock, 5 bow, 6 hull, 7 porthole, 8 stern, 9 deck, 10 rail, 11 mast, 12 mast top, 13 coral, 14 brain, 15 kelp, 16 kelp top, 17 anemone, 18 chest.
- [ ] **embers · 13 tiles** — 1 crust, 2 basalt, 3 lava, 4 stone, 5 plank, 6 tree top, 7 tree trunk, 8 stump, 9 bramble, 10 lily, 11 hut, 12 sign, 13 bones.
- [ ] **swamp · 15 tiles** — 1 mud, 2 mudfill, 3 silt, 4 plank, 5 stilt, 6 trunk, 7 crown, 8 moss, 9 cattail, 10 flytrap, 11 mushroom, 12 shack, 13 roof, 14 sign, 15 boot.
- [ ] **sky · 9 tiles** — 1 turf, 2 rock, 3 under, 4 chain, 5 stalk, 6 leaf, 7 boot, 8 puff, 9 kite.
- [ ] **moon · 13 tiles** — 1 dust, 2 bedrock, 3 rim, 4 print, 5 hull, 6 hull top, 7 dome l, 8 dome r, 9 antenna, 10 flag, 11 crystal, 12 rock, 13 golf.

**Map art direction** — Keep the existing layouts, bridge spans and movement routes. Use open space behind the player and the likely flight paths. Reserve the strongest contrast and darkest continuous contours for actors, threats and collectible cases. Let distant scenery use larger, quieter dither blocks. Check that ice reads differently from packed snow, the Reef surface stays visible, vent warnings survive ash, a lily pad separates from fog, pass-through clouds differ from solid islands and Moon landing marks stand apart from craters. Review each with the full band visible, sound muted and effects reduced.

## 5 • Musicians and cave artwork

Deliver **50** character sheets. Each faces right with feet at the bottom. Poses 1 and 2 are alternating walking steps. Poses 3 and 4 are the playing cycle with the instrument and body in motion. The game reuses poses when climbing, responding, conducting, displaying a postcard or showing a portrait. The five reuse rows avoid paying twice for the same character. The Legends also appear in Snowfield and Reef.

| Band and slot | Asset ID | Visible instrument or prop | Cell | New poses |
|---|---|---|---:|---:|
| Legends 1 | `bigfoot` | pan flute | 28×32 | 4 |
| Legends 2 | `dragon` | bagpipe | 28×32 | 4 |
| Legends 3 | `minotaur` | tabor | 28×32 | 4 |
| Legends 4 | `goblin` | hurdy-gurdy | 28×32 | 4 |
| Legends 5 | `unicorn` | lute | 28×32 | 4 |
| Legends 6 | `troll` | crumhorn | 28×32 | 4 |
| Legends 7 | `centaur` | harp | 34×32 | 4 |
| Legends 8 | `cyclops` | tambourine | 28×32 | 4 |
| Legends 9 | `griffin` | shawm | 28×32 | 4 |
| Legends 10 | `mermaid` | psaltery | 28×32 | 4 |
| Legends 11 | `phoenix` | recorder | 28×32 | 4 |
| Dragon 1 | `elderdragon` | pan flute | 28×32 | 4 |
| Dragon 2 | `dragon` | bagpipe | 28×32 | reuse |
| Dragon 3 | `stubbydragon` | tabor | 28×32 | 4 |
| Dragon 4 | `fatdragon` | hurdy-gurdy | 34×32 | 4 |
| Dragon 5 | `skinnydragon` | lute | 28×32 | 4 |
| Dragon 6 | `twoheaddragon` | two crumhorns | 32×32 | 4 |
| Dragon 7 | `talldragon` | harp | 28×44 | 4 |
| Dragon 8 | `wyvern` | tambourine | 28×32 | 4 |
| Dragon 9 | `noodledragon` | shawm | 38×32 | 4 |
| Dragon 10 | `seaserpent` | psaltery | 28×32 | 4 |
| Dragon 11 | `babydragon` | recorder | 28×32 | 4 |
| Swamp 1 | `bullfrog` | jug | 30×32 | 4 |
| Swamp 2 | `alligator` | accordion | 32×32 | 4 |
| Swamp 3 | `swampmonster` | bass drum | 32×32 | 4 |
| Swamp 4 | `goblin` | hurdy-gurdy | 28×32 | reuse |
| Swamp 5 | `possum` | banjo | 28×32 | 4 |
| Swamp 6 | `troll` | crumhorn | 28×32 | reuse |
| Swamp 7 | `turtle` | washtub bass | 30×32 | 4 |
| Swamp 8 | `crawdad` | washboard | 28×32 | 4 |
| Swamp 9 | `mosquito` | kazoo | 28×32 | 4 |
| Swamp 10 | `treefrog` | fiddle | 28×32 | 4 |
| Swamp 11 | `wisp` | tin whistle | 28×32 | 4 |
| Sky 1 | `windspirit` | pan flute | 28×32 | 4 |
| Sky 2 | `cloudsheep` | bagpipe | 28×32 | 4 |
| Sky 3 | `thunderbird` | tabor | 28×32 | 4 |
| Sky 4 | `owl` | hurdy-gurdy | 28×32 | 4 |
| Sky 5 | `harpy` | lute | 28×32 | 4 |
| Sky 6 | `roc` | crumhorn | 34×34 | 4 |
| Sky 7 | `pegasus` | harp | 34×32 | 4 |
| Sky 8 | `bat` | tambourine | 28×32 | 4 |
| Sky 9 | `griffin` | shawm | 28×32 | reuse |
| Sky 10 | `hummingbird` | psaltery | 28×32 | 4 |
| Sky 11 | `phoenix` | recorder | 28×32 | reuse |
| Moon 1 | `tallalien` | theremin | 28×32 | 4 |
| Moon 2 | `greentwins` | shared space bagpipe | 26×32 | 4 |
| Moon 3 | `moonrabbit` | mortar and pestle | 28×32 | 4 |
| Moon 4 | `robot` | music box | 28×32 | 4 |
| Moon 5 | `astronaut` | ukulele | 28×32 | 4 |
| Moon 6 | `blobalien` | tuba | 32×32 | 4 |
| Moon 7 | `threeeyes` | laser harp | 28×32 | 4 |
| Moon 8 | `mooncow` | cowbell | 34×32 | 4 |
| Moon 9 | `keytaralien` | keytar | 28×32 | 4 |
| Moon 10 | `crystalcrab` | crystal chimes | 28×32 | 4 |
| Moon 11 | `moonmoth` | flute | 28×32 | 4 |

### Cave and performance kit

- [ ] **K01** — 216×104 cutaway with the mouth floor at (104,94) within the image. Supply dark and lit layers, masks that match each panorama, ledges for eleven feet positions and the Reef waterline. Test partial and full lineups. The developer assembles combinations.
- [ ] **K02** — Legends interior and campfire, dragon nest, eggs, treasure, scorch and knight relics, swamp roots, chair, fishing net, jugs and skull, sky nests, feathers, roots and clouds, lunar cheese, footprints, flag and satellite dish stage.
- [ ] **K03** — Four distinct lighting designs with two flicker poses each at 56×48. Campfire shared by Legends and Dragons, firefly jars, star lantern and geodes.
- [ ] **K04** — 9×11 rising note, highlighted response note, fixed and swinging rope, grapple, hook, knot and hand grips. Provide separate components. Check climbing and sliding silhouettes at the two peaks.

See `map/{bands,band,creatures,dragonband,swampband,skyband,moonband}.lua` and `music/song.lua`. The instrument column above describes what the character holds. The sound assigned to a slot can differ.

## 6 • Interface, launcher and store

### UI and gameplay marks

Quote the custom symbols, graphic elements and layout work. Engineering can still draw simple rectangles, place text, animate meters and reuse approved icons. No separate painting is needed for each score, song, timer, postcard or mode.

| ID | Canvas or group | States to cover |
|---|---|---|
| U01 | Bottom HUD 400×16 | 9×8 heart, health, wave and five marks, perk timer and dots, two gear icons, ammo, reload and heat, jam, wing, combo, score, chain, duet, side, three beats, sparks, hollow queued pip, pinned link, recall, quick pickup countdown |
| U02 | Instructions | 320×18 prompt, 22×22 musician response, 310×74 selection tray with active, pinned, empty, ammo and partner states, 400×56 wave banner, popup backing, lettering and outlined symbols |
| U03 | Guidance marks | Ice arrow 15×15, dash 29×13, crossing diamond 17×17, range stripe 40×6, swing arc 104×34, player halo 34×42, boarding beacon 19×19, rare flag 26×18, danger arrow 26×22 |
| U04 | Targeting and movement | Drop shadow 44×8, crater 51×15, ready brackets 34×12, notch 12×6, lock 24×18, wind 21×11, landing shadow 21×6, world meters with blinking states and 44×6 fill |
| U05 | Duets and practice | Filled and hollow 16×16 note, 90×54 spring pad and launch marks, tether, pendulum and bounce cues, ghost, timing dots, arrows, outcome, retry and stamp states |
| U06 | Results and pause | 400×240 layout, stripes, tabs, cursors, pause instructions, button/crank indicators, mode confirmation, results, local scores, splits, initials, rematch, awards, loadout, unlocks, jukebox, postcards, favorites, replacement warning and match history |
| U07 | Additional modes | Normal and Daily signs, Practice, Soundcheck, Daily Set and coda, Album, Remix and Encore. Title, selection, count-in, progress and result views. Include 400×23 timing strip, beat cursor, recording and playback shapes, handoff and score states |
| U08 | Typography and development screens | Review the 12 Roobert sheets and metrics with the producer. Keep licensed originals where allowed. Debug tabs, graphs and hitbox overlays stay outside the art quote if excluded from Catalog |

UI sources include `ui/{hud,guidance,gameover,debugpanel}.lua`, `effects.lua`, `duets.lua`, `practice.lua`, `live.lua`, `stage.lua`, `encore.lua`, `soundcheck.lua` and `main.lua`. Include all decorative text treatments, button symbols, icons and layout components. A human writer supplies final player-facing text.

### Identity and promotional art

| ID | Destination | Deliverable |
|---|---|---|
| L01 | Launcher and loading | Title lettering, 350×155 `card.png`, 32×32 `icon.png`, progress bar treatment. Verify at the launcher and loading screen |
| L02 | Catalog app | Four opaque 1-bit PNGs. Billboard 380×180, wide 380×90, small 185×90, header 400×208 |
| L03 | Website | PNG feature 1600×960, wide 1600×480, small 800×480, title wordmark 1200×400. Alpha permitted |
| L04 | Gameplay captures | Developer recaptures after integration. At least one static and one animated 400×240 black-and-white capture, ideally four total. Keep the GIF under ten seconds if possible |
| L05 | Optional | itch.io cover 630×500, banner 960×288, doubled gameplay media. Refresh README screenshots, showcase GIF and old public graphics if reusing them |

See [Panic's asset specifications](https://help.play.date/developer/publishing-in-catalog/) and `docs/media/store/`. Existing store layouts and export scripting were AI-assisted according to the [artwork notes](media/store/README.md). Create fresh compositions from the approved artwork and lettering. Keep archival media out of the submission.

## File register

Every PNG checked into `src/` at the baseline is listed once below. Dimensions come from PNG headers and the image-table filenames. **Cells count export slots**, including repeats and blank slots. The list also includes every font page, each paired with a same-stem `.fnt` descriptor before the `-table-` suffix.

**Scope** identifies the current use. **Audit action** gives the proposed disposition. All rows below were matched to the local compiled patch. Only the artist's work on **Replace** rows and the [code-drawn designs](catalog-art-audit.md#art-outside-the-pngs) belongs in the base quote.

- **Reuse** — Human original or repacked original frames. Use directly where appropriate.
- **Spare** — Legacy artwork without an identified live reference. Exclude from the quote. Check before pruning.
- **Mask** — Mechanical fill of the classic helicopter. See the audit for the comparison.
- **SDK** — Verify font source and applicable rights. No custom lettering commission for these pages.
- **Retire** — Remove affected output and dependencies after switching to human assets.
- **Replace** — New human design or omit the feature. An exported sheet and its source drawing count as one job.

### `src/assets/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `card.png` | 350×155 | 1×1 | 1 | Brand | Replace |
| `icon.png` | 32×32 | 1×1 | 1 | Brand | Replace |

### `src/images/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `background_tiles-table-20-20.png` | 20×20 | 5×5 | 25 | Check | Spare |
| `blood-table-7-7.png` | 7×7 | 3×1 | 3 | Check | Spare |
| `helicopter-explosion-left-table-18-20.png` | 18×20 | 9×3 | 27 | Debris | Reuse |
| `helicopter-explosion-right-table-18-20.png` | 18×20 | 9×3 | 27 | Debris | Reuse |
| `helicopter-fill-table-136-75.png` | 136×75 | 6×2 | 12 | Classic | Mask |
| `helicopter-table-136-75.png` | 136×75 | 6×2 | 12 | Classic + wreck | Reuse |
| `player-table-17-30.png` | 17×30 | 6×1 | 6 | Player | Reuse |

### `src/images/map/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `abomcrate.png` | 30×30 | 1×1 | 1 | Check | Spare |
| `crate.png` | 29×30 | 1×1 | 1 | Check | Spare |
| `skeleton-table-74-62.png` | 74×62 | 8×1 | 8 | Check | Spare |
| `toucan-table-64-47.png` | 64×47 | 6×4 | 24 | Classic | Reuse |

### `src/images/guns/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `abomb-new-table-27-27.png` | 27×27 | 12×12 | 144 | Gear | Retire |
| `abomb-table-36-20.png` | 36×20 | 6×1 | 6 | Classic | Reuse |
| `abombgun-new-table-77-31.png` | 77×31 | 14×1 | 14 | Gear | Retire |
| `abombgun-new.png` | 39×15 | 1×1 | 1 | Gear | Retire |
| `abombgun-table-65-35.png` | 65×35 | 14×1 | 14 | Classic | Reuse |
| `abombgun.png` | 31×15 | 1×1 | 1 | Classic | Reuse |
| `bazooka-new-table-73-23.png` | 73×23 | 14×1 | 14 | Gear | Retire |
| `bazooka-new.png` | 47×12 | 1×1 | 1 | Gear | Retire |
| `bazooka-table-65-35.png` | 65×35 | 14×1 | 14 | Classic | Reuse |
| `bazooka.png` | 47×12 | 1×1 | 1 | Classic | Reuse |
| `grenade-new-table-17-17.png` | 17×17 | 16×2 | 32 | Gear | Retire |
| `grenade-table-30-20.png` | 30×20 | 6×1 | 6 | Classic | Reuse |
| `grenadelauncher-new-table-44-15.png` | 44×15 | 14×1 | 14 | Gear | Retire |
| `grenadelauncher-new.png` | 32×11 | 1×1 | 1 | Gear | Retire |
| `grenadelauncher-table-38-30.png` | 38×30 | 14×1 | 14 | Classic | Reuse |
| `grenadelauncher.png` | 28×9 | 1×1 | 1 | Classic | Reuse |
| `harpoon.png` | 20×9 | 1×1 | 1 | Gear | Retire |
| `harpoongun-table-59-17.png` | 59×17 | 14×1 | 14 | Gear | Retire |
| `harpoongun.png` | 45×12 | 1×1 | 1 | Gear | Retire |
| `invisibleProjectile-table-4-4.png` | 4×4 | 1×1 | 1 | Check | Spare |
| `machinegun-new-table-36-17.png` | 36×17 | 14×1 | 14 | Gear | Retire |
| `machinegun-new.png` | 24×11 | 1×1 | 1 | Gear | Retire |
| `machinegun-table-24-13.png` | 24×13 | 14×1 | 14 | Classic | Reuse |
| `machinegun.png` | 21×10 | 1×1 | 1 | Classic | Reuse |
| `minigun-table-60-40.png` | 60×40 | 14×1 | 14 | Classic | Reuse |
| `puff-new-table-16-16.png` | 16×16 | 11×1 | 11 | Gear | Retire |
| `rail-table-400-10.png` | 400×10 | 2×1 | 2 | Check | Spare |
| `railgun-new-table-53-19.png` | 53×19 | 14×1 | 14 | Gear | Retire |
| `railgun-new.png` | 41×14 | 1×1 | 1 | Gear | Retire |
| `railgun-table-46-20.png` | 46×20 | 14×1 | 14 | Classic | Reuse |
| `railgun.png` | 42×15 | 1×1 | 1 | Classic | Reuse |
| `rocket-new-table-33-33.png` | 33×33 | 12×18 | 216 | Gear | Retire |
| `rocket-table-30-20.png` | 30×20 | 6×1 | 6 | Classic | Reuse |
| `shotgun-new-table-46-19.png` | 46×19 | 14×1 | 14 | Gear | Retire |
| `shotgun-new.png` | 32×8 | 1×1 | 1 | Gear | Retire |
| `shotgun-table-32-13.png` | 32×13 | 14×1 | 14 | Classic | Reuse |
| `shotgun.png` | 27×9 | 1×1 | 1 | Classic | Reuse |
| `spear.png` | 8×9 | 1×1 | 1 | Classic | Reuse |
| `speargun-table-59-12.png` | 59×12 | 14×1 | 14 | Classic | Reuse |
| `speargun.png` | 53×11 | 1×1 | 1 | Classic | Reuse |
| `uzi-new-table-25-21.png` | 25×21 | 14×1 | 14 | Gear | Retire |
| `uzi-new.png` | 16×14 | 1×1 | 1 | Gear | Retire |
| `uzi-table-19-16.png` | 19×16 | 14×1 | 14 | Classic | Reuse |
| `uzi.png` | 15×13 | 1×1 | 1 | Classic | Reuse |

### `src/images/crates/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `3xdamagecrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `abombcrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `bazookacrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `grenadecrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `healthcrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `infiniteammocrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `parachute3xDamage.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteABomb.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteBazooka.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteGrenade.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteHealth.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteInfiniteAmmo.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteInvisible.png` | 93×129 | 1×1 | 1 | Check | Spare |
| `parachuteRail.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteShield.png` | 93×129 | 1×1 | 1 | Classic | Replace |
| `parachuteShotgun.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteSlow.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteSpear.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `parachuteUzi.png` | 93×129 | 1×1 | 1 | Classic | Reuse |
| `railcrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `shieldcrate.png` | 30×30 | 1×1 | 1 | Classic | Replace |
| `shotguncrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `slowcrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `spearcrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |
| `uzicrate.png` | 30×30 | 1×1 | 1 | Classic | Reuse |

### `src/baked/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `BOOMERANG-icon.png` | 40×15 | 1×1 | 1 | Sheet | Replace |
| `BOOMERANG-table-45-19.png` | 45×19 | 7×2 | 14 | Sheet | Replace |
| `FLAMER-icon.png` | 41×13 | 1×1 | 1 | Sheet | Replace |
| `FLAMER-table-56-17.png` | 56×17 | 7×2 | 14 | Sheet | Replace |
| `FROST-icon.png` | 33×15 | 1×1 | 1 | Sheet | Replace |
| `FROST-table-56-19.png` | 56×19 | 7×2 | 14 | Sheet | Replace |
| `MORTAR-icon.png` | 36×15 | 1×1 | 1 | Sheet | Replace |
| `MORTAR-table-45-19.png` | 45×19 | 7×2 | 14 | Sheet | Replace |
| `STORM-icon.png` | 41×11 | 1×1 | 1 | Sheet | Replace |
| `STORM-table-53-17.png` | 53×17 | 7×2 | 14 | Sheet | Replace |
| `TORPEDO-icon.png` | 37×15 | 1×1 | 1 | Sheet | Replace |
| `TORPEDO-table-48-17.png` | 48×17 | 7×2 | 14 | Sheet | Replace |
| `TRACTOR-icon.png` | 35×15 | 1×1 | 1 | Sheet | Replace |
| `TRACTOR-table-45-17.png` | 45×17 | 7×2 | 14 | Sheet | Replace |
| `blast10-table-60-60.png` | 60×60 | 6×4 | 24 | Sheet | Replace |
| `blast18-table-108-108.png` | 108×108 | 6×4 | 24 | Sheet | Replace |
| `blast26-table-156-156.png` | 156×156 | 6×4 | 24 | Sheet | Replace |
| `boat-table-120-50.png` | 120×50 | 6×2 | 12 | Sheet | Replace |
| `drone-table-136-75.png` | 136×75 | 6×2 | 12 | Sheet | Replace |
| `hind-table-136-75.png` | 136×75 | 6×4 | 24 | Sheet | Replace |
| `hornet-table-136-75.png` | 136×75 | 6×2 | 12 | Sheet | Retire |
| `lander-table-136-75.png` | 136×75 | 6×2 | 12 | Sheet | Replace |
| `lifter-table-136-75.png` | 136×75 | 6×2 | 12 | Sheet | Retire |
| `recon-table-136-75.png` | 136×75 | 6×2 | 12 | Sheet | Retire |
| `viper-table-136-75.png` | 136×75 | 6×2 | 12 | Sheet | Retire |

### `src/scenery/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `embers.png` | 640×240 | 1×1 | 1 | Map | Replace |
| `jungle.png` | 640×240 | 1×1 | 1 | Map | Replace |
| `moon.png` | 640×240 | 1×1 | 1 | Map | Replace |
| `reef.png` | 640×240 | 1×1 | 1 | Map | Replace |
| `sky.png` | 640×240 | 1×1 | 1 | Map | Replace |
| `snow.png` | 640×240 | 1×1 | 1 | Map | Replace |
| `swamp.png` | 640×240 | 1×1 | 1 | Map | Replace |

### `src/fonts/`

| File | Cell (px) | Columns × rows | Cells | Scope | Audit action |
|---|---:|---:|---:|---|---|
| `Roobert-10-Bold-Halved-table-12-14.png` | 12×14 | 16×7 | 112 | License | SDK |
| `Roobert-10-Bold-table-12-14.png` | 12×14 | 16×22 | 352 | License | SDK |
| `Roobert-11-Bold-table-22-22.png` | 22×22 | 19×18 | 342 | License | SDK |
| `Roobert-11-Medium-Halved-table-22-22.png` | 22×22 | 11×10 | 110 | License | SDK |
| `Roobert-11-Medium-Numerals-table-22-22.png` | 22×22 | 11×2 | 22 | License | SDK |
| `Roobert-11-Medium-table-22-22.png` | 22×22 | 11×11 | 121 | License | SDK |
| `Roobert-11-Mono-Condensed-table-8-16.png` | 8×16 | 16×6 | 96 | License | SDK |
| `Roobert-20-Medium-table-32-32.png` | 32×32 | 11×10 | 110 | License | SDK |
| `Roobert-24-Medium-Halved-table-36-36.png` | 36×36 | 16×8 | 128 | License | SDK |
| `Roobert-24-Medium-Numerals-table-36-36.png` | 36×36 | 11×1 | 11 | License | SDK |
| `Roobert-24-Medium-table-36-36.png` | 36×36 | 16×8 | 128 | License | SDK |
| `Roobert-9-Mono-Condensed-table-8-14.png` | 8×14 | 16×6 | 96 | License | SDK |

## Producer and developer sign-off

**Sprite replacement alone cannot establish Catalog eligibility.** [Panic's AI disclosure policy](https://help.play.date/catalog-developer/ai-disclosure/) was checked on 14 December 2026. It excludes generative AI for art, audio, music, text and dialogue, including AI-based generation during play. Panic currently permits AI-assisted programming with disclosure. A drawing implemented as Lua commands still needs a provenance decision about the visual design. A deterministic transform of a human master and a generated illustration are different production processes. Ask Panic about uncertain cases before commissioning or submitting. Recheck the policy when submitting.

| Status | Owner | Completion evidence |
|---|---|---|
| Open | Producer | Resolve every row as documented human work, human replacement or removed. Track source, rights and author. Ask Panic about assisted art code, layouts or other borderline work. Record the response |
| Open | Artist | Deliver signed-off sources, PNGs and process history. Confirm all outsourced work and stock material separately |
| Open | Programmer | Replace **both** asset and code paths. Check saved classic settings, standby art, warm-up, debug exports and launch copy. Remove obsolete graphics from the staged source. Build from a clean checkout and inspect the actual PDX |
| Open | Composer / sound designer | Review the 24 arrangements, short replies, featured voices, interactive cues, synth patches and sound effects. Record human authorship of each arrangement even where the underlying tune is traditional. Clear rights to the precise versions used |
| Open | Writer | Review or rewrite the description, prompts, tutorials, equipment and mode names, dialogue, popups, move descriptions, awards, credits, pause and results screens, and listing. Use original human copy. Do not paste this AI-assisted planning document into shipping content |
| Open | QA | Inspect every screen at 1×. Test both orientations, moving sprites, old saves, fresh starts, full-band boss fights, reduced effects, paused screens, hardware speaker and crank. Recheck startup time, memory and frame times after artwork integration |
| Open | Producer | Complete Panic's generative AI questionnaire accurately, including previous development and AI-assisted programming, and submit only the reviewed build and refreshed media. Panic decides acceptance |

**Regeneration risks** — `tools/bake_sprites.sh`, `tools/weapon_art.py`, `tools/harpoon_art.py`, `tools/heli_fill_mask.py` and `tools/store_art.sh` can reproduce old art or depend on old inputs. Replace sources or retire those paths before rebuilding. Inspect `src/baked/`, `src/scenery/` and inline drawing functions independently. Verify that settings and runtime fallbacks cannot reintroduce unapproved visuals.

**Audio inventory** — Start with `src/music/{hiddenpast,sumer,agincourt}.lua` and the 21 imports in `src/music/tunes/all.lua`. Review `src/music/{song,music,tunes}.lua`, `src/sfx.lua` and the rendered mixes from `tools/{band_score.lua,band_mix.c,bake_music.sh}`. Check the Kevin MacLeod credit, adaptation note and license for *Hidden Past* in the [project credits](../README.md#credits). Keep the required acknowledgments with distributed copies. Verify the particular source for each traditional or classical arrangement. Replace or remove anything whose provenance cannot be established.

### Acceptance ledger template

Copy a row for each master or group with common authorship. Link every derived output to its master and record separate judgments for alternate versions.

| ID / file | Artist and date | Source and process records | Rights / credit | Decision | Integrated build | Verified by |
|---|---|---|---|---|---|---|
| P01 | Developer, 2024 | `9c7a555` and developer confirmation | Developer original | Reuse | v1.3.0 base poses | File comparison complete |
| … | | | | | | |
