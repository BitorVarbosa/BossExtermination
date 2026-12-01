## §16 Game Feel & Juice

BE plays DD's replay feedback (hit-stop, trauma shake, flashes, recoil, numbers, particles, loot beams, flights, boss entrances) scaled to 128-px cells, and adds DH's springy layer: every grid occupant, slot, card, button and tooltip answers the pointer with DH's exact scale and rotation springs.
This section owns every feel value: the spring table and its Godot implementation, combat feedback, motion, loot, level-up, corruption, boss and ending sequences, UI motion, transitions, audio hooks and the prototype's priorities. Layout is §15; rules and texts are §3, §12, §13.

### 16.1 Principles

1. **Presentation only.** Every effect plays on the replay of a resolved round (§4.1); nothing changes a rule, waits for input or delays the simulation. The first key or click finishes any opening, banner or skippable sequence.
2. **Motion moves drawings, never targets** (DD): hit areas, cells and layout stay put.
3. **Two clocks** (DD `UiSpring`): world effects run on the replay clock (held by the hit-stop, ×1.5 at Fast, off at Instant), except hover springs (§16.3); UI effects on the screen clock.
4. **Scaling [sheet]:** world-anchored distances, sizes and speeds are DD's **×4 in world px**, which is **×2 on the canvas** because the world is drawn at zoom 0.5 (camera shake included). HUD and screen-edge effects keep DD's canvas values (the canvas is DD's). **Times never change.**
5. **Off switches** (§15.8): Interface motion, Screen shake, Hit pause, Particles, Blood, Reduce flashing, Animation speed. Hover springs obey Interface motion; combat springs (recoil, hit squash, numbers) obey Animation speed.
6. **Budgets:** 600 live particles (DD), 128 live springs, ≤ 4 floating texts per entity (DD).

### 16.2 DH hover springs

DH values verbatim: k / c is AllIn1's force / drag (`a = k(target − x) − c·v`, semi-implicit Euler) at DH's own fixed 1/60-s step (§16.3), so every curve matches DH frame for frame. **Eff. Hz / ζ** is the continuous spring that draws the same curve (`dh_ui_juice.md` §2.4), for comparison with DD's presets.

| # | Element | Trigger | Channel | k / c | Kick or target | Eff. Hz / ζ | As drawn | Notes |
|---|---|---|---|---|---|---|---|---|
| S1 | World entity: creature, POI, chest, big chest, item pile, structure, tendril | its cell becomes hovered (or the look / aim cursor lands on it) | tilt (hidden driver) | 150 / 10 | **±120 °/s**, top leaning toward the cursor's side (keyboard: away from the hero) | 2.04 / 0.43 | 5.0° at 0.10 s, −1.1° at 0.35 s, rest ≈ 0.6 s | DH card-frame wobble |
| S2 | same | follows S1 | sprite rotation | 600 / 16 | target = S1 | 4.24 / 0.35 | **6.2° at 0.13 s**, −1.6°, rest ≈ 0.65 s | what the eye sees |
| S3 | same | hover | sprite scale | 150 / 10 | **−3 /s** on x and y | 2.04 / 0.43 | **0.874 at 0.10 s**, 1.029 at 0.37 s | squash and rebound |
| S4 | Boss | hover | S1-S3 | same | **×1.5** (±180 °/s, −4.5 /s) | same | ≈ 9.3°, 0.81 | heavier |
| S5 | Obstacle: tree, rock, bush [NEW] | hover | S1-S3 | same | ×0.5 (±60 °/s, −1.5 /s) | same | ≈ 3.1°, 0.94 | water and ground never move |
| S6 | World Map icon · boss tracker chip | hover | S1-S3 · S7-S8 | same | as those rows | — | — | §14.4 |
| S7 | Slot icon: bag, paperdoll, hotbar, trade, reward well, skill row | enter / exit | icon scale | 300 / 10 | **target 1.2** / 1.0 | 2.89 / 0.30 | **1.275 at ≈ 0.17 s**, then 1.2; exit dips to 0.925 | DH artifact slot; the frame stays |
| S8 | same | enter | icon rotation | 150 / 10 | **+75 °/s** counter-clockwise | 2.04 / 0.43 | ≈ 3.1° | always the same way (DH) |
| S9 | Cards (boss, character, Random), menu and dialog buttons | hover or focus / exit / press | whole scale (+ tilt) | 150 / 10 | cards **target 1.2**, buttons **1.1** / 1.0; menu buttons add a **±75 °/s** tilt kick, top leaning toward the pointer's side [USER: springy menus]; **press: −3 /s on a separate stiff press channel, k 300 / c 24** [USER, M2 review: DH's −10 /s on 150 / 10 dipped to ≈ 0.6 and felt loose] | 2.04 / 0.43 (press 2.76 / 0.69) | 1.246 at 0.27 s; exit dips 0.954; **press dips ≈ 5 % at 0.05 s, rebounds < 0.2 %, settled ≈ 0.22 s**; keyboard submit "pressed" 0.07 s | DH level tile, press firmed up |
| S10 | Small controls: command buttons, tabs, close, steppers, toggles, key caps, edge arrows | as S9 | **content** scale (frame fixed) | 150 / 10 | as S9 | 2.04 / 0.43 | as S9 | [NEW] dense rows never overlap |
| S11 | Tooltip | shown for a new owner | panel scale | 150 / 10 | **+3 /s** | 2.04 / 0.43 | **1.126 at 0.10 s**, 0.971 at 0.37 s | pivot: the edge facing the anchor (§15.5) |
| S12 | Camera at run start | arrival | view size (1/zoom) | 150 / 10 | 2× the view → 1× | 2.04 / 0.43 | 0.77× at 0.27 s, settled ≈ 0.8 s | §4.11, DH ortho 8 → 4 |
| S13 | Sidebar at run start | arrival | x offset | 300 / 1, clamped at rest, stop on clamp | target tweens +240 px → 0 over 1.2 s (QUINT out) | 2.78 / 0.03 | slides in, slams to a stop | DH HUD intro |
| S14 | Sidebar jolt (tier 2) | hero loses ≥ 10 % HP in a hit | x offset | 300 / 1, clamped | +100 px/s outward | 2.78 / 0.03 | ≈ 5.5 px at 0.08 s, slams back | DH HUD knock |
| S15 | Main Menu panel · buttons | screen opens | y offset | 100 / 8.21 · 70 / 6 | from 2 × its height below after 0.15 s · from half the canvas below 0.10 s later | 1.65 / 0.43 · 1.37 / 0.37 | 23 % / 29 % overshoot, settled 0.8 / 1.2 s | DH `MainMenuUI` |
| S16 | Menu screen panel (§16.12) | screen swap in / out | y offset (target tweened, panel follows) | 150 / 10 | in: snapped 346 px below, target to rest in 0.20 s (OUT overhead); out: target 620 px up in 0.10 s; Back mirrors it (out sinks 193 px in 0.40 s, in drops from 615 px above) | 2.04 / 0.43 | ≈ 23 % overshoot, settled ≈ 0.65 s | DH LevelSelection ↔ CharacterSelection [USER] |
| S17 | Staged children: cards, rows, headers | their screen arrives | cards: y offset · scale · tilt; headers, rows and text panels: y offset only [USER, M2 review] | 150 / 10 · 300 / 10 · 150 / 10 | from 24 px below · cards 0.6 → 1 · cards ±120 °/s random side; 0.05 s apart, starting 0.08 s after the panel | — | cards land with a wobble, one after another; text slides in | [NEW] |
| S18 | Title letters | Main Menu opens | offset · rotation | 150 / 10 · 150 / 10 | from 5 letter widths away in a random direction · ±200 °/s; one letter every 0.06 s (0.2 s pause at the space) | 2.04 / 0.43 | each letter overshoots and settles in ≈ 0.6 s | DH Febucci `rdir a=5` typewriter |
| S19 | Popup and modal panels: Pause, Settings, Help, confirmations, quit dialogs | open / close | y offset (tween) only, no scale [USER, M2 review] | tween | open: rise from 159 px below in 0.45 s (OUT overhead); scrim 0 → 60 % `void` in 0.35 s (CUBIC in) · close: sink 193 px in 0.45 s (IN overhead), scrim out (QUINT in) | — | ≈ 10 % overshoot | DH `PopupPanel` |
| S20 | Detail panel content (boss and character details) | selection changes | content y offset + fade; **never scale** [USER, M2 review] | 150 / 10 | the new content rises 6 px and fades in over 0.10 s; the panel itself does not move | 2.04 / 0.43 | a calm refresh | [NEW] |
| S21 | Tab page · selected-tab plate | tab change in the Run Summary (Settings and Help are static, §16.12) | x offset | 150 / 10 · 300 / 10 | the page from 40 px on the new tab's side · the plate slides to the new tab | 2.04 / 0.43 · 2.89 / 0.30 | page overshoots ≈ 9 px, plate ≈ 37 % | [NEW] |
| S22 | Run Summary blocks · result stamp | summary opens | blocks: y offset + fade (no scale) [USER, M2 review] · stamp: scale | 150 / 10 · 300 / 10 | blocks rise 16 px and fade in, 0.12 s apart · the stamp 2.0 → 1, then a 4-px panel shake | 2.04 / 0.43 · 2.89 / 0.30 | blocks slide in, the stamp slams down last | DD stamps + DH springs |
| S23 | Shared card | boss chosen · character chosen | position · scale | 150 / 10 | the boss card flies into S4's boss chip (scale 0.5) · the character card flies to the canvas center (scale 1.5) with a press kick as the curtain arrives | 2.04 / 0.43 | the choice visibly travels with you | [NEW] |

**Hover rules.** Kicks add to a running spring. Leaving a world entity does nothing (DH); leaving a slot or card returns its target to 1.0. A drawable is not re-kicked within **0.15 s**, so a sweep across a crowd makes one wave, not a buzz. The hero is never hover-kicked. Kicks fire when the hovered cell's occupant changes, never on mouse motion alone.

### 16.3 Godot implementation

| Piece | Rule |
|---|---|
| Driver | extend `DD: scripts/ui/framework/ui_spring.gd`: new **scale** (Vector2, rest (1, 1), rest bound 0.002), **rotation** (degrees, rest bound 0.05°) and **value** (float: camera view size) channels, applied **unrounded**; the offset channel keeps DD's whole-pixel rounding |
| Steps | DD presets (f, ζ) keep DD's fixed 1/240 s; **DH channels (k, c) use DH's fixed 1/60 s**, so their curves are exact at any frame rate, and draw interpolated between their last two steps so 120-144 Hz screens stay smooth. Both use DD's cached transition matrices (one per parameter set and step) |
| Kicks | velocity adds, capped per channel: UI offsets 300 px/s (DD), world-overlay offsets 600 canvas px/s, world offsets 1,200 world px/s, rotation 360 °/s, scale 12 /s. Re-kick cooldown 0.15 s per drawable (a metadata timestamp); targets are never limited |
| Live springs | `MAX_LIVE` 64 → **128**, oldest settled first, resting springs dropped (DD); ≈ 3 µs each (DD's measure) → 0.4 ms at 128 |
| Pivots | world entities: the view's `%Model` node about the sprite's foot (texel (64, 112)), so creatures lean and squash on the ground. Controls: the canvas-item transform via the RenderingServer about the icon's or card's center, as `UiMotion.set_visual_offset` does, so containers keep their layout. Obstacles: per-cell instance transforms (§18 draws trees, rocks and bushes as instances) |
| Composition | an entity's drawn scale = hover scale (S3) × hit squash (§16.4); rotation = S2; offset = DD's walk, lunge and recoil offsets + idle bob; written once per frame |
| Clocks | S1-S5 (world entities) are held by the hit-stop, so a frozen frame stays frozen, but ignore Animation speed (they still play at Instant); S6-S15 run on the screen clock |
| Pixel-art AA | `DD: scripts/view/flash_white.gdshader` (every entity's material, so flashes, outlines and status tints keep working) gains a sharp-bilinear path with a linear sampler: `p = UV × size; uv = (floor(p) + 0.5 + clamp((fract(p) − 0.5) / fwidth(p), −0.5, 0.5)) / size`. At rest (integer position, scale 1, no rotation) it lands on texel centers, identical to nearest; while scaled or rotated, texel edges blend over one screen pixel instead of doubling rows. Same path for slot icons, cards, map icons and obstacle instances |
| Tooltip pop | scales a picture of the laid-out panel (DD `UiMotion`'s picture technique) through the AA path, then swaps in the live panel at rest, so text never draws at a fractional scale; if the copy costs > 1 ms, scale the live panel instead |
| Interface motion | **Full** as specified. **Calm**: DH channels critically damped (c = 2√k), kicks ×0.5, target deltas ×0.5 (slots and cards 1.1), the intro zoom a plain 0.6-s ease, the sidebar a 0.3-s slide; DD presets as DD (ζ 1, half kicks). **Off**: no scale, rotation or slide (hover shows DD's 1-px outline and glint), tooltips appear at once |

### 16.4 Combat feedback

DD values (`DD: scripts/view/replay/visual_timings.gd`, `camera_rig.gd`, `replay_bursts.gd`) under §16.1's scaling rule.

| Feedback | DD | BE |
|---|---|---|
| Hit-stop | hit 0.04 s → 2 frames, crit 4, kill 6, hero death 18 (0.30 s); half when the hero takes no part; ÷ 2.5 under fast-forward; whole 1/60 frames; holds views, missiles, world springs and particles, not the shake, texts or HUD | same + **boss hit** (the boss hits the hero): 4 frames; **boss death finale** 0.30 s. Setting: Hit pause |
| Trauma shake | hit 0.30, crit 0.65, blast 0.40, roar 0.75, death 0.90; decay 1.8 /s; trauma² × max, resampled every 1/30 s, within 90° of the blow; max Gentle 2 / Full 4 px | same values; max **Gentle 4 / Full 8 canvas px** (16 world px). BE events: boss hit 0.65, structure shattered 0.65, boss entrance, manifestation and gate opened 0.75, stage change and raid warning 0.30, boss death 0.90 |
| Hit flash · kill flash | 0.08 s white or element (fire #FF8A3D, cold #8FD3FF, poison #8BE36B, holy #F0CF7C) · 0.06 s | same; shadow #B08CF0. Reduce flashing: a 1-px `danger` outline |
| Recoil (KNOCK 9 Hz, ζ 0.35) | 2 px, crit 3, hero 1 | **8, 12, 4 world px** (kicks 720, 1,200, 360) along the blow |
| **Hit squash** (DH) | — | sprite scale x: **−40 /s kick on k 1,421 / c 30.2** (Feel's 6 Hz, ζ 0.4 at DH's 1/60 step) → x 0.63 at 0.033 s, +0.07 rebound, rest 0.13 s; half for hits under 10 % of Max HP; none on ticks or WARDED hits; advanced to its peak before the hit-stop freezes, so the frozen frame shows the impact |
| World HP bar | 30 × 5 at (1, 27); knock 1 / crit 2 px; loss ghost holds 0.15 s, drains 0.30 s | **60 × 6 canvas px** at (2, 54) of the 64-px cell (kept low so it never hides the art); knock 2 / 4 canvas px; same ghost |
| Numbers | Doto 900 at 19 in the element color (the hero's `danger`), rise 16 px over 0.60 s CUBIC out, hold 0.10, fade 0.25, hop kick 150; crits Doto 900 at title size "16!", rise 32 over 0.70 s, hold 0.15, outline flash 0.06, hop 300 | same fonts and times; rise **32 canvas px** (crit 64); hops 300 / 600; stacking lift 24 / 40 canvas px |
| Word popups | IMMUNE, WARDED, BLOCKED (Doto 900, 16) | + DODGED, UNAFFECTED, ILLUMINATED (gold), **SECOND WIND** (gold, Doto 900 title size, 24 gold motes); tags "GUARD −3", RESIST, WEAK (Handjet micro) under the number; WARDED in `hunt` (§7.16) |
| Particles | 1-2 px; e.g. sparks 70-130 px/s, blood 60-150 px/s, gravity 700 | **4-8 world px**; speeds, gravity and floor distances ×4 (sparks 280-520, blood 240-600, gravity 2,800); DD's bursts by body and element; crit ×1.5, tick ×0.5 particles |
| Hero hit (HUD) | damage band 3 px facing the attacker, 0.25 s; HP-bar knock 1 / 2 / 3 px at 10 / 25 / 50 % lost; `hurt_hero` from 10 %; heartbeat every 0.9 s under 25 % HP (0.6 s under 10 %) with a 24-px breathing vignette | same (HUD values) |
| Death | kill flash, then 0.10 s later a corpse (gray 0.15 s, pool 0.6 s) or a 0.30-s Bayer dissolve with a 14-24-particle family burst; "+N XP" after 0.15 s, 3-8 orbs to the XP bar | same, the "+N XP" showing the XP as granted, after the hunt XP rate (§6.6); the remains (a decal by family, no corpse entity, §11.12) dither away after 20 turns, or once 40 exist [NEW] |
| Cast · projectile · blast | pulse 0.05 s (2-px recoil, 40 % element flash, element burst) · 576 px/s, 0.08-0.35 s, nearest 45° · alpha 0.55 → 0 over 0.18 s, trauma 0.40 in view | recoil **8 world px** · **2,304 world px/s**, same clamp · same, on 64-px cells |
| Telegraph [NEW] (§8.9) | — | locked cells pulse in `hunt` (alpha 0.25 ↔ 0.55, 0.5 s); "!" over the caster (DD alert: hold 0.40, fade 0.20); Reduce flashing: a static hatch |
| Ward hit [NEW] | — | no number, squash or hit-stop: a `hunt` ring ripples from the boss (12 → 40 canvas px over 0.25 s), "WARDED", `ward_hit` |
| Hazards and auras | DD `cloud_fire` per burning cell | animated 128-px burning-ground tiles (§17) with embers every 0.5 s; Cold Presence: 12 frost shards drifting on a radius-3 ring (radius 4 in phase 2, §12.8), DD's frozen status tint on chilled creatures; Frost Obelisks a radius-2 ring |

### 16.5 Movement and attack tweens

| Motion | DD | BE |
|---|---|---|
| Move wave | every mover's step in one parallel wave, 0.12 s SINE in-out | same |
| Chained steps (travel, run, hold) · rest | 0.10 s per cell LINEAR · — | **0.14 s per cell** · 0.04 s per round (§4) |
| Lunge | 11 px (8 + 8 diagonal), out 0.06 s QUAD out, back 0.08 s QUAD in; next attacker 0.05 s after impact | **44 world px** (32 + 32) |
| Bump (chest, POI) | 6 px, 0.05 s out, 0.07 s back | **24 world px** |
| Bow shot | cast pulse | 8-world-px recoil away from the target, `bow_release`, the arrow |
| Dash (Charge) · leap (Disengage) | — | 0.06 s per cell LINEAR with 6 dust motes per cell, ending in the lunge, `dash` · a 0.20-s arc peaking 32 world px, 8 dust motes on landing, `leap` |
| Blink · pushed | dither 0.08 s out, 0.08 s in, camera eases 0.20 s · — | same · slide 0.08 s, KNOCK 8 world px on arrival; a collision knocks both |
| Spawn · despawn | fade 0.15 s + 2-px drop · 0.10 s fade | 8-world-px drop · same; undead rise 16 world px out of the ground instead (tier 2) |
| Facing [NEW] | — | sprites flip to face their last horizontal move or attack (each sprite's drawn facing is recorded with its art, §17) |
| Idle bob [NEW, tier 2] | — | creatures rise 2 world px and settle every 2.4 s (whole texels, random phase); bosses 4 px every 3.2 s; none with Interface motion Off |

### 16.6 Loot feedback

| Event | Presentation |
|---|---|
| Chest | bump 24 world px; lid closed → open in thirds of 0.12 s (an "open" frame per chest, §17); 8 sparkles in the best item's rarity color + 4 gold (big chest 16); `chest_open`; "+10 XP" (an R1 chest's 9 at the hunt XP rate, §6.6) and orbs |
| Mimic sprung · tell | the chest dithers into the Mimic (0.10 s); "!"; hit-stop 0.10 s; trauma 0.65; `alert` and `mimic_reveal`; log "The chest is a Mimic!" · the tell (§11.10): while the hero is within 3 cells and sees it, the lid lifts for 0.25 s every 10 turns with a faint `mimic_creak` |
| Pile glow (DD "Diablo" aura ×4) | Uncommon: still 80 × 24 world-px dithered ellipse · Rare: 96 × 32 breathing 2.4 s, 1-3 motes every 2 s · Epic: 112 × 40, 2.0 s, 2-4 every 1.2 s · Legendary: 120 × 48 + a **192-world-px beam**, 1.6 s, 3-5 every 0.8 s. Centered 104 world px under the cell's top; remembered piles glow still |
| First sight of a Rare+ pile | the glow springs in (BOUNCE), 12 motes ring out, chime (Rare C–G 0.4 s, Epic C–E–G 0.6 s, Legendary C–E–G–C′ 0.9 s); the Legendary beam rises over 0.3 s; travel stops (§4.5) |
| Pickup | popups 0.12 s apart in rarity color; the 32-px icon flies to the BAG button (0.35-0.55 s, lifting 20 canvas px), which knocks 2 px; 2 + ⌈√gold⌉ coins (3-12) fly to the gold row, which counts up with rising ticks (×1.0 → ×1.4); an opened Coin Sack bursts 12 coins with `coin_sack_open` |
| Rarity glint | Rare and Epic every 3.0 s, Legendary 1.5 s; 0.35-s sweep; none with Reduce flashing |
| Potion · food · fountain | 8 green plus motes, "+32", `drink`, the HP bar grows 0.20 s · `eat`, the NOURISHED chip pops in, a small "+3" each tick · 16 blue motes rise, heal numbers for HP and the pool, cleansed chips fade off (0.2 s), `fountain_drink`, the basin dithers to its cooling look (0.3 s) |
| Trade | opening (the 1-turn act): `trade_open` as the TRADE tab opens; buy: the icon flies ware slot → bag slot (0.25 s), the purse counts down, `ui_buy` (+ `ui_coin` from 100 g); sell: the reverse, `ui_sell`; a rumor: `rumor_buy`, then the Lair Intel gain (`intel_gain`, pings) |
| Quest reward | "COMPLETE" stamps on the dialog (2-px drop, 3 dust puffs, `ui_stamp`), then orbs, coins and the item fly to the HUD |

### 16.7 Level-up and ability unlock

| | Level-up (§6.7) | Ability unlock (§8.7) |
|---|---|---|
| World | 40-particle golden pillar over 0.8 s + 16-dot ring (×4 sizes); "Level 8!" (Doto 900 at title size, `xp`) rises 48 canvas px over 1.4 s | 24 motes in the ability's school color burst around the hero (0.6 s) |
| HUD | XP bar fills to 100 % (0.30 s), flashes white twice (2 × 0.10 s), drops to the new progress; the level row flashes 0.4 s and hops 3 px; HP and pool bars grow by the growth (0.20 s) | the 32-px icon flies hero → its hotbar slot (0.45 s), which knocks 2 px and sparkles 3 s (DD "New"); a passive flies to the SKILL button (NEW badge) |
| Text | auto on: toast "Level 8! (Dexterity +1, Strength +1)"; auto off: "Level 8! 2 attribute points to spend (C)", STATS "+2", the [+] buttons pulse once; log (§6.7) | toast "You learned Charge! — slot 2" (passive: "You learned Second Wind!"), 3.5 s; log (§8.7) |
| Sound | `jingle_level_up`, music −6 dB | `ability_learned`, 0.3 s after the jingle |
| Several at once | one pillar, "Level 9!" with a "×2" chip | toasts and flights queue 0.4 s apart |

Nothing pauses; HP and the pool are not refilled.

### 16.8 Corruption stage moments

| | Stage change (§3) | 75 % warning | 90 % warning |
|---|---|---|---|
| Banner (§15.3) | "STAGE 3 OF 6" in `hunt` + stage line + "800 turns left" | "THE WORLD DARKENS" + "300 turns left" | "THE END IS NEAR" + "120 turns left" |
| World | tint +5 % toward the boss color over 1.5 s (`CanvasModulate` = biome tint × corruption tint); a dark ripple from the map area's edges (vignette depth 0 → 48 → 0 canvas px over 0.8 s); trauma 0.30 | the same ripple | the **corruption vignette** starts and stays: `hunt`-tinted, 48 canvas px deep, alpha 0.15 ↔ 0.35 on a 1.2-s sine, Bayer-dithered (DD `vignette.gdshader`) |
| Music | one more layer fades in over 2 s (§17) | — | — |
| HUD | corruption fill flashes white twice (2 × 0.10 s), the passed tick pulses 3 times; warning toast | bar pulse every 1.6 s, `warning` text; danger toast | pulse every 0.8 s, `danger` text; danger toast |
| Sound | `stage_gong` (a low gong; `toll` stays reserved for the warnings and CORRUPTED, §17.9) | `toll` at −10 dB (§17.9) | `toll` twice at −4 dB |
| Reduce flashing | outline instead of the flash; static pulses | static | the vignette holds at 0.25 |

### 16.9 Boss moments

| Moment (trigger, §12) | Sequence |
|---|---|
| **First sight** | travel stops (§4.5); hit-stop 0.10 s; banner "BOSS" / full name / "Lv 15 · WARDED" (or "ASLEEP"); its roar (`boss_roar_<boss>`); trauma 0.75; the ki aura starts (DD `BossKi`: flame tongues and sparks in `hunt`, rim glow); the boss bar slides in (8-px SNAP); off-screen it gets the `hunt` edge arrow |
| Asleep (Pyraxis) | a muted "z" every 3 s; ki at half rate; idle bob doubled |
| **Raid warning** (Greed 8 / 16 / 24; Expert 32) | turn 0: banner "PYRAXIS IS COMING" / "It lands in 5 turns."; a distant roar panned from the lair's side; trauma 0.30; the chip "Raid in 5 turns" counts down. Each warning turn: a winged shadow (boss_1's silhouette scaled ×3, `void` at 35 %, Bayer-dithered, §17.7) crosses the free rect from the lair's side in 0.8 s, `wing_beat`, trauma 0.30. Last turn: the shadow circles the hero (0.6 s) |
| **Raid landing** | DD entrance on its landing cell: fades in over 0.55 s while dropping **72 world px**; red flash; a ring of 24 dust and ember motes; trauma 0.75; roar; the boss bar slides in; the music adds the fight layer |
| Raid departure | rises 72 world px while fading (0.55 s); 12 dust motes; the shadow leaves toward the lair; the bar leaves 10 turns later. Final raid (Wrathful: the 3rd, Expert 4th, §12.9): it does not leave; banner "PYRAXIS WILL NOT LEAVE", ki doubled |
| **Structure shattered** | kill hit-stop and flash; 24 shards in `hunt` (4-8 world px, 300-600 world px/s); `structure_shatter` with the boss's accent (§17.9); trauma 0.65; a 0.30-s dither to rubble; banner "Frost Obelisk shattered (2/3)"; tracker hop; pings on both maps; its guardians show "!" |
| **Gate opened** (Glacius) | banner "Glacius is vulnerable!"; trauma 0.75; `ward_break`; in view, its ward ring bursts into 24 shards and the WARDED chip falls off the boss bar (8 px, 0.3-s fade); out of view, the tracker chip flips WARDED → OPEN with a ping |
| **Manifestation** (The Gleaming One) | banner "THE GLEAMING ONE MANIFESTS"; `boss_manifest`; the lair in view: a 0.6-s light column, the DD entrance (0.55 s, 72-px drop), holy motes, trauma 0.75; else the lair marker pings and the chip flips ABSENT → RISEN |
| Conversion in view | the creature dissolves (0.30 s); its Illuminated variant fades in with holy motes and the `conversion` chime; "ILLUMINATED" in gold |
| **Boss death** | the victory sequence below |

### 16.10 Victory and defeat sequences

**Victory (BOSS_SLAIN)**, DD's bout fanfare (`DD: scripts/ui/play/bout_fanfare.gd`) adapted:

| t (s) | Beat |
|---|---|
| 0.00 | finale hit-stop 0.30 s, kill flash, `boss_death`, trauma 0.90, a double burst of the boss's element |
| 0.30 | summons crumble (dissolve 0.30 s, 0.05 s apart); **the corruption tint washes away** to 0 over 1.2 s (QUAD out) and the corruption vignette fades out over 0.6 s; ambience +6 dB for 3 s; 3 waves of 30 motes (boss color turning gold), 0.4 s apart |
| 0.35 | the hero hops 12 world px twice, 0.45 s apart |
| 0.45 | the banner drops 6 px (BOUNCE): the BossDef `victory_banner`, "GLACIUS FALLS" over its subtitle "The thaw begins." (§3, §12); `fanfare_bout`; music ducked |
| 0.50 | "VICTORY" stamps in (2-px drop, 3 dust puffs, `ui_stamp`); a shine crosses it from 0.60 s over 0.6 s |
| 0.80 | the corruption bar drains to 0 over 0.5 s while "237 turns to spare" counts up |
| 3.00 | the curtain to the Run Summary; skippable from 0.6 s |

**Defeat by death (DIED):** 0.00 hit-stop 0.30 s, trauma 0.90, the hero's kill flash · 0.30 the sprite grays (0.15 s), the world darkens to 50 % over 0.8 s, `jingle_death` · 0.80 "YOU DIED" (Doto 900 at display size, `danger`) and the cause line fade in over 0.3 s · 2.50 the curtain; skippable from 0.4 s.

**Defeat by corruption (CORRUPTED):** 0.00 the corruption bar flashes full; every music layer cuts but a drone · 0.10 the tint goes from 25 % to **100 %** of the boss color over 1.5 s (QUAD in), the vignette closes in (48 → 160 canvas px), `toll` three times 0.6 s apart, trauma 0.40 · 1.60 the boss portrait (128 × 128 canvas px) rises 24 px while fading in over 0.8 s · 2.00 §3's three lines fade in over 0.3 s each, 0.2 s apart: "THE WORLD IS CORRUPTED" (Doto 900 at display size, `hunt`), the boss's `loss_line` as its subtitle (§12; Morvath's "The dead outnumber the living. Morvath rules a silent island.") and DH's "Too late! The world is already lost." · 4.00 the curtain; skippable from 0.6 s.

**Abandoned:** a 0.4-s fade. **Run Summary:** DD's sequence (lines 0.12 s apart, count-ups, stamps); a won hunt rains 60 confetti in the boss color and gold, in 2 waves.

### 16.11 UI motion

| Element | Motion (DD unless marked) |
|---|---|
| Window | open: fade 0.08 s + SNAP from 4 px; close: a picture fades 0.06 s while sinking 2 px (input never blocked) |
| Staged window | frame, sections 0.03 s apart, rows 0.02 s apart; nothing starts after 0.10 s; settled by 0.25 s; reopened within 1.5 s: frame only |
| Tab page | SNAP from 6 px on the tab's side, fade 0.08 s |
| World Map · POI dialog | Bayer unroll from the hero, 0.25 s (§14.2) · scrim 0.10 s, the portrait well BOUNCEs from 6 px above, then title, text and buttons 0.03 s apart |
| Modal dialog · context menu | DH rise-in and sink-out (S19) [USER], hold-to-confirm 1.0 s, 0.25-s guard · instant |
| Toast · banner | rise 6 px BACK out in 0.12 s, out 0.30 s · in 0.20 s, letters over 0.3 s, out 0.40 s, cut 0.10 s |
| Counters · rejection · press | 0.3-0.8 s QUAD out, ticks ×1.0 → ×1.4 · ±2 px, 4 × 0.04 s, `ui_error` · content 1 px down while held, on top of S9 / S10 |
| Objective tracker [NEW] | a new row slides 8 px from the left (SNAP); progress: HOP 150 number hop + 0.2-s flash; DONE fades over 1.0 s |
| Menus (§2) | §16.12: letter flight (S18), Main Menu spring-in (S15), panel swaps (S16), staged children (S17), springy buttons (S9), detail flips (S20), tab slides (S21), shared cards (S23) [USER] |
| Random reveal [NEW] (≈ 1.5 s) | the card back cycles §12.1's 4 boss colors (0.25 s each; The Gleaming One's gold); flip: scale x 1 → 0 in 0.15 s (QUAD in), face swap, 0 → 1 in 0.15 s (QUAD out) with an 8-px BOUNCE; `card_flip`, 24 motes in the boss color, its roar; the Gamble chip stamps in at 0.9 s |

### 16.12 Menu motion and scene transitions [USER]

**Your direction (2026-11-24):** menu transitions are fancy, full of animation, and move on springs like DyingHero's menus. This replaces our earlier draft (DD's 0.4-s Bayer wipe and 0.12-s cross-fades). Every value below is DH's where DH had one (`dh_ui_juice.md` §1.2-§1.3, §2.3, §2.5) and runs on §16.3's DH channels. All of it is tier 1 (M3a) and is shown moving in the M2 mockups.

**The Hunter's Curtain (scene changes).** DH's three-layer slide wipe, restyled for the Kelp & Coral theme (§17.6). It is used for boot → menu, menu → hunt, Hunt Again, hunt → Run Summary and any → Main Menu.
- **Layers:** the theme's `line` #1F5236, `panel` #08160F and `stage` #040C08 (§17.6), each full-canvas. The leading edge of each is a stepped pixel edge (8-px stairs), and the front layer carries a 2-px coral (`accent`) rim.
- **In:** the layers sweep left to right with smoothstep: the first in 0.25 s, the second from +0.10 s (0.25 s), the third from +0.15 s (0.45 s). The canvas is covered at 0.60 s.
- **Hold:** at least 0.25 s, longer while the island builds (`hold_change`). The held curtain shows an emblem.
  - Boot → menu: the title.
  - Menu → hunt: the boss's 128-px portrait drops 40 px onto a k 150 / c 10 spring with a ±120 °/s tilt kick, over the build line ("Raising the island…").
  - Hunt → summary: the result word.
- **Out:** the front layer sweeps on to the right in 0.25 s while the other two snap back.
- **Duration:** about 1.1 s plus the build. Hunt Again uses it too, because it hides the build.

**Menu screens (one scene: S2, S3, S4, S8, S9, S12).** Screens swap as DH's level and character panels did (S16).
- **Going deeper** (Main Menu → Boss Selection → Character Selection): the outgoing panel flies up and the incoming one springs up from below.
- **Back:** mirrored. The outgoing panel sinks and the incoming one drops in from above.
- **On every arrival** the screen's children are staged (S17): the header drops in, the cards land one after another with a scale pop and a wobble (cards only: text panels slide in without scaling), and the button row springs up from 60 px below on DH's button spring (k 70 / c 6) 0.10 s after the last card.
- **Motion moves drawings, never targets:** clicks and keys work from the first frame, at the final layout.

**Shared cards (S23).**
- **Boss chosen:** the chosen card flies into Character Selection's boss chip while the other cards tumble away (gravity 1,600 px/s², ±240 °/s spin, 0.03 s apart). Back flies the chip home.
- **Character chosen:** the chosen card flies to the canvas center, grows to 1.5 and takes a press kick as the curtain sweeps in.

**Main Menu (S2).**
- **Title:** the letters fly in one by one from random directions (S18, DH's typewriter), and DD's logo shine sweeps once they land, then every 8 s.
- **Panel and buttons:** they spring up as in DH (S15).
- **Idle life:** the letters bob ±1 px on a 2.4-s sine, 0.15 s apart in phase. The campfire flickers and sheds embers, and the last hunted boss breathes on the horizon (alpha 0.25 ↔ 0.40 over 4 s).

**What may scale [USER, M2 review].** Cards, buttons, slots, icons, chips and the result stamp scale on springs. Information panels never animate their scale: boss and character details, descriptions, Settings and Help pages, popups and dialogs, windows and Run Summary blocks move by offset and fade only. Tooltips keep DH's +3 /s pop (S11) because they are small and anchored; drop it too if it reads the same way in the prototype.

**Buttons and cards (S9).**
- **Hover and focus:** cards grow to 1.2 and buttons to 1.1 with a tilt kick toward the pointer.
- **Press [USER, M2 review]:** a short, firm dip of about 5 % that settles in about 0.2 s with no visible rebound (a stiff press channel, k 300 / c 24, kick −3 /s), never DH's loose −10 /s dip.
- **Selected cards:** they bob 2 px on a 1.6-s sine and wear a pulsing focus frame.
- **Detail panels:** on a selection change their content rises 6 px and fades in (S20); the panel itself stays still and never scales.

**Settings and Help are static [USER, M2 review].** Only the screen itself arrives (the panel swap from the Main Menu, the popup over a run). Inside it nothing springs or bounces: tabs switch pages instantly, rows are not staged, and hovered rows, toggles, steppers and key caps show DD's static highlight with no scale or tilt.

**Tabs (S21).** On the Run Summary's pages, the page slides in from the new tab's side and the selected-tab plate springs along the row.

**Popups and modals (S19).** Pause, Settings and Help over a run, confirmations and the quit dialogs all use DH's popup.
- **Open:** the panel rises from below with an overhead ease, over a fading scrim; it does not pop or scale.
- **Close:** it sinks away. Closing never blocks input.
- **Not affected:** in-run game windows (Character window, Inspect, Quest Log, Messages) keep DD's fast window motion (§16.11), because they open dozens of times a hunt.

**Run Summary (S22).** The blocks slide in 0.12 s apart (no scaling) while their numbers count up, then the result stamp (VICTORY, DIED, CORRUPTED, ABANDONED) slams down last with a 4-px shake. The buttons spring up from below on k 70 / c 6.

**In-run moments that stay as they were:**
- Scroll of Recall: fade out 0.20 s, in 0.25 s (§4.11).
- Run start: the curtain lifts onto the intro zoom (S12), then the sidebar slide-in (S13), the opening banner and §3's run-start log line (the BossDef arrival line plus the turns left). The map-area HUD then springs in: tracker rows from the left 0.05 s apart, and the minimap with S11's pop.
- Endings: their sequences, then the curtain.

**Interface motion (§15.8).**
- **Calm:** the curtain runs at 0.6 s; panel swaps and cards are critically damped; no tumble and no letter flight (the title fades in over 0.3 s).
- **Off:** a 0.15-s fade to `void` replaces the curtain, and screens appear at once.

### 16.13 Audio feedback hooks

DD's `Audio` service with `SoundCue` data (`DD: scripts/game/audio.gd`), sounds synthesized by `DD: tools/audio/retro_sfx.gd`; DD cue ids kept, spelled as §17.9 renames them (`hit_armor`, `equip_armor`, `pickup_armor`), [NEW] cues BE's. Cue ids and the complete cue list are §17.9's; this table names the hooks that play them and uses no id outside that list.

| Event | Cues |
|---|---|
| UI | `ui_hover` (−20 dB, 0.06-s cooldown), `ui_click`, `ui_tab`, `ui_toggle_on/off`, `ui_error`, `ui_drag`, `ui_drop`, `ui_equip`, `ui_buy`, `ui_sell`, `ui_coin`, `ui_count_tick`, `ui_stamp`; world hover stays silent (as in DH and DD) |
| Steps (hero, −14 dB) | `step_soft` (meadow, woods), `step_stone` (highlands, Necropolis), `step_snow` [NEW] (Frozen Wastes), `step_ash` [NEW] (Ember Peaks) |
| Combat | `swing_*`, `bow_release`, `arrow_fly`, `arrow_hit`; `hit_flesh` / `hit_armor` / `hit_bone` / `hit_soft` + `hit_crit`, `block` (BLOCKED); `die_*` by body; `cast_*` and `impact_*` by element (DD's ids: `_fire`, `_frost` for Cold, `_poison`, `_holy`, `_dark` for Shadow, `_arcane`, `_lightning`); `tick_burn`, `tick_poison`, `tick_chill` [NEW]; `buff`, `debuff`, `shield`, `heal`; `dash` [NEW] (Charge), `leap` [NEW] (Disengage), `second_wind` [NEW]; `hurt_hero`, `heartbeat` |
| Creatures | `alert` ("!"), `query` ("?"); `mimic_creak` [NEW] (the tell), `mimic_reveal` [NEW], `pixie_flit` [NEW], `goblin_cackle` [NEW] (the Coin Goblin) |
| Loot and use | `chest_open`, `pickup_*`, `loot_rare` / `loot_epic` / `loot_legendary`; `drink`, `read_scroll`, `equip_*`, `eat` [NEW], `fountain_drink` [NEW], `coin_sack_open` [NEW] |
| POIs and quests | `encounter_chime` (a dialog opens), `trade_open` [NEW] (a trader's panel opens), `rumor_buy` [NEW], `clue_inspect` [NEW], `quest_accept` [NEW], `quest_progress` [NEW], `quest_ready` [NEW], `jingle_record` (quest complete), `region_discovered` [NEW] |
| Progress | `jingle_level_up` (music −6 dB), `ability_learned` [NEW], `intel_gain` [NEW] (Lair Intel +1: a short motif on D and A, §17.9), `jingle_floor_clear` (the lair found) |
| Corruption | `stage_gong` [NEW] (stage change), `toll` (75 % warning at −10 dB, 90 % at −4 dB; three times for CORRUPTED) |
| Boss | `boss_roar_<boss>` [NEW] (`morvath`, `glacius`, `pyraxis`, `gleaming`; fallback DD `champion_roar`), `wing_beat`, `ward_hit`, `ward_break`, `structure_shatter`, `boss_manifest`, `conversion`, `fountain_scorch` [all NEW]; DD's `champion_roar` and `thunder` (Pyraxis wakes, §17.9); `boss_death` |
| Endings · reveal | `fanfare_bout` (boss slain), `jingle_victory`, `jingle_death`; CORRUPTED plays `toll` three times (§16.10) · `card_flip` [NEW] |
| Music, ambience | a track per shared biome; per boss a 6-layer track (stage n plays n layers) plus a fight layer while the boss hunts the hero; 2-s equal-power crossfades; −6 dB under jingles; ambience per biome, paused under exclusive windows and modals (DD). Stems and loops: §17 |

### 16.14 Juice priorities for the prototype

| Tier | Contents |
|---|---|
| **1: must-have** | replay feedback (hit-stop, trauma, flashes, recoil, numbers and word popups, world HP bars, hit squash); hover springs S1-S4 and S6-S13, S15 with the AA path and Interface motion; move, lunge, bump, projectile and blast tweens; dissolve deaths with family bursts; ≈ 20 bursts (sparks, blood, bone, dust, 6 elements, heal, level-up, chest, coins, XP orbs, shards); flights and count-ups; chest open, pile glow, Rare+ flare and chime, the Legendary beam; level-up pillar and jingle; the ability-unlock flight and toast; low-health heartbeat and vignette; stage moments, 75 / 90 % warnings and the corruption vignette; boss first sight, entrance, ki aura, structure shattered, gate opened, manifestation, WARDED ripple, boss bar, telegraphs; victory, death and corruption sequences; DD window motion; the Hunter's Curtain and all §16.12 menu motion [USER]; cues for all of it; sprite facing |
| **2** | obstacle springs (S5, needs instance drawing, §18); Pyraxis's raid shadow and landing; conversion effects; music stage and fight layers; biome ambience; blood droplets and pools (128-px decals); rarity glint and loot motes; the Random flip; idle bob; undead rising; the sidebar jolt (S14); remains fading |
| **3** | a light pass (torchlight, corruption darkening the ambient light); boss backdrops (DD `cosmos` and `giygas` shaders for The Gleaming Rift); biome weather particles (ash, snow, motes); DH's sprite trailing on moves (k 800 / c 40); numbers sized by damage (DH) |

### Built from

- **DD:** `scripts/ui/framework/ui_spring.gd`, `ui_motion.gd`, `ui_opening.gd`, `ui_sounds.gd`; `scripts/view/replay_player.gd`, `replay/visual_timings.gd`, `replay/replay_bursts.gd`, `replay/replay_cues.gd`, `entity_view.gd`, `camera_rig.gd`, `floating_text.gd`, `screen_fx.gd`, `flash_white.gdshader`; `scripts/view/fx/` (`pixel_burst.gd`, `loot_aura.gd`, `boss_ki.gd`, dissolve, wipe, vignette and glint shaders); `scripts/ui/hud/floor_banner.gd`, `heartbeat_loop.gd`; `scripts/ui/play/bout_fanfare.gd`; `scripts/game/audio.gd`; `tools/audio/retro_sfx.gd`. Research note `dd_arch_juice.md`.
- **DH:** `Assets/Scripts/Map/MapElementSprings.cs` (±0.8 × 150 °/s, −3 /s), `Assets/Prefabs/MapElements/MapElement.prefab` (150/10, 600/16) and `MapElementEntity.prefab` (hit squash), `Assets/Scripts/UI/Artifacts/ArtifactSlotUI.cs` (1.2 on 300/10, 75 °/s), `Assets/Plugins/AllIn1SpringsToolkit/Scripts/Utils/AllIn1SpringsToolkitSimpleButton.cs` (1.2, −10 /s), `Assets/Scripts/UI/Tooltip/Tooltip.cs` (+3 /s), `Assets/Scripts/Camera/CameraController.cs`, `Assets/Scripts/UI/MainMenu/MainMenuUI.cs`, `Assets/Scenes/Game.unity` (HUD panels). Research note `dh_ui_juice.md`.

### Decisions made here

- DH channels run DH's k / c at DH's own fixed 1/60-s step inside `UiSpring` (exact curves, interpolated for display); DD presets keep 1/240 s.
- Entity hover = a hidden tilt spring (150/10) driving the sprite's rotation (600/16), plus the scale spring; pivot at the sprite's foot; the hero is never hover-kicked; keyboard look and aim kick away from the hero.
- Obstacles spring at half kicks through per-cell instances (tier 2). Small HUD controls scale their content, not their frame.
- `MAX_LIVE` 128; per-channel kick caps; Calm = critical damping, half kicks, half target deltas; Off = no scale, rotation or slides.
- Hit squash: Feel's 6 Hz / ζ 0.4 as k 1,421 / c 30.2, −40 /s on x only, half under 10 % HP, none on ticks or WARDED hits, shown at its peak during the hit-stop.
- "Boss hit" class: 4 frames, trauma 0.65. Shake max 4 / 8 canvas px. World HP bars 60 × 6 canvas px. Particles 4-8 world px. Remains (a decal by family, never a corpse entity) dither away after 20 turns, or once 40 exist; §7.13, §11.12 and §17.7 follow this rule. Sprites face their last horizontal move.
- WARDED ripple, telegraph pulse, Cold Presence ring, raid shadow (§17.7's boss_1 silhouette ×3) and landing, the stage ripple and the corruption vignette as specified.
- Victory drains the corruption bar while turns to spare count up; the corruption ending runs 4.0 s with a 128-px portrait; the Random flip timeline; the [NEW] cues; the three tiers.
- The endings show §3's lines: the victory banner is the BossDef `victory_banner` (title and subtitle); CORRUPTED fades in "THE WORLD IS CORRUPTED", the BossDef `loss_line` as its subtitle and DH's "Too late! The world is already lost.", 0.2 s apart. "+N XP" popups show the XP as granted, after the hunt XP rate (§6.6).
- Cue ids are §17.9's, with its Armor spelling (`hit_armor`, `equip_armor`, `pickup_armor`). §16.13 hooks every new cue §17.9 lists (from `step_snow`, `step_ash`, `dash` and `leap` to `mimic_reveal`, `trade_open`, `fountain_scorch` and `boss_roar_<boss>`) and names no id outside it. `stage_gong` alone marks a stage change, so `toll` keeps meaning "time is running out": the 75 % and 90 % warnings, and three times for CORRUPTED; `fanfare_bout` plays for the victory and `jingle_record` for a completed quest.
- Menu motion follows your direction [USER]: DH springs everywhere, DH's panel swaps, the Hunter's Curtain (DH's slide wipe restyled), letter flight, staged and shared cards, DH popups; all tier 1 (§16.12, S16-S23).
- Pyraxis's final raid is the Wrathful one that never leaves: the 3rd, the 4th on Expert (§12.9).

### Open questions

1. **Hit squash strength (§20 Q35).** DH's squash narrows a sprite to 63 % of its width for 0.1 s on every hit; on detailed 128-px art it may read as too rubbery. Keep DH's value or halve the kick?
2. **Trees and rocks springing (§20 Q36).** "Spring effects when hovering over anything" suggests obstacles too, which needs per-cell instance drawing (§18). Wanted in v1, or entities only?
3. **Blood (§20 Q37).** DD's blood (droplets, pools, splatters; setting Full by default) needs new 128-px decals. Ship it in tier 2, and default it to Full or Light?
