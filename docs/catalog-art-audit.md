# Chopper Down · Catalog art audit

**14 December 2026 · v1.3.0 build 4 · [976fa58](https://github.com/t1miller/chopperdown-playdate/tree/976fa58) and local patch**

**Hold the current build.** Reuse the developer's original 2024 art. Retire the 2026 visual alternatives where the originals cover the same role. Commission human designs for the remaining visuals, including the ones drawn inside the game. No shipping assets have been changed by this audit.

[Panic's AI disclosure policy](https://help.play.date/catalog-developer/ai-disclosure/) excludes generative AI use for art, audio, music, text and dialogue. It currently allows AI assistance with programming and discloses that assistance to customers. Here the developer confirmed that AI chose the actual 2026 designs through Lua and Python, including shapes and pixel patterns. The developer also confirmed AI designed the launcher lettering, icon and shield pickup. Treat these as art created with AI even when the shipped code uses ordinary drawing commands. Exporting the same design as a PNG, converting it to 1-bit or tracing it does not resolve authorship.

Panic has not ruled on this project. The policy does not explicitly settle every use of drawing code or whether replacing earlier AI work is sufficient. Before commissioning all seven worlds, [ask Panic](https://help.play.date/catalog-developer/ai-disclosure/) via the contact link on that page whether a rebuild with all AI-designed content removed can qualify given the earlier public version. Describe the original use, planned replacements, remaining code assistance and mechanical processing of original artwork. Keep the reply with the project records.

## What to quote

The [designer brief](catalog-art-handoff.md#file-register) gives the action for **each of the 126 PNGs**. The proposed scope keeps all seven maps and all gameplay modes, allows the four common helicopter looks to share the original body and drops optional cosmetic variants. The decision to consolidate is a cost-saving recommendation. Panic does not specify a file count.

| Action | PNGs | Decision |
|---|---:|---|
| Reuse | 48 | 47 unchanged files and the repacked classic helicopter. Includes the six-pose player, original toucan, two debris sheets, classic equipment and 11 complete pickup pairs. |
| Spare | 8 | Original files without a live load identified. Leave out of the quote and check before pruning. |
| Mask | 1 | Mechanically derived helicopter fill. No new illustration. |
| SDK | 12 | Roobert font pages. Verify distribution terms and versions separately. |
| Retire | 25 | 21 modern equipment, icon and effect files plus Viper, Hornet, Lifter and Recon. Switch references to original art before removing. |
| Replace | 32 | 7 panoramas, 4 specialized enemy craft, 14 map equipment files, 3 blast sheets, 2 shield files and 2 launcher files. |
| **Total** | **126** | **57 current PNGs to remove or replace.** The 32 outputs share source designs and omit all art drawn only in code. |

### Reuse first

| Brief IDs | Existing human work | Implementation required |
|---|---|---|
| P01–02 | Original player and hit flecks | Keep `images/player`. Omit or commission new damage overlays. The positions of the visible hit flecks in `player/blood.lua` are already present in the 2024 routine. The removed 1×1 mark was inside another rectangle. |
| A01–04, A10–12 | Original helicopter, classic attachment, breakup sheets and wreck source | Restore the classic body for the four ordinary designs. Preserve readable cues for different behaviors. If tests show confusion, commission small human-designed variants. The wreck uses the classic sheet's cell 12. Review added scorch and spark art separately. |
| G01–08 | Eight equipment sheet/icon pairs, four moving item sheets or images and the classic underside attachment | Retire all 18 `*-new*` files and the three `harpoon*` files under `src/images/guns/`. Keep the original `spear` and `speargun` family. Recheck HUD, pickups and both directions in play. |
| C01–05 | 11 original crate/parachute pairs | Reuse seven standard equipment and four utility pairs. Design the missing nine pickups around the human case and canopy. These are shield, siren and seven map items. `parachuteInvisible.png` is not the shield pair referenced by the game. |
| M08 | Original 24-frame toucan | Use `images/map/toucan` and retire `map/toucanart.lua` and its warm-up call. |
| M01 | Recoverable [original terrain sheet](https://github.com/t1miller/chopperdown-playdate/blob/9c7a555/src/images/map/map-table-20-20.png) | The historical sheet includes bridge, ledge and plant art. Compare with the 33 new Jungle slots and credit usable originals before pricing. It has different tile numbering and is outside today's 126 files. |

The 2024 originals archive contains 57 historical PNGs. Its count happens to equal today's 57 flagged files. They are **different sets**. The archive contains 55 unchanged files, the old 24-cell helicopter and the removed Jungle sheet. Use individual files as sources. Copying the archive over `src/` would break frame ordering and leave newer art in place.

## Art outside the PNGs

The following scope includes custom art drawn into sprites, screens or layers at runtime. Paths are relative to `src/`. The [full brief](catalog-art-handoff.md) supplies dimensions, tile order, poses and individual musician IDs. Count designs once when both a drawing routine and exported PNG exist.

| Work package | Human art to commission, adapt or remove | Source paths to review |
|---|---|---|
| P02–04, A09–11 | Damage marks if retained, digging mound, paratrooper and chute, pilot, crew, rescue craft, custom glints, falling objects and wreck detailing | `player/player.lua`, `enemies/paratrooper.lua`, `helicopter/{pilot,patterns,bomb,wreck}.lua`, `vehicles/playerheliart.lua`, `gun/minigun.lua` |
| A05–08, B01–04 | Drone, Hind, boat and lander are the four retained specialized craft. Both boss hulls, parts, signals and animation overlays are additional | `helicopter/{heliarts,hindart,boatart,landerart}.lua`, `enemies/{boss,battleship}.lua` |
| V01–09 | Seven rides with occupied and vacant states, driver, boarding graphics, siren post, flyover and companion craft | `enemies/{jeep,generalrides}.lua`, `vehicles/{ridejeep,hotwire}.lua`, `map/siren.lua` |
| G09–18, C01–05 | Seven map items with icons, special effects and pickups. New human effects where kept, including blast, smoke and splash designs. Reuse approved icon masters for related cases | `gun/gunart.lua`, `weapons/mapweapons.lua`, `ammo/*.lua`, `effects.lua`, `map/{crate,crateart,siren}.lua` |
| M01–09 | Seven backgrounds and 112 current tile slots, less approved reuse. Wildlife, trees, cascades, vents, water, sky platforms and weather treatments. Review AI-authored decorative placement separately from gameplay collision data | `levels/{jungle,snow,reef,embers,swamp,sky,moon}.lua`, `map/{background,map,river,snowdrift,reef,embers,bayou,cloudisles,moonbase}.lua`, `sky.lua` |
| Band and K01–04 | 50 unique musicians with four poses each, five cave interiors, lighting, climbing art and notes. Five repeated band slots cost no additional character designs | `map/{creatures,dragonband,swampband,skyband,moonband,band,bands}.lua` |
| U01–08 | Human direction for custom HUD graphics, prompt symbols, gauges, notes, spring pad, postcards, pause, results, selection and rhythm screens. Have the designer specify reusable components, layout and states | `ui/{hud,guidance,gameover,debugpanel}.lua`, `duets.lua`, `practice.lua`, `live.lua`, `stage.lua`, `encore.lua`, `soundcheck.lua`, `main.lua` |

Keep separate the code that moves sprites, counts time, draws text using approved fonts, fills a gauge from game data, mirrors frames or plays animation. For example `native/stream.c` draws a bitmap supplied by Lua. Review the bitmap's design upstream. A human should define the visual appearance of patterns, decorative geometry, customized meters and compositions. Ordinary implementation of approved designs belongs in the coding disclosure. Ask Panic about ambiguous cases.

## Launcher and promotion

- **L01** — Replace `src/assets/card.png`, including its title lettering and Viper, and `src/assets/icon.png`. The older card also contains the AI-designed lettering. The card appears during loading as well as in the launcher.
- **L02–03** — Have a human create the Catalog compositions and website wordmark using approved assets. Replace all four files each under `docs/media/store/catalog/` and `website/`. The [store notes](media/store/README.md) acknowledge AI-assisted layout. `tools/store_art.sh` combines the letter crop, Viper, original player, modern equipment and Jungle panorama. Retire its current creative layout. Pure resizing and file conversion can be handled by engineering.
- **L04–05** — Recapture the five store screenshots and demo GIF from the reviewed build. Capture is a developer task. If reusing itch.io, README or other promotional material, refresh those copies too. The optional itch.io exports are outside the Catalog quote.

## Why switching settings alone fails

1. **Launch and saved preferences.** `settings.lua` defaults several visuals to new. `Settings.beginRun` resets competitive rules, leaving visual preferences outside that list. `main.lua` preloads new craft, rescue craft, toucan, map gear, blast and crate graphics regardless of several look choices. Remove unapproved paths from the submission build and migrate affected preferences.
2. **Unconditional loads.** `gun_ammo_types.lua` creates newer image tables when imported. `ammo/spear.lua` loads the modern image at file scope. `ammo/trail.lua` can load `puff-new`. Changing defaults and deleting the PNGs can break startup or later play. Retire dependencies in the same change.
3. **Forced art.** In `helicopter/helicopter.lua` the ordinary body can be classic while the drone, Hind, boat and lander keep separate artwork. `gunSheet` and `gunIcon` route map items to `GunArt`. `map/crate.lua` always uses `CrateArt` for gold drops. The classic siren case is another drawing in `map/siren.lua`.
4. **Regeneration.** `map/background.lua` can fall back to its drawing code when an image is missing. It also supplies foreground and cave art. `tools/bake_sprites.sh` recreates 25 sheets and icons from Lua. `tools/weapon_art.py` and `tools/harpoon_art.py` recreate newer files. Remove or isolate obsolete sources and exports from the release process. Do not overwrite approved replacements by running the old tools.
5. **Packaging.** The local PDX includes even the eight legacy spares. Check the final bundle as well as visible gameplay. Dormant developer code and historical files can remain in source control outside the submitted product.

## Evidence and limits

- The producer identified the 2024 sprites as personally drawn without generative AI and confirmed the later visual design process. Git history supports the chronology. A co-author credit or branch name alone cannot establish who designed an image.
- Compared current files with [9c7a555, 7 February 2024](https://github.com/t1miller/chopperdown-playdate/tree/9c7a555/src/images). **55** non-font files have identical bytes. For the changed helicopter, all 12 decoded RGBA cells equal 2024 cells. One valid 1-based mapping in row order is `1, 2, 3, 4, 5, 6, 1, 13, 14, 15, 16, 17`. The sheet was trimmed in `ce4fa87`. No redraw is indicated.
- The `helicopter-fill` mask from `212e91d` matches the enclosed area of those original outlines in all 12 cells. An independent check of the one-pixel gap closure and exterior flood fill in `tools/heli_fill_mask.py` found zero mismatches. Treat it as a mechanical derivative. If needed, the classic see-through setting with edge off bypasses the mask in `helicopter/art.lua`. Test readability before choosing this option.
- All 12 Roobert PNGs and their descriptors are from 2024. Compared with the installed Playdate SDK, 11 PNGs and 10 descriptors match exactly. The 10 Bold sheet and metrics differ in glyph coverage, and 24 Medium metrics differ in kerning. Four fonts were referenced directly in Lua, namely 9 Mono Condensed, 11 Bold, 11 Medium and 24 Medium. Confirm font rights and the source version, omit unneeded pages after testing, and check line widths if switching versions.
- `8aa9c2a` introduced the placeholder launcher and shield pair. `212e91d` and `ad2e114` added the new equipment art. [PR 4](https://github.com/t1miller/chopperdown-playdate/pull/4), [PR 5](https://github.com/t1miller/chopperdown-playdate/pull/5) and [PR 6](https://github.com/t1miller/chopperdown-playdate/pull/6) document the worlds, rescue craft, creatures, cases and new designs. `48f32f3` added the baked assets, seven backgrounds and revised card. `c79ec76` added newer arcade UI and loading changes.
- Checked the 126 input PNGs against the local packaged patch. All mapped by path to **61 images, 53 image tables and 12 fonts**. The eight spare rows had no identified current load after reviewing source references and dynamic selectors. This was a source and bundle audit, not runtime coverage of every save state.

## Before submitting

- [ ] Obtain Panic's position on the reworked version and the treatment of assisted code. Document the answer and disclose the actual history.
- [ ] Preserve original sources, contributor names, rights, sketches and version history. Tie each human master to its exported files using the [ledger](catalog-art-handoff.md#acceptance-ledger-template). Keep AI-generated artwork out of the artist's starting files.
- [ ] Verify the replacement build on a fresh profile and upgraded saves, including old visual settings. Exercise startup, all maps, all five bands, both bosses, every ride and pickup, each mode, reduced effects, pause and results. Inspect launcher artwork and the final PDX.
- [ ] Check nonvisual content separately. The developer's confirmation covers visuals. It does not establish the origin of the 24 musical arrangements, interactive musical replies, synth sounds, writing or store description. Review `src/music/`, `src/sfx.lua`, rendered mixes and all player-facing text. Traditional melodies and existing credits alone do not establish who arranged the versions in the game.
- [ ] Recapture approved media, recheck [Panic's policy](https://help.play.date/catalog-developer/ai-disclosure/) and complete the questionnaire accurately. Eligibility and acceptance remain Panic's decisions.
