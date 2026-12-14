# Changelog

## v1.3.0 (2026-12-14)

Turn highlights from your last run into a playable **Encore**. Follow the band's beat, save a favorite take for each map, or pass the Playdate to a friend and compete on the same recording.

- Open **Mode** in the system menu for Practice, Soundcheck, Daily Set, Album, Remix and Encore. Try three combos in 45 seconds in Soundcheck, or start Remix at the wave 15 boss.
- Tap ↑ to swap gear or hold it to browse. Pin a combo partner with Ⓑ. After a run, check your local rank and the points you need to move up.
- Look for the Viper on the new launcher card. The [artwork collection](https://github.com/t1miller/chopperdown-playdate/tree/v1.3.0/docs/media/store) includes gameplay screenshots and looping demos.
- Fixed a startup timeout by loading precomputed sprites in batches. Optimized terrain, effects and vehicle fire. The full band now streams its backing tracks while featured lines and interactive cues play live.

**Known performance limits.** The game targets 30 FPS. On a scripted Playdate run, the boss averaged 25.7 FPS and the jeep encounter averaged 23.1 FPS. Map and mode changes can still pause briefly.

Changes from #9 and #10.

## v1.2.0 (2026-12-07)

The first release from GitHub: everything since version 1.1.

- **Seven maps**, changing every 2 waves: the jungle, a snowfield, a coral reef, the dragons' Ember Crags, the Bayou, Cloud Isles and the moon, each with its own ground, hazards, wildlife and weather.
- **Tougher waves:** gunships and fast scouts with attack patterns that unlock wave by wave (hovering, strafing, bombing, sniping), paratroopers, and from wave 4 the **Hind**, a rocket gunship that fires salvos of three. Patrol boats on the reef, lunar landers on the moon.
- **Bosses** every 5 waves: a twin-rotor heavy gunship, or on the reef a battleship, with weak points to wreck before you can hit the core.
- **The general's ride** on every map (jeep, Bv206, sub, half-track, airboat, gyrocopter, moon buggy). Jump it, shoot it, or hijack it and drive with its mounted gatling. Hotwire a helicopter wreck to fly your own rescue chopper.
- **Weapons:** uzis, shotgun, grenade launcher, RPG, rail gun, a-bomb and harpoon from crates, rebalanced so every gun has a job, and a **map weapon** in a gold crate on each map: boomerang, frost cannon, torpedoes, flamethrower, moonshine mortar, storm caller and tractor beam. Guns, shots and crates are newly drawn.
- **The creatures' band:** on every map a band of mythical creatures walks to its cave one at a time and builds up a song together, with three songs for each map.
- **Runs:** combos and kill bonuses, unlocks from all-time stats, starting weapons and modifiers, and a daily challenge everyone plays the same.
- **Moves:** super jump, crouching and army crawl, jetpack boots and ducking in mid-air.
- **Smoother on the Playdate:** half the garbage and a guard on memory, so no more multi-second freezes or crash.
- **Debug panel** (system menu > debug): tabs of saved settings, crank experiments (a gatling crank, digging in, steering crate chutes, an air-raid siren) and a performance logger.

### Pull requests
- Releases from GitHub: CI, Cut release and Publish release workflows (#7)
- Map weapons, weapon rebalance, crates and guns drawn in code, hovering helicopters, no more freezes (#6)
- Debug panel tabs, a rescue chopper to hotwire, a gatling on hijacked cars, and a performance logger (#5)
- Seven maps with their own bands and songs, bosses, rides, and a band that climbs into its cave (#4)
- Crank experiments behind saved settings (#3)
- Band music plays continuously; configurable crate rate (#2)
- Three rotating levels, the creatures' band, debug panel, jeep and movement feel (#1)
