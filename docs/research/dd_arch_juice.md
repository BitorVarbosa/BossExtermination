# DD architecture, tooling and game feel (juice): research note for Boss Extermination

Reader 1 of 12. Topic: how DailyDungeonGodot (DD) is built (layers, the record-then-replay model, seeded streams,
content, autoloads, scenes, saves, tests, tools), and everything it does for game feel (the "juice" and "juice2"
milestones 20 and 21, plus the boss-lair presentation of 2026-11-14). A few DyingHero (DH) facts are cross-checked
where the new game asks for DH's feel (the hover springs).

- DD root: `C:\Users\vitor\OneDrive\Documentos\Unity\DailyDungeonGodot` (read-only). Paths below are relative to it
  unless prefixed `DH:` (DyingHero `Assets/`) or `BE:` (BossExtermination).
- Code and data win over docs. Where the docs carry "as built" amendments, the as-built value is given.
- Read on 2026-11-23. DD state: port finished 2026-10-28, feature roadmap milestones 1 to 26 done, save schema 11.
- Docs that hold the rules quoted here: `docs/ARCHITECTURE.md` §1-§19 (structure), §39 (juice), §40 (more juice), §42
  (tall monsters), §46 (boss lairs); `docs/UI_DESIGN.md` §2 (resolution, layers), §8 (replay, timings, texts), §32
  (juice values), §33 (juice2 values), §34.4 and §39 (bosses); `docs/DECISIONS.md` T, P, JU, MJ; status notes
  `docs/status/juice_*.md`, `juice2_*.md`, `world_view.md`, `replay.md`, `core_util.md`, `test_gate.md`,
  `integration_*.md`, `tall_monsters.md`.

---

## 1. How it works in play (player-facing rules)

### 1.1 One action resolves a whole round; the screen replays it

- The player submits one turn action: move, bump (attack, open, use), cast, use an item, interact, wait.
- The core validates it first. A refused action costs nothing: its reason is shown (toast or log line), the control
  that asked shakes ±2 px (4 half-cycles of 0.04 s) and `ui_error` plays.
- An accepted action resolves the **entire round at once** (`TurnSystem.submit_player_action`):
  1. the player's action;
  2. every other actor in initiative order: start-of-turn tick (damage over time, decay), then decide, validate (an
     invalid decision becomes Wait), execute;
  3. the player's start-of-turn tick and regeneration;
  4. field of view, `round_index += 1`, `round_resolved(batch)`.
- Everything visible was recorded as `VisualEvent`s while it happened. The view replays them; the simulation never
  waits for an animation.
- How the replay plays a round (the "beat compiler", UI_DESIGN 8.1):
  - **Movement reads as one turn.** Every actor's first step joins one parallel move wave (0.12 s, SINE in-out).
  - **Attacks are short chained beats.** Lunge 0.06 s to the apex. The next attacker starts 0.05 s after the
    previous impact. Three melee attackers take 0.36 s.
  - **Casts:** a cast pulse (0.05 s), then the projectile flight (0.08 to 0.35 s), then the blast.
  - **Feedback never blocks.** Numbers, popups, flashes, shakes, HP bars, conditions and log lines play on each
    view's own channel at their beat.
  - **Cause before effect.** A burn tick never shows before the Fireball that set it burning.
  - **The hero's start-of-turn tick plays last**, as feedback, before input returns.
- **Input is never dropped** (DECISIONS P2):
  - During a replay one command is buffered (a newer one replaces it) and the replay fast-forwards ×2.5.
  - A held move key walks continuously at 10 cells per second (chained waves, LINEAR, no stop at cell centres).
  - Click-to-travel walks a path over explored cells, one round per step, fast-forwarded. It stops when a hostile
    comes into view, when the hero is hurt, when an item is seen, or on any key.
  - Run (Shift or Ctrl + direction) and Rest (Shift+R) work the same way.
- **Free commands are never gated:** inventory moves, windows, tooltips, hotbar edits and attribute planning act at
  once, even during a replay.
- **Skip to the end:** an aimed skill, look mode or the map finishes the replay at once, so targeting opens
  immediately.
- **Animation speed setting:** Normal ×1, Fast ×1.5, Instant. Instant applies each batch's end state at once and
  still spawns its numbers and appends its log lines.
- **Fog rule:** no number, popup or pickup text is drawn over something the fog hides, and unseen events are silent.
  The events are still emitted for the log.
- **Reconciliation:** after the last beat every view snaps to the simulation's state (a safety net; invisible when
  the tweens finished).

### 1.2 The screen

- Logical canvas: 960×540, drawn at an integer factor (a maximised 1080p window is ×2, 4K is ×4).
  - Aspect "expand": wider or taller windows show more map, never bigger widgets.
  - The UI fits down to 800×450.
- DCSS tiles: 32×32 px at 1:1. There is no zoom.
- A permanent 240-px sidebar sits on the right. The map area at 960×540 is 720×540, about 22.5×16.9 cells.
- The camera keeps the hero centred in the "free rect" (the map area minus docked windows):
  - clamped so no empty band shows; a small map is centred;
  - whole pixels;
  - never a frame behind the hero: the hero's walk tween emits `moved`, and the camera follows in the same frame;
  - eases 0.25 s (QUAD out) when the free rect changes, and 0.20 s after a blink (a jump of more than 48 px);
  - snaps on spawn and on a floor change.

### 1.3 The juice, as the player experiences it

**A. A blow lands** (`scripts/view/replay_player.gd`, `scripts/view/entity_view.gd`)

- The attacker lunges 11 px (8+8 px diagonally), above its victim (z 6). A swing sound plays at the lunge's start,
  chosen by weapon class (blade, blunt, light, bow, throw).
- At the apex:
  - **hit-stop:** the world freezes 2 frames (a crit 4, a kill 6, the hero's death 18; half when the hero's party
    takes no part);
  - **hit flash:** white for 0.08 s, or in the element's colour (fire #FF8A3D, cold #8FD3FF, poison #8BE36B, holy
    #F0CF7C);
  - **recoil:** the victim is knocked along the blow by a spring (2 px, a crit 3 px, the hero 1 px);
  - **enemy HP bar:** knocks 1 px (a crit 2) and shows a white loss ghost (hold 0.15 s, drain 0.30 s);
  - **number:** it pops with a spring hop and rises 16 px (a crit uses a bigger font, flashes its outline and rises
    32 px; on the hero the numbers take the danger red);
  - **particles:** thrown along the blow, by the victim's body: red blood (flesh, humanoids, big), green blood
    (insects), bone chips (undead), globs (jellies), sparks (constructs). A magic hit throws its element's particles
    instead;
  - **blood:** droplets scale with the share of HP lost, fly up to 1.5 cells, and land as lasting dots;
  - **sound:** the hit by body (or the spell's impact by element), plus a crit layer.
- When the hero is hit:
  - camera trauma (a shake: swarms tap 1 px, crits 2 px, the death 3 px);
  - a 3-px red dithered **damage band** on the screen edge facing the attacker (0.25 s);
  - `hurt_hero` when 10 % HP or more is lost in one hit;
  - the sidebar HP bar is knocked by the share lost (10-25 %: 1 px; 25-50 %: 2 px; 50 % or more: 3 px).
- Below 25 % HP a **heartbeat** plays every 0.9 s (every 0.6 s below 10 %). A red dithered edge vignette, 24 px
  deep, breathes with it.

**B. A kill**

- The death plays 0.10 s after the killing hit, with a white **kill flash** of 0.06 s.
- Then one of two endings:
  - **corpse:** a grey tint over 0.15 s, and a blood pool that spreads over 0.6 s with a gush along the killing blow;
  - **vanish:** a dithered **dissolve** over 0.30 s (Bayer 4×4, `void` edge) with a family death burst of 14 to 24
    particles (undead rise as wisps).
- The death sound is chosen by family: beast, humanoid, undead, slime, insect or big.
- "+N XP" pops 0.15 s after the death. XP orbs (3 to 8) fly to the XP bar, which fills with a tick.

**C. Casting**

- A **cast pulse** (0.05 s): a 2-px recoil away from the aim and a 40 % flash in the element's colour.
- A burst at the caster by element: embers, frost shards, lightning arcs, poison bubbles, holy motes, dark wisps or
  an arcane ring.
- The projectile flies at 18 cells/s, clamped to 0.08-0.35 s. Directional DCSS sprites pick their octant's frame; a
  single sprite turns to the nearest 45°.
- A **blast** on the area cells: the element colour, alpha 0.55 → 0 over 0.18 s, plus impact sprites and particles
  shared over the visible cells.
- Fire, lightning and holy **light the area** for 0.25 s.
- An area blast in view adds camera trauma 0.40.
- Cues: `cast_<element>` at the pulse and `impact_<element>` on arrival.

**D. Loot**

- **Chest:**
  - the bump is 6 px out (0.05 s) and back (0.07 s);
  - the lid pops (closed ↔ open in thirds of 0.12 s);
  - 8 sparkles in the best item's rarity colour and 4 gold ones;
  - the `chest_open` cue.
- **Ground piles (the "Diablo" aura):**
  - Uncommon and better piles glow with a dithered ellipse under them;
  - Rare and better also cast coloured light and throw rising motes;
  - a Rare+ pile seen for the first time flares: the glow springs in (BOUNCE), a ring of 12 motes bursts outward and
    a chime plays (Rare C–G 0.4 s, Epic C–E–G 0.6 s, Legendary C–E–G–C′ 0.9 s);
  - a Legendary also shoots up a 48-px beam over 0.3 s;
  - a hovered pile lifts 1 px.
- **Pickup:**
  - popups 0.12 s apart;
  - gold flies to the gold counter as spinning coins (2 + ⌈√gold⌉ of them, 3 to 12), and the counter counts up with
    rising-pitch ticks;
  - items fly as 16×16 icons to the Bag button, which knocks 2 px.
- **Rarity glint:** a 1-px diagonal sweep every 3 s (Legendary every 1.5 s) over Rare+ icons and piles.

**E. Progression**

- A level-up raises a 40-particle golden pillar over 0.8 s plus a 16-dot ring.
- "Level N!" rises 24 px over 1.4 s.
- `jingle_level_up` plays, with the music ducked 6 dB.
- The sidebar's level line hops 3 px.
- A new skill sparkles on its hotbar slot (0.5-s blink, for 3 s).
- When a cooldown ends, the icon hops and a white "ready" ping shows for 0.20 s.

**F. The interface**

- **Sounds:** every button hover plays `ui_hover` (−20 dB) and every press `ui_click`. Tabs, sliders, toggles and
  typing have their own cues.
- **Buttons:** the content drops 1 px while held.
- **Item icons on hover:** a HOP spring lifts the icon (0 −1 −2 −2 −1 px, then held at −1) over a 1-px shadow, and
  one glint sweep crosses it.
- **Windows:** open with a 0.08-s fade plus a SNAP spring from 4 px below. They close as a fading "picture" (0.06 s,
  sinking 2 px), so input is never blocked.
- **Dialogs** pop from 4 px. **Tab pages** slide 6 px from the tab's side.
- **Complex menus open in stages:** the frame, then sections 0.03 s apart, then rows 0.02 s apart. Nothing starts
  after 0.20 s, everything is settled by 0.35 s, and any key or click finishes the opening at once.
- **Screen switches** cross-fade 0.12 s. **Toasts** rise 6 px with a 1-px overshoot.
- **Counters** count up over 0.3 to 0.8 s.
- **Cursors:** 17 hardware cursors (16×16) that change with what a click would do. The attack cursor alternates with
  a glowing KILL frame every 0.4 s when the blow would kill.
- **Click ripple:** a ring grows 6 → 19 px over 0.25 s (red when refused).
- **Scene changes:** a dithered wipe out of the screen's centre (0.2 s out, 0.2 s in).

**G. World ambience**

- Dithered torchlight: the hero's light (5 cells), flickering wall torches (3.5 cells), the stairs' violet glow and a
  champion's halo.
- A 12 % dark edge shade on the map and the biome tint over the world.
- Ambient particles: an ember over each wall torch every 0.7 s, a mote over the stairs every 0.5 s.
- Music by biome family (6 synthesized tracks) and ambience loops (9).
- The hero's footsteps by floor family (stone or soft).
- The game falls silent when its window loses focus.

**H. Bosses** (DD's floor bosses; directly relevant to BE)

- **Banner on first sight:** "BOSS", the boss's name, then "Lv 50 · <powers>".
- **Entrance:** the boss fades in over 0.55 s while dropping 18 px into place, with a red flash, camera trauma 0.75,
  embers and dark wisps on its cell, a fire light and the champion's roar.
- **Ki aura:** slow flame tongues (2×2 px with a 1-px tail) and pale sparks rise from a ring hugging its silhouette,
  in the boss theme's colour. The sprite's rim glows and its light reaches twice a champion's, in the same colour.
- **Storm:** while the boss lives, lightning strikes a cell in view every 6 to 13 s:
  - a jagged bolt (0.22 s);
  - a pale-blue sheet over the map (28 %, fading over 0.35 s);
  - sparks;
  - thunder 0.35 s later.
- **Backdrop:** an optional animated shader ("giygas" or "cosmos") fills everything behind the map and the unexplored
  void, with a 12 % veil over the floor.
- **Death:** its own `boss_death` cue, trauma 0.90, a double burst of embers, a fire light and a 0.30-s hold.

**I. End of a run**

- **Hero death:**
  - a 0.30-s hold and trauma 0.90;
  - the screen darkens to 50 % over 0.8 s while `jingle_death` plays;
  - the summary fades in over 0.3 s;
  - any key after 0.4 s skips.
- **Leaving:** a 0.40-s fade, then `jingle_victory` (`jingle_daily` for a daily).
- **The summary sequence:**
  - lines appear 0.12 s apart and numbers count up;
  - records and feats land as stamps (a 2-px drop, dust and `ui_stamp`);
  - a won daily rains 60 confetti in 2 waves.

**J. A won Colosseum bout** (a dropped feature, reusable as "boss defeated")

| t (s) | What happens |
|---|---|
| 0.00 | The last kill holds 0.30 s. |
| 0.30 | The crowd ambience swells +6 dB for 3 s; 3 waves of 30 petals rain 0.4 s apart; `crowd_roar` plays. |
| 0.35 | The fighters hop 3 px twice, 0.45 s apart. |
| 0.45 | The banner drops 6 px (BOUNCE) with `fanfare_bout`. |
| 0.50 | VICTORY lands as a stamp, then a shine crosses it (from 0.60 s, over 0.6 s). |
| 0.80 | The purse counts up from 0 over 0.5 s. |
| 1.00 | Coins land around the hero. |
| 3.00 | The win is claimed and the summary opens. Skippable from 0.6 s. |

### 1.4 Every effect has an off switch or a still form

| Setting (key) | Values (default) | What it does |
|---|---|---|
| Screen shake (`interface/screen_shake`) | Off, Gentle, **Full** | Trauma shake maximum: 2 px Gentle, 4 px Full. |
| Hit pause (`gameplay/hit_pause`) | **on**, off | The hit-stop. |
| Particles (`interface/particles`) | Off, Reduced, **Full** | Reduced halves the counts and drops ambient bursts. Off also cancels the flights to the HUD (the values show at once). |
| Dungeon light (`interface/light`) | Off, Soft, **Full** | Soft: nothing in view darkens and the lights are at 60 %. |
| Interface motion (`interface/motion`) | Off, Calm, **Full** | Calm: no overshoot (ζ = 1) and half kicks. Off: fades only. |
| Blood (`interface/blood`) | Off, Light, **Full** | Light is milestone 20's blood. |
| Reduce flashing (`interface/reduce_flashing`) | **off**, on | No white flashes (a 1-px danger outline instead); pulses, glints and flickers held still. |
| Animation speed (`gameplay/animation_speed`) | **Normal 1.0**, Fast 1.5, Instant 0 | Instant turns every replay effect off. |
| Volumes (`audio/*`) | Master **80**, Effects **70**, Interface **50**, Music **80**, Ambience **70** (%) | Plus Mute in background (**on**). |

### 1.5 Scene flow

`scenes/boot/boot.tscn` → `scenes/menu/main_menu.tscn` → `scenes/dungeon/dungeon.tscn` → back to the menu, which
shows the run summary.

- **Boot:** a splash; load and validate the content (DB); queue the save notices; start the date lookup; show for at
  least 0.6 s (a key skips after loading); hand over to `App.go_to_menu()`.
- **App** (autoload) carries a `RunSelection` into the dungeon and a `RunResult` back. Scene changes are guarded (a
  second `start_run` during a change is ignored; a return to the menu is queued).
- `dungeon.tscn` also runs alone (F6) with `App.dev_selection()` (seed 12345, a scratch profile that never saves).

---

## 2. Data & numbers

### 2.1 Engine and project settings (`project.godot`, `default_bus_layout.tres`)

| Setting | Value |
|---|---|
| `config/features` | `PackedStringArray("4.7", "GL Compatibility")`; CLAUDE.md: Godot **4.7.2** Steam edition, GDScript only, no .NET |
| `run/main_scene` | `res://scenes/boot/boot.tscn` |
| `config/use_custom_user_dir` / `custom_user_dir_name` | true / `"DailyDungeon"` (so `user://` is `%APPDATA%\DailyDungeon`) |
| `boot_splash/bg_color`, `default_clear_color` | `Color(0.047, 0.043, 0.063)` = `#0C0B10` (`UiPalette.VOID`), `boot_splash/show_image=false` |
| `display/window/size/viewport_width × height` | 960 × 540 |
| `window/size/mode` | 2 (maximised); `window_width_override` × `height_override` 1600 × 900 |
| `window/stretch/mode`, `aspect`, `scale_mode` | `canvas_items`, `expand`, `integer` (DisplayScale sets the factor itself, §2.5) |
| `rendering/renderer/rendering_method` (+ `.mobile`) | `gl_compatibility` |
| `rendering/textures/canvas_textures/default_texture_filter` | 0 (Nearest) |
| `rendering/2d/snap/snap_2d_transforms_to_pixel`, `snap_2d_vertices_to_pixel` | true, true |
| `gui/fonts/dynamic_fonts/use_oversampling` | false (pixel fonts are rasterised at 1× and enlarged by the integer factor) |
| `gui/theme/custom` | `res://ui/theme/game_theme.tres` (generated by `tools/build_theme.gd`, 327 KB) |
| `ui_accept` | Enter and keypad Enter only (Space removed, so spamming Wait never confirms a dialog) |
| Font import settings | antialiasing 0, hinting 0, subpixel 0, oversampling 1.0, no mipmaps, no MSDF, no system fallback |
| Audio buses | Master (AudioEffectHardLimiter, ceiling −0.3 dB) → Effects (limiter, −1 dB), Interface, Music, Ambience. Audio adds 8 pan buses `EffectsPan-4` to `EffectsPan+4` under Effects at start |
| InputMap | 69 actions (`tools/dev/write_project_input.gd` regenerates it). Moves: arrows + Home/PgUp/End/PgDn, numpad, vi keys (h j k l y u b n). Wait: `.`, KP5, Space. Interact E, pick up G/`,`, look X, inspect V, hotbar 1-9, assign Ctrl+1-9, bag I, character C, skills S, map M, messages P, help F1/`?`, danger map F, fullscreen F11/Alt+Enter, cycle target Tab |

**The user's Godot install** (`C:\Program Files (x86)\Steam\steamapps\common\Godot Engine`, listed, nothing run):

- `godot.windows.opt.tools.64.exe` (180,860,936 bytes, 2026-10-25): an **x86_64** editor. It runs emulated: this
  machine is **Windows 11 ARM64** (Snapdragon X X126100, **Adreno X1-45** GPU). DD notes about 220 s per export
  because of the emulation.
- `CHANGELOG.md` top entry: "4.7.2 - 2026-08-17".
- `._sc_`: self-contained mode, so the editor's data lives in `editor_data/`:
  - `editor_settings-4.7.tres`;
  - `export_templates/4.7.2.stable/`: Windows x86_64, x86_32 and arm64 (debug and release, plus console wrappers),
    Linux, macOS, Android, iOS and Web;
  - `projects.cfg`: DailyDungeonGodot, UltraCrack, CardPlayGodot, 2048Godot.
- Also present: `steam_api64.dll` (2026-11-21) and its `.bak`, `EmptySteamDepot/`, licences, logos.
- DD's export presets (`export_presets.cfg`):
  - "Windows Desktop" (x86_64) and "Windows Desktop ARM64";
  - embedded PCK, `script_export_mode=2` (compressed tokens);
  - exclude filter `tests/*, tools/*, docs/*, reference/*, builds/*, *.md`.
- `PORT_STATUS.md`: the GL Compatibility renderer works on this Adreno (D3D12 through Mesa).

### 2.2 Autoloads (`project.godot` [autoload], in load order)

| Autoload | Script | Lines | Role |
|---|---|---|---|
| `DB` | `scripts/game/db.gd` | 1,078 | Loads `data/config/game_config.tres` plus every Definition under `res://data` (`ResourceLoader.list_directory`, works in exports); indexes by id; validates loudly (empty or duplicate id, file not named after id, missing texture, bad values, glyphs the fonts cannot draw). API: `get_def(id)`, `item(id)`, `skill(id)`, `all(type_name)` (cached, sorted by id), `errors()` |
| `Settings` | `scripts/game/settings.gd` | 677 | `user://settings.cfg` (ConfigFile). `get_value`/`set_value`, `changed(key)`, DEFAULTS and LIMITS (type-coerced and clamped), InputMap overrides stored as plain dicts, window offsets per canvas size, one-time tips, migration of old keys |
| `DisplayScale` | `scripts/game/display_scale.gd` | 224 | The integer factor (§2.5), `scale_changed(factor)`, window-mode changes that never shrink the UI |
| `SaveManager` | `scripts/game/save_manager.gd` | 989 | Owns `user://saves/save.json` through `SaveService` (pure, over `FileStore`): profiles, shared stash, run marker. **Dropped in BE** |
| `TimeService` | `scripts/game/time_service.gd` | 233 | Fetches today's date by HTTP HEAD (dailies). **Dropped** |
| `App` | `scripts/game/app.gd` | 360 | Scene flow and fades (§1.5) |
| `Audio` | `scripts/game/audio.gd` | 952 | Named cues, buses, voices, pan, music and ambience channels (§2.16) |
| `Overlay` | `scenes/ui/overlay/overlay.tscn` + `scripts/ui/framework/overlay.gd` | 762 | Tooltips (layer 30), context menus (40), modal stack (50), toasts (60), cursor, drag ghost and hint chip (70) |

### 2.3 Canvas layers and z order (UI_DESIGN 2.4, ARCHITECTURE §17-§19, §39-§40, §42, §46)

| Layer | Owner | Contents |
|---|---|---|
| −1 | `BossBackdrop.BACK_LAYER` | A boss's animated backdrop behind the world |
| 0 (World) | `DungeonView` | Children in order, with their z inside World: <br>• `Terrain` (z 0) <br>• `Blood` (z 0) <br>• `Entities`: `LootAura` (first child, z 0), `LootBursts`, `AuraBursts`, then the entity views by category: feature 0, trap 0, corpse 1, pile 2, prop 3, actor 4, hero 5, lunging 6 (a tall drawing's upper half +2) <br>• `BloodBursts` (z 8) <br>• `Light` (z 9) <br>• `Fog` (z 10) <br>• boss veil (z 150), boss storm bolt (z 200) <br>• `BiomeTint` (CanvasModulate) and `Camera` |
| 1, `follow_viewport_enabled` | `%Overlays` | `CellOverlays` (fills, enemy bars z 0, marks z 5, labels z 10), `PartyMarks`, `EntityBars`, `Fx` z 20 (floating texts, projectiles, `%Bursts`) |
| 1 | `%ScreenFx` | Damage band, low-HP vignette, edge shade (one ColorRect with `vignette.gdshader`) |
| 2 | `%VoidCurtain` | Floor-change curtain (`screen_wipe`) |
| 10 | HUD | Sidebar and map-area HUD |
| 11 | `PixelBurst.FLIGHT_LAYER` | Coins, orbs and icons flying to the HUD |
| 20 | Windows | Character, Inspect, Messages |
| 25 | `Curtain` | Death darkening and leave fade |
| 30, 40, 50, 60, 70 | Overlay | Tooltips, context menus, modal, toasts, cursor |
| 120 | Save editor | Debug builds only (F12) |
| 128 | App `FadeLayer` | Scene-change wipe |

- Every UI CanvasLayer root is a full-rect Control with mouse IGNORE.
- In the dungeon the HUD and window controls use `FOCUS_NONE`; one `InputRouter` (the scene's last child) owns the
  priorities.

### 2.4 Tall sprites (milestone 23; DECISIONS TM; `docs/status/tall_monsters.md`)

- DD has **no y-sort**. Draw order is a fixed z per category (§2.3).
- A tall DCSS monster (a 32×64 drawing split into `_top` and `_bottom` halves) stands on **one** cell:
  - its lower half is the `%Body` Sprite2D on its cell;
  - its upper half is `%Head`, a child of `%Body` at (0, −32), z +2 (`EntityView.HEAD_Z`);
  - so a creature's head (4+2 = 6) covers the hero (5) and anything in the cell above, a corpse's head (3) stays
    under the living, and a lunging head (8) stays under the light (9) and the fog (10);
  - the head shares the body's material, so flashes, outlines, tints and dissolves cover both halves.
- The mouse reads only the body's cell. Bars, badges, texts and tooltips stay anchored on the body cell.
- Planned, not built: fade the upper half when something stands behind it (TM7).

### 2.5 DisplayScale (pixel-perfect integer scaling)

```
BASE_SIZE = (960, 540); MIN_LOGICAL_SIZE = (800, 450)
factor = clamp(ui_scale > 0 ? ui_scale : round(min(W/960, H/540)), 1, max(1, floor(min(W/800, H/450))))
content_scale_size = (floor(W/factor), floor(H/factor)); stretch = INTEGER, aspect = EXPAND, mode = CANVAS_ITEMS
```

| Window | Factor | Canvas |
|---|---|---|
| 1920×1080 | 2 | 960×540 |
| 1920×1009 (maximised) | 2 | 960×504 |
| 1600×900 | 2 | 800×450 |
| 1440×900 | 1 | 1440×900 |
| 2560×1440 | 3 | 853×480 |
| 3840×2160 | 4 | 960×540 |

- `root.min_size` = 800×450.
- A window-mode change holds the factor until the window keeps its size for 2 frames (`SETTLE_FRAMES`, at most 30),
  then fits a normal window to `factor × 960×540`.
- `refresh()` is connected **deferred** to `size_changed`. A direct change re-entered the viewport update and offset
  every click after a resize.
- The UI-scale setting `video/ui_scale` goes 0 (auto) to 8.

### 2.6 VisualEvent, VisualRecorder, VisualBatch (`scripts/core/visual/`, 702 lines)

**Kinds** (`Enums.VisualKind`, 23, append-only): `MOVE`, `LUNGE`, `PROJECTILE`, `TELEPORT`, `NUMBER`, `POPUP`,
`SHAKE`, `FLASH`, `DEATH`, `SPAWN`, `DESPAWN`, `ATTACH`, `DETACH`, `HP`, `MANA`, `CONDITIONS`, `OPEN`, `PICKUP`,
`LOG`, `LEVEL_UP`, `CAST`, `TERRAIN` (terrain redrawn, e.g. a carved room), `IMPACT` (a skill's area cells).

**VisualEvent fields:**

| Field | Meaning by kind |
|---|---|
| `kind` | One of the kinds above |
| `entity_id` | The subject. Stable per-run ids, never reused, so a beat can never hit the wrong view |
| `target_id` | The bumped entity, a pickup's source, or the entity a CAST picked |
| `from`, `to` | Cells. SHAKE: the blow's direction from `from` to `to` |
| `amount` | NUMBER: the value. HP/MANA: the current value |
| `int_value` | crit flag, corpse flag, the max, the count, the level |
| `tag` | element id, projectile tag, attachment id, log tone, skill id, or `BUMP_TAG` |
| `text` | POPUP, LOG and PICKUP text; NUMBER: the "+" prefix of a heal |
| `color` | Colour of the number, popup or flash |
| `texture` | Projectile sprite or pickup icon |
| `impacts: Array[VisualEvent]` | Feedback nested in LUNGE/PROJECTILE, played at the apex or on arrival |
| `cells` | IMPACT: the area's cells |
| `maximum` | HP/MANA exact maximum |
| `weapon_class`, `body`, `element`, `def_id` | Sound and particle facts added by milestone 20 (`VisualFacts`). Bodies: `flesh`, `humanoid`, `armour`, `bone`, `soft`, `insect`, `big` |
| `boss` | Set on a boss's DEATH and its first-sight LOG line |

- Static constructors exist per kind (`VisualEvent.move(id, from, to)`, `.number(...)`, `.log_line(line, tone)`...).
- Log tones: `combat`, `loot`, `info`, `danger`, `progress`.

**VisualRecorder** (owned by RunSession): `begin_round()`, `begin_turn(actor_id)`, `emit(ev)`,
`begin_cast()`/`end_cast()` (a stack, always balanced), `set_carrier(motion_ev)` (later emits nest into its impacts),
`mark_floor_changed()`, `take_batch()`.

**VisualBatch:** `round_index`, `floor_index`, `events`, `floor_changed`, `floor_change_at`, `turn_bounds` and
`turn_actors` (turn 0 = the hero; then each actor; last the hero's tick). Also `flattened()` and `turn_events(t)`.

### 2.7 Determinism: SeededRng and SeedService (`scripts/core/util/`)

**SeededRng:**

- xorshift32 with shifts 13, 17 and 5, masked to uint32. A zero seed becomes `0x9E3779B9`.
- `next_float()` = (u >> 8) / 2^24.
- `next_int(min, max_excl)` = min + u % (max − min). No draw when max ≤ min.
- `chance(p)` draws nothing when p ≤ 0 or p ≥ 1.
- `pick_weighted(weights)`: one draw, strict cumulative compare (a zero weight is never picked), uniform when the
  total is 0.
- `get_state()` lets tests prove that nothing was drawn.

**SeedService:**

- `stream(name)` = `SeededRng(FNV-1a32(run seed as one uint32 word, then each UTF-16 unit of the name))`.
- FNV offset basis 2166136261, prime 16777619. A zero hash becomes `0x9E3779B9`.
- Every call returns a fresh stream.
- Stream names in DD:
  - per floor: `generation:<f>`, `spawn:<f>`, `loot:<f>`, `props:<f>`, `quality:<f>`, `encounter:<f>`,
    `champion:<f>`, `dressing:<f>`, `trap:<f>`;
  - biomes: `biome`, `biome.f<f>.r<room>`, `biome.s<n>`;
  - per run: `combat`, `dodge`, `box`.

**Rules:**

- Gameplay draws only from named streams. The draw order inside a consumer is documented and pinned by golden tests.
- Presentation randomness (shake, particles, flicker, ki, storm) uses its own **unseeded** `RandomNumberGenerator`,
  or a cell hash (terrain variants), and never feeds back into the simulation.
- Iteration order matters: `EntityRegistry.live()` is in registration order; `Dir8.ALL8` = E, NE, N, NW, W, SW, S,
  SE; no Dictionary-key iteration feeds gameplay unless the keys were inserted in a deterministic order.

### 2.8 Replay timings (`scripts/view/replay/visual_timings.gd`, a Resource whose exported defaults are the binding table)

Speed rules:

- `scaled(s) = max(s / (anim_speed × (2.5 if fast-forward)), 0.03)`. Instant gives 0.
- A chained batch always plays ×2.5, never ×6.25.
- Floating texts keep their natural pace under fast-forward.

| Row | Value | Row | Value |
|---|---|---|---|
| `move_wave` | 0.12 s, SINE in-out | `move_wave_chained` | 0.25 s (÷2.5 = 0.10 s/cell), LINEAR |
| `lunge_out` | 0.06 s, QUAD out | `lunge_distance` / `_diagonal` | 11 px / 8 px per axis |
| `lunge_return` | 0.08 s, QUAD in | `next_attacker_delay` | 0.05 s |
| `bump_out` / `bump_distance` / `bump_back` | 0.05 s / 6 px / 0.07 s | `cast_pulse` / `cast_recoil` / `cast_flash_alpha` | 0.05 s / 2 px / 0.40 |
| `projectile_speed` | 576 px/s (18 cells/s), clamp 0.08-0.35 s | `blast_burst` / `blast_alpha` | 0.18 s / 0.55 |
| `self_cast` / `_blocking` / `_aura_at` | 0.12 / 0.06 / 0.05 s | `blink_out` / `blink_in` | 0.08 / 0.08 s |
| `spawn_fade` / `spawn_drop` | 0.15 s / 2 px | `despawn_fade` | 0.10 s |
| `hit_flash` | 0.08 s | `shake_step` / `shake_offsets` / `crit_shake_offsets` | 0.03 s / [2, −2, 1, 0] / [3, −3, 1, 0] px (ticks only, since the springs) |
| `death_delay` / `corpse_tint` | 0.10 / 0.15 s | `bar_ghost_hold` / `bar_ghost_drain` | 0.15 / 0.30 s |
| `aura_fade` | 0.12 s | `number_rise` / `_time` / `number_hold` / `number_fade` | 16 px / 0.60 s, CUBIC out / 0.10 / 0.25 s |
| `crit_rise` / `_time` / `crit_hold` / `crit_fade` | 32 px / 0.70 / 0.15 / 0.25 s | `crit_text_flash` | 0.06 s |
| `condition_popup_delay` / `_lift` | 0.10 s / 12 px | `text_stack_window` / `_lift` / `_lift_crit` | 0.25 s / 12 / 20 px |
| `max_texts_per_entity` | 4 | `alert_hold` / `alert_fade` ("!", "?") | 0.40 / 0.20 s |
| `pickup_stagger` | 0.12 s | `xp_popup_delay` | 0.15 s |
| `level_up_rise` / `level_up_time` | 24 px / 1.4 s | `tick_number_gap` | 0.10 s |
| `fog_fade` / `view_fade` | 0.12 / 0.12 s | `floor_fade_out` / `floor_fade_in` | 0.20 / 0.25 s |
| `leave_fade` | 0.40 s | `death_darken` / `_alpha` / `summary_fade_in` / `death_skip_after` | 0.8 s / 0.5 / 0.3 s / 0.4 s |
| `camera_framing` / `camera_blink` | 0.25 / 0.20 s | `fast_forward` / `min_duration` | 2.5 / 0.03 s |
| `hit_stop_hit` / `_crit` / `_kill` / `_death` | 0.04 / 0.08 / 0.10 / 0.30 s | `hit_stop_frame` | 1/60 s |
| `trauma_hit` / `_crit` / `_blast` / `_roar` / `_death` | **0.30** / 0.65 / **0.40** / 0.75 / 0.90 | `trauma_decay` | 1.8 per s |
| `shake_gentle` / `shake_full` | 2 / 4 px | `recoil_distance` / `_crit` / `_hero` | 2 / 3 / 1 px |
| `recoil_out` / `recoil_back` | 0.04 / 0.08 s (only whether it plays, since the springs) | `kill_flash` / `dissolve` | 0.06 / 0.30 s |
| `number_pop` / `crit_shake` / `crit_shake_time` | 2 px / 1 px / 0.12 s (the pop is now a spring) | `heal_rise_time` | 0.90 s |
| `damage_band` / `_depth` | 0.25 s / 3 px | `vignette_depth` | 24 px |
| `door_shake` / `_time` | 1 px / 0.08 s | `chest_pop` | 0.12 s |
| `stairs_sink` / `_depth` | 0.30 s / 4 px | `boss_entrance` / `_drop` | 0.55 s / 18 px |
| `cast_light` / `cast_light_reach` | 0.25 s / 2.0 cells | `pool_spread` | 0.6 s |
| `hit_stop_finale` | 0.30 s | `victory_*` | crowd 0.30, swell 6 dB/3 s, petals 3 waves 0.4 s apart, hops 0.35 (gap 0.45, party +0.08), banner 0.45, stamp 0.50, skip after 0.6, shine 0.60/0.6, purse 0.80/0.5, coins 1.00, claim 3.0, short form 1.4 s |

`hit_stop_seconds(s, party, speed, ff)`:

- ×0.5 when the party has no part, or at Fast (never a quarter);
- ÷2.5 while fast-forwarding;
- floored to whole 1/60-s frames.

So a hit holds 2 frames, a crit 4, a kill 6, the hero's death 18, another's hit 1, and a plain hit under a buffered
command holds 0.

- One hold per beat (the longest of its impacts). Only hits and kills the player sees hold; ticks never do.
- The hold freezes entity views, missiles, world springs and world particles. The camera shake, floating texts, fog,
  screen effects and HUD flights keep going.

### 2.9 Camera trauma (`scripts/view/camera_rig.gd`, 317 lines)

- Trauma adds up, capped at 1. It decays at 1.8 per second.
- The offset is trauma² × max (Gentle 2 px, Full 4 px), resampled every 1/30 s (`SHAKE_SAMPLE`).
- The direction is random plus the blow's direction (`SHAKE_BIAS` 1), so it stays within 90° of the blow. Whole
  pixels.
- The rig's own unseeded RNG.
- `kick(direction)` is a thin wrapper that adds `trauma_crit`.

Values after tuning (`docs/status/juice_tune.md`):

| Event | Trauma | Shake at Full |
|---|---|---|
| A single plain hit on the hero | 0.30 | Nothing (0.36 px rounds away) |
| 2-4 hits in one enemy phase | 0.30 each, summed | 1 px |
| An enemy area spell that also hits the hero | blast + hit | 2 px |
| A crit on the hero | 0.65 | 2 px |
| The hero's death | 0.90 | 3 px |
| A crit by an area spell | | 4 px (the maximum) |

### 2.10 Springs (`scripts/ui/framework/ui_spring.gd`, 421 lines; UI_DESIGN 33.2; DECISIONS MJ3, MJ6)

**The model:** x'' = −k (x − target) − c·x', with k = (2πf)² and c = 2ζ·2πf.

- Semi-implicit Euler in **fixed 1/240-s steps**, so every frame rate draws the same curve. A frame's n steps are one
  cached transition matrix (`MAX_STEPS` 16).
- The drawn offset is rounded to **whole canvas pixels**.
- A kick **adds** velocity, capped at `MAX_KICK` 300 px/s, so two quick hits knock harder.
- One spring per item and channel, kept in the item's metadata (`UiSpring.of(item, channel, preset, clock, apply)`).
- One driver steps every live spring each frame (`SceneTree.process_frame`): at most `MAX_LIVE` 64 (a 65th settles
  the oldest). A spring at rest (swing bound < `REST` 0.45 px) is dropped.

| Preset | f | ζ | Frames at 60 fps (px, as drawn) | Used for |
|---|---|---|---|---|
| SNAP | 10 Hz | 0.45 | From 4: 4 2 0 −1 0 (0.15 s). From 6: 6 3 0 −1 −1 0 | Windows, dialogs, tab pages, the menu pointer |
| HOP | 7 Hz | 0.40 | Lift kick 90 px/s toward −1: 0 −1 −2 −2 −1, then held at −1 (`HOP_LIFT` 1). Hop kick 150: 0 −2 −2 −1 0. Strong 300: 0 −3 −3 −2 −1 0 1 1 0 | Hovers, numbers, cooldown-ready hop, the gold counter |
| KNOCK | 9 Hz | 0.35 | Kicks 90/180/300 px/s → 1 px: 0 1 1 0; 2 px: 0 2 1 0; 3 px: 0 3 2 1 −1 −1 0 (0.20 s) | Recoil, bars, slots taking a drop, the Bag button |
| BOUNCE | 7 Hz | 0.35 | From 8: 8 6 2 −1 −2 −2 −1 0 1 1 0 (0.28 s) | Arrivals from 6-8 px (cards, the loot flare) |

**Clocks:**

- `CLOCK_UI` follows the Interface motion setting: Calm = ζ 1 and half kicks (`CALM_KICK` 0.5); Off = no offset.
- `CLOCK_WORLD` runs on the replay's clock: held by the hit-stop (`world_held`); `world_rate` = 1.5 at Fast and 0 at
  Instant.

**Rules:**

- Springs move **only the drawing**: `UiMotion.set_visual_offset` sets the canvas item's transform through the
  RenderingServer, re-applied at `frame_pre_draw`. A click target, a layout or input is never moved or delayed.
- DD forbids **scaling and squash**: at 32 px a ×1.0625 scale doubles one texel row. Only 3 px or more of motion
  visibly bounces (KNOCK 2 rounds to 0 2 1 0).

Sites (UI_DESIGN 33.2):

- item icons on hover (HOP + 1-px shadow + glint);
- piles hovered on the map (HOP, world clock);
- slot drop (KNOCK 2);
- hotbar use (KNOCK 2) and cooldown end (HOP kick);
- PixelButton key cap and HUD buttons on hover (HOP);
- the main-menu pointer (SNAP from 4);
- the Bag button as an item lands (KNOCK 2);
- the gold counter (HOP kick);
- the level line (KNOCK up 3);
- the HP bar by loss share (KNOCK 1/2/3);
- enemy bars (1, crit 2);
- numbers (hop 150, crit 300);
- recoil (2, crit 3, hero 1);
- windows and dialogs (SNAP 4); tab pages (SNAP 6).

**Performance:** about 3 µs per spring in GDScript (64 live: 0.19 ms). A busy melee frame has at most 5 live.

**DH's springs, for comparison** (the user wants "DH's spring effects when hovering"):

- DH uses `DH:Plugins/AllIn1SpringsToolkit`: per-frame semi-implicit Euler with force k and drag c
  (`SpringLogic.cs`). The default is k = 150, c = 10, so ω = 12.25 rad/s, **f ≈ 1.95 Hz, ζ ≈ 0.41**: a slower,
  rubbery spring.
- `DH:Prefabs/MapElements/MapElement.prefab`:
  - the icon: position k 800 / c 40 (f ≈ 4.5 Hz, ζ ≈ 0.71), scale k 150 / c 10, rotation k 600 / c 16 (f ≈ 3.9 Hz,
    ζ ≈ 0.33);
  - the background: all k 150 / c 10.
- `DH:Scripts/Map/MapElementSprings.cs`, on mouse enter:
  - `_iconTransformSpring.AddVelocityScale(Vector2.one * -3)`: a squash, then a rebound;
  - `_backgroundTransformSpring.AddVelocityRotation(±0.8 on z)`: a wobble that leans toward the cursor's side (toolkit
    units).
- `ArtifactSlotUI` hover: rotation kick 0.5 and target scale 1.2 (back to 1 on exit).
- `Tooltip`: scale velocity +3 on show.
- `MainMenuUI`: anchored-position springs slide the panels in.
- `CameraController`: the orthographic size springs from 2× to 1× at game start (a zoom-in).
- **DH's feel is scale and rotation; DD's is whole-pixel translation.**

### 2.11 UI motion constants (`scripts/ui/framework/ui_motion.gd` 908 lines, `ui_opening.gd` 695 lines)

**UiMotion:**

- Windows: `WINDOW_OPEN` 0.08, `WINDOW_RISE` 4, `WINDOW_CLOSE` 0.06, `WINDOW_SINK` 2.
- Dialogs: `DIALOG_POP` 0.08, `DIALOG_RISE` 4. Screens: `SCREEN_FADE` 0.12. Tabs: `TAB_SLIDE` 0.08, `TAB_PIXELS` 6.
- First boot: `BOOT_PIXELS` 6, `BOOT_STAGGER` 0.03, `BOOT_SLIDE` 0.12.
- Press and bumps: `PRESS_PIXELS` 1, `BUMP_PIXELS` 1, `BUMP_HOLD` 0.08, `JOLT_PIXELS` 1.
- Rejection shake: `SHAKE_PIXELS` 2, `SHAKE_STEP` 0.04. Caret: `CARET_BLINK` 0.6.
- Counters: `COUNT_MIN` 0.3, `COUNT_MAX` 0.8, `COUNT_PITCH_RISE` 0.4 (ticks ×1.0 → ×1.4).
- Glints: `GLINT_PERIOD` 3, `GLINT_PERIOD_LEGENDARY` 1.5, `GLINT_SWEEP` 0.35. Logo: `LOGO_SHINE_PERIOD` 8,
  `LOGO_SHINE_SWEEP` 0.9.
- Hover icon: `ICON_SHADOW_ALPHA` 0.5, `HOVER_GLINT` 0.35.
- Helpers: `set_visual_offset`, `slide_in`, `spring_in`, `knock`, `hop`, `hover_icon`, `count_up(label, from, to,
  duration, format)`, `vanish(control, ...)` (a GPU-copied picture fades while the control is already hidden; 5.5 ms
  per window close), `press`, `jolt`, `bump`, `slide_page`, `open_staged`, `cascade`.
- `motion_held` (screenshots hold motion still); `clock` (Movie Maker captures).

**UiOpening (staged menus):**

- `STAGE_FADE` 0.08, `STAGE_RISE` 4, `FIRST_SECTION` 0.04, `SECTION_GAP` 0.03, `ROW_GAP` 0.02.
- Caps: `CAP_MENU` 0.20 / `SETTLED_MENU` 0.35; `CAP_WINDOW` 0.10 / `SETTLED_WINDOW` 0.25.
- `BOUNCE_PIXELS` 6, `MAX_ITEMS` 40, `MAX_TICK` 0.05.
- The first key, click or wheel tick finishes the opening. A window reopened within 1.5 s (`REOPEN_QUICK`) opens with
  its frame only.

**Other UI timings** (UI_DESIGN 8.4):

- Tooltips: delay 0.40 s (setting 0.20/0.80), 0 s within 0.30 s of the last hide; keyboard tooltips are instant.
- Toasts: in 0.12 s (6-px rise, BACK out), out 0.30 s.
- Floor banner: in 0.20 s, hold 1.20 s, out 0.40 s; its letters reveal over 0.3 s.
- HP ghost: hold 0.20 s, then shrinks over 0.40 s. XP bar fill: 0.30 s. Cooldown ready ping: 0.20 s.
- New-skill sparkle: blinks every 0.5 s for 3.0 s. Hold-to-confirm: 1.0 s. Dialog confirm grace: 0.25 s.

### 2.12 Particles (`scripts/view/fx/pixel_burst.gd` 761 lines, `burst_def.gd` 102 lines, `data/fx/bursts/*.tres` 51 files)

**How particles are drawn:**

- Every particle is a `draw_rect` square of 1 or 2 canvas px on whole pixels: opaque, unblended, palette colours.
  CPU/GPUParticles2D were rejected because they blur sub-pixel positions under integer scaling.
- `BUDGET` 600 live particles: a new burst is trimmed, never the oldest.
- Reduced = half the count (rounded up, at least 1) and no `ambient` bursts. Off = none.
- A crit throws ×1.5, a damage-over-time tick ×0.5. An area burst gives each visible cell its share of 3 bursts.
- Flights to the HUD:
  - `FLIGHT_STAGGER` 0.03 s between particles, `FLIGHT_TIME` 0.35-0.55 s;
  - a QUAD-in curve that first lifts 20 px (`FLIGHT_LIFT`) and pushes out;
  - `ICON_SIZE` 16;
  - drawn on CanvasLayer 11;
  - `on_landed` is called at the first landing.

**BurstDef fields:**

- Basics: `id`, `count` (Vector2i), `size` (1-2), `speed`, `angle` (degrees, 0 = east, −90 = north), `spread`,
  `gravity`, `drag`, `life`, `colors` (stepped over life, no blending).
- Motion: `rises`, `homing`, `ground`, `flicker`, `wobble`, `pick_colors`, `ambient`, `keep_angle`.
- Shape: `shape` (`square`, `plus`, `arc`, `bubble`, `coin`, `icon`, `petal`, `disc`, `wisp`).
- Emission: `emit_shape` (`point`, `ring`, `column`, `rim`), `squash`, `radius`, `duration`, `offset`.
- Floor physics (milestone 21): `floor_lines`, `floor_plane`, `pop`, `stains`, `shadow`.

| Burst | Count | Size | Speed px/s | Gravity / drag | Life s | Notes |
|---|---|---|---|---|---|---|
| `sparks` | 6-10 | 1 | 70-130, spread 70° | 120 / 3 | 0.15-0.25 | Brass, white |
| `blood` (Full) | 8-14 | 2 | 60-150, spread 100°, angle −60 | 700 / 2.5 | 0.6-1.0 | Floor lines 4-28 px, pop 0-30, stains; crimson 0.843,0.220,0.173 → 0.659,0.125,0.102 → 0.478,0.071,0.063 |
| `blood_light` etc. | 4-8 | 2 | | | 0.45-0.7 | Milestone 20's blood, the "Light" setting |
| `death_flesh` | 16-22 | 1 | 50-110, 360° | 220 / 1.5 | 0.5-0.8 | `ground` 12 |
| `death_big` / `insect` / `bone` / `soft` / `armour` | 22-24 / 14-18 / 14-18 / 14-16 / 16-20 | | | | | Undead rise as wisps |
| `embers` | 8-14 | 1 | 15-45, 100° | 40 up / 1 | 0.4-0.8 | flicker 0.25 |
| `frost`, `spark_arc` (3 zig-zag lines), `bubbles`, `motes_holy`, `wisps_dark`, `arcane` (ring of 12) | per UI_DESIGN 32.5 | | | | | Element bursts |
| `heal` | 8 | 3×3 plus | 12-22, 60° | | 0.5-0.8 | Green |
| `level_up` | 40 over 0.8 s | 1 | 35-60, 10° | 30 up | 0.5-0.8 | `column` radius 12; plus `level_up_ring` (16 dots) |
| `coins` | 3-12 | 2 | 40-80, 120° | | | `coin` shape turns edge-on every 0.08 s; homing |
| `xp_orbs` | 3-8 | 2 | 30-60, 140° | | | Homing; white → `xp` colour |
| `chest_open` + `chest_gold` | 8 + 4 | | | | | Rarity colour + gold |
| `dust` | 6-10 | 1 | 10-25, 160° | 10 up / 2 | 0.4-0.7 | |
| `confetti` | 60 | 2 | 40-120, 120° | 110 / 1.1 | 1.8-2.8 | wobble 2 |
| `boss_ki` | 1 a throw | 2 | 6-12, 20° | 6 up | 0.6-1.0 | `wisp` shape, flicker 0.08, wobble 1 |
| `stairs_motes` / `torch_embers` / `loot_glint` | 1 / 1 / 1-3 | | | | | Ambient, every 0.5 / 0.7 / 2 s |
| `loot_flare`, `loot_motes_rare/epic/legendary` | 12 ring; 1-3 / 2-4 / 3-5 | | Rising 6-12 px over 0.5-0.75 s | | | ≤ 40 motes live |
| `arena_petals`, `arena_coins`, `menu_coins` | 90 (3 × 30), 3-12 | 2 | | | | `petal` / `disc` shapes, shadows |
| `trap_blade/net/dart/alarm` | per kind | | | | | Traps |

**Which burst plays** (`scripts/view/replay/replay_bursts.gd`, 241 lines):

- `HITS` by body: flesh, humanoid, big → `blood`; insect → `blood_green`; armour → `sparks`; bone → `bone`; soft →
  `slime`.
- `ELEMENTS`: fire → `embers`, cold → `frost`, lightning → `spark_arc`, poison → `bubbles`, holy → `motes_holy`, dark
  → `wisps_dark`.
- `TICKS`: fire, poison, slashing.
- Coins flown = 2 + ⌈√gold⌉, clamped to 3-12.

### 2.13 Blood (`scripts/view/blood_view.gd`, 560 lines; UI_DESIGN 33.5)

**Droplets:**

- Count factor = clamp(0.6 + 2 × share, 0.6, 2.0), where share = HP lost ÷ max HP; ×1.5 more on a crit, up to ×2.5
  overall (35 droplets).
- Speed × min(1 + share, 1.5).
- "Heavy" = a crit, or share ≥ 0.20 (`HEAVY_SHARE`).
- The share is read from the replay's own HP bar: no core fact.

**What stays:**

- A droplet landing on an explored floor cell becomes a dot of its own size, 40 % darker (`DOT_SHADE` 0.6).
  `DOT_BUDGET` 4,000 dots a floor, oldest first, drawn by one MultiMesh.
- A heavy hit leaves a DCSS splatter behind the victim (`MAX_SPLATS` 2 per cell) and a wall splash when the blow
  points at a wall.
- A corpse leaves a pool (one of 5 DCSS puddles) spreading over 0.6 s by Bayer order, with a gush of 12-18 droplets.

**Matter by body:** flesh, humanoid, big → red; insect → green; soft → ichor; bone → grey dust; armour → nothing.

**Lifetime:** until the floor changes. Never saved.

### 2.14 Loot aura (`scripts/view/fx/loot_aura.gd` 540 lines + `loot_aura.gdshader`; UI_DESIGN 33.4)

| Rarity | Glow under the pile | Light | Motes | When first seen |
|---|---|---|---|---|
| Common, gold | None | None | None | Nothing |
| Uncommon | Ellipse 20×6 px, 25 % of pixels, still | None | None | Nothing |
| Rare | 24×8, 50 %→25 %, breath 2.4 s | 1.5 cells (48 px), power 0.35 | 1-3 every 2 s | Flare + `loot_rare` |
| Epic | 28×10, 75→50→25 %, breath 2.0 s | 2 cells (64 px), 0.45 | 2-4 every 1.2 s | Flare + `loot_epic` |
| Legendary | 30×12 + a beam 48 px high, breath 1.6 s | 2.5 cells (80 px), 0.55 | 3-5 every 0.8 s | Flare + beam + `loot_legendary` |

- **Placement:** the glow's middle is 26 px below the cell's top (`FOOT`). Glow pixels are on or off by the Bayer
  threshold of their world pixel.
- **Draw order:** one node draws every aura, one quad per pile (`MAX_AURAS` 32), at z 0 as the first child of
  `%Entities`, so the pile, corpses and monsters draw over it.
- **Remembered cells** keep the glow still, without motes or light.
- **Lights:** at most 4 loot lights, inside the cap of 16.
- **Cost:** about 0.06 ms of GPU for 24 piles at 1080p.

### 2.15 Light and shaders

**WorldLight** (`scripts/view/fx/world_light.gd` 360 lines + `world_light.gdshader`):

- One rect over the floor at z 9 that **reads the screen** (`hint_screen_texture`) and multiplies it by the light.
- Light = ambient + Σ colour × intensity × (1 − d/r)^falloff. The brightest channel is banded into 7 levels (0 to
  1.5) with Bayer dither.
- The fog's masks are R8 textures, so the light follows the fog's cross-fade and never lights what the fog hides.

| Source | Radius | Colour | Power | Falloff | Motion |
|---|---|---|---|---|---|
| Ambient Full / Soft | | White | 0.75 / 1.0 | | Soft multiplies every source by 0.6 |
| Hero | 160 px (5 cells) | (1, 0.86, 0.66) | 0.55 (1.3 at the hero) | 0.9 | |
| Wall torch | 112 px (3.5 cells) | (1, 0.62, 0.32) | 0.6 | 1.4 | 90/100/108 % every 0.10-0.25 s |
| Stairs | 64 px | (0.62, 0.5, 1.0) | 0.5 | 2 | ±12 % over 4 s |
| Champion | 64 px | (1, 0.9, 0.6) | 0.45 | 2 | ±12 % over 4 s |
| Cast (fire / lightning / holy) | 2 cells, or an area's farthest cell + 1.5 | (1, 0.55, 0.25) / (0.78, 0.84, 1.0) / (1, 0.88, 0.55) | 0.7 × (1 − t²) | 1 | 0.25 s |
| Loot | 48/64/80 px | Rarity colour | 0.35/0.45/0.55 | 2 | ±12 % breath |

- At most 16 lights (`MAX_LIGHTS`), the nearest to the hero. A boss's light reaches twice a champion's
  (`DungeonView.BOSS_LIGHT_SCALE` 2).
- The edge shade is 12 % at the map's edge, falling to 0 within 64 px in 4 % dithered steps (6 % at Soft).

**Shaders** (canvas_item; uniforms listed):

| File | Use | Uniforms |
|---|---|---|
| `scripts/view/flash_white.gdshader` | Every entity view's material: hit flash and element flash, 1-px outline (hover, aim, Reduce flashing), status tint (31 % of Bayer texels: poison (0.55, 0.89, 0.42), burn (1, 0.54, 0.24) with its pattern moving every 0.1 s, frozen (0.56, 0.83, 1.0), stun and petrify grey), sneak 50 % Bayer, boss rim glow, pile glint | `flash_color`, `amount`, `outline_color`, `status_share`, `status_color`, `status_grey`, `status_shift`, `sneak`, `boss_glow`, `boss_glow_color`, `boss_still`, `glint` |
| `scripts/view/fx/dither_dissolve.gdshader` | Vanishing deaths, blinks, despawns | `progress`, `edge_color`, `edge_width` 0.125 |
| `scripts/view/fx/screen_wipe.gdshader` | App scene fades, the floor curtain, the map unroll | `rect_size`, `origin`, `spread`, `reveal`, `mask`, `amount`, `radius` |
| `scripts/view/fx/rarity_glint.gdshader` | Slot glints and the logo shine | `sweep`, `width`, `strength` 0.7, `glint_color` |
| `scripts/view/fx/vignette.gdshader` | Damage band, low-HP vignette, edge shade | `rect_size`, `tint`, `vignette`, `vignette_depth`, `vignette_alpha`, `band`, `band_depth`, `band_alpha`, `band_edges`, `shade`, `shade_depth`, `shade_step`, `shade_color` |
| `scripts/view/fx/world_light.gdshader` | The light pass | `screen_texture`, `shown_from`, `shown_to`, `shown_progress`, `map_cells`, `cell_size` (32), `ambient`, `band_top`, `light_count`, `light_shape[16]`, `light_tint[16]` |
| `scripts/view/fx/loot_aura.gdshader` | Loot glows (unshaded) | `aura_shape[32]`, `aura_look[32]`, `aura_color[32]` |
| `scripts/view/fx/blood_pool.gdshader` | Spreading pools | `amount`, `spread` |
| `scripts/view/fx/cosmos_backdrop.gdshader`, `giygas_backdrop.gdshader` | Boss backdrops | `strength`, `keep_alpha`, `pixel` 2, `speed` |
| `scripts/ui/hud/banner_shine.gdshader` | VICTORY banner shine | `sweep`, `width`, `strength`, `glint_color`, `edge_color`, `min_light`, `origin`, `area` |
| `scripts/ui/menu/menu_hall_light.gdshader` | The main menu's lit hall | |

Shaders compile only in **windowed** runs, so they are checked with screenshot states, never headless.

### 2.16 Audio (`scripts/game/audio.gd`, `scripts/game/audio/{sound_cue,music_track,ambience_loop}.gd`, `data/audio/**`)

**SoundCue** (Resource, `data/audio/cues/<id>.tres`):

- Fields: `id`, `streams` (variants; never the same twice in a row), `volume_db`, `pitch_jitter` (0-0.08), `bus`,
  `cooldown` (default 0.04 s), `max_voices` (default 4), `pans`.
- A cue without streams is silent but valid. An unknown cue name is a `push_error`.

**The service:**

- API: `play(cue)`, `play_at(cue, canvas_x)` (pan ±40 % from the canvas centre, rounded to 10 %, through the 8 pan
  buses), `play_pitched(cue, pitch)`.
- Voices per bus: Effects 24, Interface 12, Music 4, Ambience 4. A full bus stops its oldest voice.
- Focus mute through `NOTIFICATION_APPLICATION_FOCUS_OUT/IN`. `-- --audio-log` prints every voice.

**Mixing rules:**

- Jitter ±4 % by default (steps and swings ±8 %, jingles 0).
- Instant speed and skips play only a batch's loudest cue (`ReplayCues.RANKS`: kill > hit > step). Jingles always
  play.

**Music and ambience:**

- `play_music(track_id)` and `play_ambience(loop_id)`: two decks per channel, a **2-s equal-power crossfade**.
- Ducking: −6 dB under a jingle on the Music bus (attack 0.08 s, release 0.6 s).
- The ambience pauses under dungeon windows and modals (out 0.4 s, back 0.8 s). `swell_ambience(db, s)` (attack 0.3
  s, release 0.8 s).
- A channel at volume 0 frees its players and resumes where it stopped.

**Levels:**

- Every music and ambience file is levelled to a −20 dBFS mean (sound effects are peak-normalised to −1 dBFS
  instead). Tracks play at −5.5 to −6.5 dB, loops at −16 to −22.5 dB.
- Measured: exploring about −27 to −30 LUFS, a busy fight about −22 LUFS, jingles −19 to −22 LUFS.

**Content:**

- **123 cues**; 120 have streams (silent: `level_up`, `step_wood`, `trap_fire`). Buses: 88 Effects, 28 Interface, 7
  Music.
- Sources (stream references in the cue files; Ogg files on disk in brackets):
  - 81 retro sounds synthesized by `tools/audio/retro_sfx.gd` [81 files, 1.1 MB];
  - CC0 packs: 17 Kenney RPG [13], 13 Kenney Interface [12], 7 artisticdude RPG [7], 3 rubberduck [3] (each folder
    under 0.25 MB).
- Music (3.8 MB, `tools/audio/retro_music.gd`):

| Track | Key | BPM | Length | Where |
|---|---|---|---|---|
| `menu` | G Mixolydian | 96 | 80 s | Every menu screen |
| `summary` | F Lydian | 69 | 70 s | The run summary |
| `halls` | D Dorian | 84 | 91 s | Stone halls, mines, vaults, elves, temples, ice |
| `wilds` | A Aeolian, 3/4 | 80 | 90 s | Living caves, water, nests |
| `underworld` | E Phrygian | 70 | 110 s | Crypts, hells, the Abyss |
| `arena` | E Dorian | 104 | 74 s | A Colosseum bout |

- Ambience loops (9): `drips`, `crypt`, `forest`, `marsh`, `nest`, `wind`, `lava`, `void`, `crowd`. Every biome is
  listed by exactly one track and one loop (`MusicTrack.biomes`).

**Cue groups** (UI_DESIGN 32.2, the cue ids):

| Group | Cues |
|---|---|
| Interface | `ui_hover` (−20 dB, cooldown 0.06), `ui_click`, `ui_tab`, `ui_slider`, `ui_toggle_on/off`, `ui_buy`, `ui_sell`, `ui_count_tick` (−6 dB, cooldown 0.06, pitch rises), `ui_stamp`, `ui_type` (−22 dB), `ui_open`, `ui_close`, `ui_select`, `ui_confirm`, `ui_cancel`, `ui_error`, `ui_drag`, `ui_drop`, `ui_equip`, `ui_coin`, `ui_unfold`, `ui_page`, `target_move`, `target_confirm`, `toast` |
| Steps (hero only, −14 dB) | `step_stone`, `step_soft`, `step_wood` |
| Swings and shots | `swing_blade`, `swing_blunt`, `swing_light`, `bow_release`, `throw`, `arrow_fly`, `arrow_hit`, `bolt_fly` |
| Hits and misses | `hit_flesh`, `hit_armour`, `hit_bone`, `hit_soft`, `hit_crit` (layered), `miss_whoosh`, `block` |
| Deaths | `die_beast`, `die_humanoid`, `die_undead`, `die_slime`, `die_insect`, `die_big`, `boss_death` |
| Hurt | `hurt_hero`, `hurt_ally` (≥ 10 % HP in one hit, cooldown 0.4) |
| Spells | `cast_<element>`, `impact_<element>` × fire, frost, lightning, poison, holy, dark, arcane |
| Auras | `heal`, `buff`, `debuff`, `shield` (cooldown 0.25) |
| Ticks | `tick_poison`, `tick_burn`, `tick_bleed` |
| Blinks | `blink_out`, `blink_in` |
| World | `door_open`, `chest_open`, `stash_open`, `stairs_down`, `exit_door`, `thunder` |
| Loot | `pickup`, `pickup_gold_small`, `pickup_gold_big` (≥ 50), `pickup_item`, `pickup_potion`, `pickup_scroll`, `pickup_armour`, `loot_rare`, `loot_epic`, `loot_legendary` (−13 dB, cooldown 0.3) |
| Use | `drink`, `read_scroll`, `equip_armour`, `equip_weapon` |
| Notice | `alert`, `query` (cooldown 0.4) |
| Traps | `trap_found`, `trap_spikes`, `trap_net`, `trap_dart`, `trap_fire`, `trap_alarm` |
| Rooms | `champion_roar`, `encounter_chime` |
| Dropped-feature cues | `crowd_cheer`, `crowd_gasp`, `crowd_roar`, `fanfare_bout`, `abyss_whisper`, `toll`, `party_join/leave/go` |
| Low HP | `heartbeat` (−17 dB; every 0.9 s below 25 % HP, 0.6 s below 10 %) |
| Jingles (Music bus) | `jingle_level_up`, `jingle_floor_clear`, `jingle_victory`, `jingle_death`, `jingle_daily`, `jingle_record` |

**Tools:**

- `tools/audio/retro_sfx.gd` (466 lines): recipes of square, triangle, saw, sine and noise layers with slides,
  vibrato, arpeggios, notes, attack and fall, one-pole filters, bit crush and gate. It writes deterministic 16-bit
  44.1 kHz WAVs (`--out=`, `--only=`).
- `tools/audio/prepare_sounds.sh`: ffmpeg to Ogg Vorbis q5, peak −1 dBFS.
- `retro_music.gd` (1,356 lines) and `encode_music.sh`: Ogg mono, music q1.5, ambience q1.
- `sound_board.gd`: an HTML listening board for publishing.
- `assets/audio/licenses/SOURCES.txt`: maps every kept file to its source.

### 2.17 Settings keys (`scripts/game/settings.gd`, DEFAULTS)

- **Video:** `video/window_mode` 0 (maximised), `video/ui_scale` 0 (auto), `video/vsync` true, `video/max_fps` 60.
- **Interface:** `tooltip_delay` 0.4, `show_tips` true, `cursor_hints` true, `path_preview` true, `enemy_bars` 0
  (damaged), `threat_preview` true, `move_highlights` false, `screen_shake` 2, `particles` 2, `light` 2, `motion` 2,
  `blood` 2, `reduce_flashing` false, `rarity_pips` false, `frame_hero` true.
- **Gameplay:** `damage_numbers` true, `show_grid` false, `hit_pause` true, `animation_speed` 1.0, `walk_stops` true,
  `travel_item_stop` true, `travel_confirm` false, `confirm_descend` 0, `confirm_drop_rare` true, `quick_cast` true.
- **Audio:** `master` 80, `effects` 70, `interface` 50, `music` 80, `ambience` 70, `mute_background` true.
- **Sections:** `controls/<action>` (InputMap overrides), `windows/<key>`, `tips/<id>`.
- A damaged file is kept as `settings.cfg.corrupt` and the defaults are used.

### 2.18 Boss presentation numbers (`scripts/view/fx/boss_ki.gd`, `boss_storm.gd`, `boss_backdrop.gd`; `scripts/core/levels/boss_theme.gd`)

- **BossTheme** (`data/levels/boss_theme_<key>.tres`, 12 themes): `biome` (the lair's tiles and tint), `aura_color`,
  `summon` (its minion skill), `kinds` and `families` (which bosses use it). For example `boss_theme.undead` "The
  Crypt": aura (0.56, 1.0, 0.72); cocytus (ice) (0.55, 0.85, 1.0); cosmos (0.74, 0.58, 1.0); dragon (1.0, 0.58, 0.22);
  demon (1.0, 0.32, 0.26).
- **BossKi:**
  - `FLAME_EVERY` 0.05 s, `FLAMES_PER_POINT` 1/30 (about 2 tongues a throw for a one-cell boss, 5 for a tall one);
  - `SPARK_EVERY` 0.2 s;
  - `RING` 2 px outside the opaque pixels (`OPAQUE_ALPHA` 0.5), and only where the pixel above is open;
  - flames are the theme colour 30 % toward white, then 90/76/58 % of it over life; sparks 70 % toward white;
  - motion: straight up within ±10°, 6-12 px/s, life 0.6-1.0 s.
- **BossStorm:**
  - `MIN_GAP` 6, `MAX_GAP` 13, `FIRST_GAP` 2.5 s; the target is a walkable cell in view within 5 cells of the hero;
  - `BOLT_SECONDS` 0.22, `BOLT_HEIGHT` 200 px, `BOLT_STEP` 6;
  - `FLASH_SECONDS` 0.35, `FLASH_ALPHA` 0.28, `FLASH_COLOR` (0.78, 0.86, 1.0);
  - `thunder` plays 0.35 s later; sparks are `spark_arc` ×1.5.
- **BossBackdrop:** `BACK_LAYER` −1, `VEIL_STRENGTH` 0.12, `VEIL_Z` 150, `VEIL_MARGIN` 4096 px. The fog's void layer
  draws with the same shader, so the unexplored void is the backdrop.
- **Entrance and death:** entrance 0.55 s fade + 18 px drop + trauma 0.75; death hold 0.30 s + trauma 0.90. The banner
  uses the floor banner's timing.
- **Hazards:** burning ground (Hellfire) draws DCSS `effect/cloud_fire_1.png` on each burning cell
  (`scripts/core/levels/hazards.gd`).

### 2.19 Fonts and floating text (UI_DESIGN 8.3, 9.4; `scripts/view/floating_text.gd`, `fx_layer.gd`)

- Fonts (OFL): Pixeloid Sans 9 (body), Silkscreen 8 and Silkscreen Bold 8/16 (micro), Jersey 10 at 19, 37 and 56
  (heading, title, display).
- 1-px outlines: `outline_size` 2 for Silkscreen, 3 for Pixeloid and Jersey.
- Floating text styles (`STYLE_*`): hit (Jersey 19, element colour), crit (Jersey 37, "16!"), heal ("+15"), word
  (IMMUNE, WARDED, BLOCKED in Silkscreen Bold 16), tag (Silkscreen 8 under the number), condition ("Burn ×2"), pickup
  and XP (the `BodyLabel` font: Pixeloid Sans 9 since milestone 18, Pixelify 11 before), level_up (Jersey 37), alert
  ("!" / "?").
- The fonts come from the theme's label variations (`scripts/view/world_fonts.gd`: `HeadingLabel`, `TitleLabel`,
  `BodyLabel`, `MicroLabel`, `MicroBoldLabel`, `MicroBold2xLabel`), never from font files named in code.
- Stacking: a new text starts above every band of its entity still on screen, at most `CROSS_LIFT_STEPS` 2 steps
  above its own stack. At most 4 texts per entity.

### 2.20 Measured performance (Adreno X1-45; `juice_tune.md`, `juice2_tune.md`, `core_util.md`)

| What | Measured |
|---|---|
| Busy scene (12 goblins, 3 bursts a frame, coin flights, 16 lights, shake, vignette, music) at the 60-fps cap with vsync | 60 fps; p99 18.0 ms at 960×540 and 17.1 ms at 1920×1080; no frame over 20 ms |
| The same, unlimited | 152 fps (median 6.62 ms) at 960×540; 109 fps (9.06 ms) at 1920×1080, bound by the per-pixel passes (light, vignette), not by the effects' CPU |
| Milestone 21's busiest scene | Worst frames 19.4 and 18.8 ms; unlimited 104 and 99 fps |
| Memory | Static 252 MB (peak 272); video 73 MB at 960×540, 109 MB at 1080p; 22,000 objects; 1,720 nodes |
| A* on a 28×28 floor | About 0.9 ms (`Pathfinder.MAX_EXPLORED` 4096); FOV at radius 8 about 0.8 ms |
| A window close (GPU picture) | 5.3-6.0 ms |
| Prints | Cost milliseconds each: the tools mute their logs while timing |

### 2.21 Tests and tools

**Suite size:** 3,273 tests in 254 files, 999 s for the whole suite (2026-11-11). `CHECK OK 889 scripts, 30 scenes,
0 warnings`.

**Golden simulation** (`tests/test_golden_sim.gd`): seed 12345, 200 bot rounds through the real RunSession, the final
state pinned as an md5. The visual log is compared between two runs. A timing guard (`CHASE_BUDGET_RATIO` 3.0 × a
reference work) catches slow pathfinding.

**Test runner** (`tests/test_runner.tscn` + `test_runner.gd`, 204 lines):

- Discovers `res://tests/test_*.gd` that extend `TestCase` and runs each `test_*` method, awaiting coroutines.
- A test fails on an assertion **or any engine error logged** (an `OS.add_logger` capture), unless it calls
  `expect_errors(n)`.
- Watchdog: `TEST_TIMEOUT` 120 s of real time per test.
- It sets `Engine.max_physics_steps_per_frame = 1_000_000`, so the game clock never runs ahead of real time after long
  synchronous tests.
- Output: `PASS`/`FAIL file::method`, a `TIME` line (the 8 slowest files) and `TESTS: n passed, m failed`. The exit
  code is the number of failures.
- `-- --tests=a,b` filters by file.
- It must run as a **scene**: autoloads are missing under `--script`.

**TestCase** (`tests/test_case.gd`, 114 lines):

- `assert_true`, `assert_false`, `assert_eq` (int and float compared as numbers, String and StringName as strings),
  `assert_ne`, `assert_near` (tolerance 1e-4), `assert_null`, `assert_not_null`, `fail`, `expect_errors`.
- `wait_frames(n)`, `wait_seconds(s)` (both the game and the real clock), `wait_until(cond, s)`.
- `tests/fakes/` holds 40 fixtures (recording stages, fake inputs, fake clocks, `fake_save_sink`...).

**`tools/check_scripts.gd`** (186 lines, `extends SceneTree`):

- Parse-checks every `.gd` under `scripts`, `tests` and `tools`, and load-checks plus instantiates every `.tscn` under
  `scenes` and `tests`.
- Catches engine errors through a `Logger`.
- With `-d --ignore-error-breaks` it also lists GDScript warnings (`WARN path:line CODE`). `--strict` makes warnings
  fail. `--extra` enables `untyped_declaration`, `unsafe_property_access`, `unsafe_method_access`, `unsafe_cast`,
  `unsafe_call_argument` and `missing_await`.
- Prints `CHECK OK n scripts, m scenes[, k warnings]` or `CHECK FAILED k`. The exit code is k.

**`tools/dev/godot_locked.sh`** (107 lines, Git Bash):

- **Lock:** one per project path (`$TEMP/dailydungeon_godot_<md5-8>.lock`), polled every 3 s, giving up after
  2,400 s. A lock older than its holder's limit + 60 s (at least 1,200 s) is stale.
- **Time limit and isolation:** default timeout 600 s; `APPDATA` is isolated per project copy; `DD_AUTOMATED=1`;
  `GODOT_EXE` overrides the binary.
- **Crash at exit:** maps the Steam editor's crash at exit (code 139, in about 25 % of texture-heavy runs) to the
  printed result line (`TESTS:`, `CHECK`, `AUTOPLAY`, `SCREENSHOT`, `SMOKE`).
- Never pass `-d` without `--ignore-error-breaks`: the run hangs in the debugger.

**Other tools:**

- `tools/autoplay.tscn`: a bot plays whole runs through the real scene by API, keys and mouse, with invariant
  checks. `--quick` is 8 runs under 2 minutes.
- `tools/screenshot.tscn`: deterministic windowed captures (64+ states at 3 canvas sizes), plus juice "frame strip"
  states (`feel_*`, `burst_*`, `light_*`, `motion_*`, `tune_*`, `juice2_*`). They are made to be recorded with
  `--write-movie <file>.avi --fixed-fps 60`, and print `TUNE` sampling lines.
- `tools/dev/export.sh` (both Windows builds; `--smoke` runs `DD_SMOKE=1`, `scripts/game/smoke_check.gd`).
- `tools/ui_gallery.tscn`.
- `tools/build_theme.gd` with `tools/theme/{theme_recipes, stone_painter, skin_painter}.gd`: the skin is painted by
  code into `ui/skin/` (124 style PNGs, 19 cursor images).
- `tools/content/*` (table-driven content generators).

---

## 3. Code map (key files, sizes, dependencies; what a port would copy)

### 3.1 Size of DD

GDScript lines (files):

| Folder | Lines | Files |
|---|---|---|
| `scripts/core` | 41,823 | 325 |
| `scripts/game` | 6,841 | 14 |
| `scripts/view` | 13,925 | 31 |
| `scripts/ui` | 65,510 | 156 |
| `tests` | 89,518 | 302 |
| `tools` | 33,129 | 83 |

- Core subfolders tied to dropped features: `party` 5,259, `colosseum` 1,095, `market` 1,149, `abyss` 407,
  `champions` 832, `encounters` 689, `feats` 489, `library` 740, `graveyard` 191, `hall` 336, `pets` 704, `smith`
  623, `stealth` 241, `weekend` 126.
- UI subfolders tied to dropped features: `guild` 7,176, `market` 3,555, `colosseum` 1,455, `abyss` 969, `library`
  2,241, `graveyard` 727, `party` 2,927.
- Art: `assets/dcss` 44 MB (6,029 CC0 PNGs at 32×32: a first import takes about 5 minutes).

### 3.2 Layers (ARCHITECTURE §1; CLAUDE.md rules 1-6)

```
UI   scripts/ui/**    ┐ presentation: reads core state, listens to signals and the replay,
View scripts/view/**  ┘ mutates game state ONLY through RunSession commands / PlayerInput.request_action
Game scripts/game/**    autoloads: DB, Settings, DisplayScale, SaveManager, TimeService, App, Audio (+ Overlay)
Core scripts/core/**    pure simulation: RefCounted + Resource only; no Node, autoload, Input, OS time, global RNG
```

- Core never references a higher layer. Core signals are notify-only: gameplay reactions use `HookRegistry`
  (priorities INTERCEPT −1000, REPLACE −500, MODIFY 0, CLAMP 500, OBSERVE 1000).
- Content resources (`data/**/*.tres`, one id per file, file name = the id with dots → underscores) are shared and
  **never mutated at runtime**. Saves store ids, never paths.
- `RunSession.dispose()` breaks the back-references (components → entity).
- `push_error` is for programmer errors only (it fails tests). `push_warning` is for runtime problems. Player-facing
  refusals are returned as reason strings.

### 3.3 Core spine (what the record-then-replay model needs)

| File | Lines | What it is | Couplings |
|---|---|---|---|
| `scripts/core/enums.gd` | 604 | Every shared enum plus key helpers (`slot_key`...) | Many dropped-feature enums (§4) |
| `scripts/core/util/seeded_rng.gd`, `seed_service.gd` | 103, 115 | §2.7 | None |
| `scripts/core/util/dir8.gd`, `line_of_sight.gd`, `fov.gd`, `pathfinder.gd` | 50, 62, 175, 335 | Grid math: Bresenham line of sight (symmetric), FOV with `reveal_walls`, A* (8-way, no corner cutting, octile, exact costs, binary heap, `MAX_EXPLORED` 4096, sealed-goal check) | `DungeonFloor` |
| `scripts/core/util/hook_registry.gd`, `stat.gd`, `stat_modifier.gd`, `num.gd`, `weighted.gd` | 205, 158, 35, 77, 50 | Hooks, the Kryzarel stat model (FLAT → PERCENT_ADD → PERCENT_MULT, round half-even to 4 digits), rounding helpers | None |
| `scripts/core/visual/*.gd` | 702 | §2.6 | `VisualFacts` reads templates and skills |
| `scripts/core/turns/action.gd`, `scheduler.gd`, `turn_system.gd`, `submit_result.gd` | 28, 70, 324, 24 | Action base (`validate`/`execute`/`ends_round`); stable actor order (initiative desc, `spawn_seq` asc); the round | `turn_system` has a party phase, sneak creeping rounds, stash, bout and descend steps |
| `scripts/core/turns/actions/*` | | Wait, Move, Interact, UseSkill, UseItem, Equip, Unequip, Drop, Pickup, Descend, plus later ones | Descend/stash/encounter/champion actions |
| `scripts/core/run/run_session.gd` | 1,996 (94 KB) | Composition root and the presentation's only door: `create`, `start()`, `submit(action)`, free commands, signals `round_resolved(batch)`, `run_ended(result)`, `profile_changed`, `message_logged` | Heavy: party 140, stash 112, member 107, bout 86, abyss 55, pet 37, guild 31 mentions |
| `scripts/core/run/run_queries.gd` | 1,038 | Pure queries for the UI: `bump_action`, `bump_hint`, `travel_path`, `targeting`, `aoe_cells`, `predict`, `entity_at`, `describe_cell`, `threat_cells`, `equip_preview`, `loot_left` | Moderate |
| `scripts/core/entity/*`, `scripts/core/dungeon/{dungeon_floor, occupancy, entity_factory}.gd` | | Entity with components, `EntityRegistry`, `Occupancy`, the one spawn and despawn routine (records SPAWN/DESPAWN) | Floors |

### 3.4 Game layer

| File | Lines | Verdict for BE |
|---|---|---|
| `scripts/game/db.gd` | 1,078 | Keep the scan/index/validate pattern; drop the validators of dropped content |
| `scripts/game/settings.gd` | 677 | Keep almost as is; trim keys |
| `scripts/game/display_scale.gd` | 224 | Keep; change `BASE_SIZE` and `MIN_LOGICAL_SIZE` (§5.2) |
| `scripts/game/app.gd` | 360 | Rewrite the flow (payroll, pets, bouts, dev visits go away); keep the guarded `_change_scene` + wipe fade + `hold_change` |
| `scripts/game/boot.gd` | 249 | Keep the splash and content-error dialog; drop save notices and the date lookup |
| `scripts/game/audio.gd` + `audio/*.gd` | 952 + 55 | Keep |
| `scripts/game/dungeon_scene.gd` | 490 | Rewrite as the world scene's composition root (bind order contract, run-end transition, music per biome) |
| `scripts/game/save_manager.gd`, `save_debug_editor.gd`, `time_service.gd` | 989, 952, 233 | Drop |
| `scripts/game/smoke_check.gd` | 582 | Later (export self-check) |

### 3.5 View layer (`scripts/view/`, scenes in `scenes/world/`)

| File | Lines | Role |
|---|---|---|
| `dungeon_view.gd` + `scenes/world/dungeon_view.tscn` | 1,144 | World root: terrain, blood, entities, light, fog, tint, camera, overlays, fx, ScreenFx, curtain. Feeds the light, loot aura, ambient bursts and boss ki every frame; `set_held` (hit-stop); `cell_to_world` / `world_to_cell` / `mouse_cell` (`CELL_SIZE` 32) |
| `entity_view.gd` + `entity_view.tscn` | 1,698 | One per entity id. `%Model` (offsets: walk, lunge, shake, drop, springs) / `%Auras` / `%Body` (+`%Head`) / `%Doll`. One tween per channel. API: `walk_to`, `lunge_toward` (an apex signal), `teleport_to`, `shake`, `recoil`, `flash`, `kill_flash`, `dissolve`, `dither_fade`, `sink_away`, `play_open`, `become_corpse`, `fade_out`, `set_hidden_by_fog`, `set_attachment`, `cheer_hop` |
| `terrain_view.gd` | 191 | One canvas item, `_draw` batched by texture (not a TileMapLayer); variants by a cell hash (main variant 50 %, marks 5 %) |
| `fog_view.gd` | 285 | Multiply dimming plus a void layer, rows as runs, cross-fade by one progress value, z 10 |
| `camera_rig.gd` | 317 | §1.2, §2.9 |
| `fx_layer.gd`, `floating_text.gd`, `projectile_fx.gd` | 382, 426, 138 | Pooled texts (stacking bands), projectiles, blast rects |
| `entity_bars.gd` | 188 | 30×5 enemy bars at cell + (1, 27) with ghost, predicted loss and badges |
| `cell_overlays.gd` | 982 | Range, AoE, path, threat, hover/aim marks, damage labels |
| `screen_fx.gd` | 211 | Band, vignette, edge shade (`VIGNETTE_PEAK` 1, `REST` 0.5, `STILL` 0.75, `EDGE_LEAN` 0.38, `SHADE_DEPTH` 64, `SHADE_STEP` 0.04) |
| `blood_view.gd` | 560 | §2.13 |
| `fx/pixel_burst.gd`, `fx/burst_def.gd` | 761, 102 | §2.12 |
| `fx/world_light.gd`, `fx/loot_aura.gd` | 360, 540 | §2.14, §2.15 |
| `fx/boss_ki.gd`, `fx/boss_storm.gd`, `fx/boss_backdrop.gd` | 186, 201, 135 | §2.18 |
| `paper_doll.gd`, `doll_view.gd`, `mirrored_texture.gd`, `world_fonts.gd` | 219, 258, 66, 83 | DCSS paperdoll (BE characters are single sprites: probably not needed) |

### 3.6 Replay (`scripts/view/replay_player.gd` 2,032 lines + `scripts/view/replay/`)

| File | Lines | Role |
|---|---|---|
| `replay/beat_compiler.gd` | 538 | Pure: `compile(batch, hero_id, timings, chained) -> Array[ReplayBeat]` (units per turn, the move wave, order, times, cause-before-effect waits) |
| `replay/replay_beat.gd` | 116 | A beat as data |
| `replay/visual_timings.gd` | 466 | §2.8 |
| `replay/replay_stage.gd` | 320 | **The narrow interface** the replay drives (spawn, walk, lunge, recoil, flash, text, projectile, blast, burst, fly, light_flash, dither, camera_trauma, damage_band, set_held, reconcile...). Tests swap in `tests/fakes/replay_recording_stage.gd` |
| `replay/replay_world_stage.gd` | 448 | That interface on the real `DungeonView` |
| `replay/replay_cues.gd` | 331 | Data tables event → cue (`STEPS`, `SWINGS`, `HITS`, `DEATHS`, `ELEMENT_WORDS`, `TICKS`, `TRAPS`, `PICKUPS`, `CONDITIONS`, `ALIASES`, `RANKS`) |
| `replay/replay_bursts.gd` | 241 | Event → burst (§2.12), blood share formula |
| `replay_player.gd` | 2,032 | The clock: cues at scaled times, hit-stop holds, fast-forward rescaling of what is still to come, trailing batches, `skip_to_end`, Instant, fog rules, loot flare bookkeeping, `event_played` in recorded order, `busy_changed`, `batch_finished`, `caught_up` |

### 3.7 UI framework relevant to feel and tooltips (`scripts/ui/framework/`, 38 files, 10,382 lines)

| File | Lines |
|---|---|
| `ui_spring.gd` | 421 |
| `ui_motion.gd` | 908 |
| `ui_opening.gd` | 695 |
| `ui_sounds.gd` | 96 |
| `ui_cursors.gd` | 133 |
| `overlay.gd` | 762 |
| `tooltip_presenter.gd` | 359 |
| `tooltip_placement.gd` | 369 |
| `tooltip_view.gd` | 412 |
| `tooltip_content.gd` | 226 |
| `slot_view.gd` | 959 |
| `item_grid.gd` | |
| `game_window.gd` | 631 |
| `value_bar.gd` | 419 |
| `pixel_button.gd` | 240 |
| `toast_stack.gd` | |
| `drag_ghost.gd` | |
| `context_menu.gd` | |
| `game_dialog.gd` | |

- `UiSounds.dress` is connected to `SceneTree.node_added`, so every BaseButton gets hover and toggle sounds with no
  per-scene wiring (`QUIET_META` opts a control out). `payment(gold, selling)` plays `ui_buy`/`ui_sell` plus
  `ui_coin` from 100 gold.
- Also used: `scripts/ui/play/click_ripple.gd` (132) and `scripts/ui/hud/heartbeat_loop.gd` (87).
- Tooltip builders: `scripts/ui/tooltips/*.gd` (entity 725, item 729, skill 627, stat 911, condition 239).

### 3.8 Data folders for feel

- `data/fx/bursts/*.tres`: 51 BurstDefs.
- `data/audio/cues/*.tres`: 123 SoundCues.
- `data/audio/music/*.tres` (6) and `data/audio/ambience/*.tres` (9).
- `data/levels/boss_theme_*.tres`: 12 themes.
- `assets/audio/{retro, kenney_interface, kenney_rpg, artisticdude_rpg, rubberduck_rpg, music, licenses}`.
- `ui/skin/cursors/*.png`, `ui/theme/game_theme.tres`, `ui/theme/ui_palette.gd` (`VOID` `#0C0B10`...).

### 3.9 Scenes

- `scenes/boot/boot.tscn`: Boot (Node) → Splash (Control: Title, Subtitle, Status, Spinner, ErrorPanel).
- `scenes/menu/main_menu.tscn`: MainMenu → Screens: Home, Characters, Create, Settings, Summary, Guild, Party,
  Market, Colosseum, Abyss, Library, Graveyard, Gear.
- `scenes/dungeon/dungeon.tscn`: Dungeon (Node) → World (dungeon_view.tscn), Replay, PlayerInput, WorldInput,
  Travel, Targeting, LookMode, CursorHints, RunDialogs, Hud (hud.tscn, CanvasLayer 10), Windows, Curtain
  (CanvasLayer 25), InputRouter (**last child**, so its `_input` runs first).
- `scenes/world/{dungeon_view, entity_view, floating_text, projectile_fx}.tscn`.
- `scenes/ui/overlay/overlay.tscn`, `scenes/ui/hud/hud.tscn`, `scenes/ui/windows/*`.
- The bind order is fixed (FILE_MANIFEST contract 1): `RunSession.start()` first; the router binds first; the HUD and
  windows bind last.

### 3.10 Coding conventions (CLAUDE.md; worth copying verbatim into BE's CLAUDE.md)

- **Typing and names:** tabs; static typing everywhere (typed vars, params, returns, typed arrays); `class_name` for
  reusable types (file = snake_case of the class); autoloads have no `class_name`; `##` doc comments on every script
  (why it exists) and every public member; private members start with `_`; signals in the past tense.
- **Never shadow globals:** no variable, parameter or member named `floor`, `range`, `round`, `min`, `max`, `abs`,
  `sign`, `clamp`, `step`, `wrap`, `print`, `load`, `str`, `char`, `len`, `Time`.
- **After every `await`:** `if not is_inside_tree(): return`, plus a state check.
- **Errors:** `push_error` only for programmer errors; no `assert` for runtime checks.
- **Tweens:** set `set_trans()` and `set_ease()` on every step; one tween per channel (kill the previous).
- **Scenes:** text `format=3`; `ext_resource` without `uid=`; `%UniqueName` for nodes that scripts reach.
- **UI styling:** only from the Theme and its type variations, never per-node colour literals.
- **Determinism:** no `randi()`/`randf()` in gameplay.
- **Launch path:** the boot scene, autoloads and menu never name a tool-only `class_name`; load such scripts by path
  (a stale class cache once stopped the game at the splash).
- **Git:** `.gitattributes` forces LF (`* text=auto eol=lf`) because the Git Bash tools need it; `.gitignore` ignores
  `.godot/` and `builds/*`.

### 3.11 The minimal spine a new project should copy vs what is over-engineered

**Copy (the spine):**

1. The `project.godot` rendering block (§2.1).
2. `DisplayScale` (rebased, §5.2).
3. The `DB` pattern: data `.tres` with string ids, validated at boot.
4. `Settings`.
5. `App` with a guarded scene change and a wipe.
6. `Audio` with `SoundCue` data.
7. `Overlay` for tooltips, modals and toasts.
8. The core util set (`SeededRng`, `SeedService`, `Dir8`, `Pathfinder`, `LineOfSight`, `Fov`, `HookRegistry`,
   `Stat`).
9. `VisualEvent`/`Recorder`/`Batch`.
10. `Action` + `TurnSystem` + `Scheduler`.
11. A slim `RunSession` and `RunQueries`.
12. The replay: `VisualTimings`, `BeatCompiler`, `ReplayStage`/`WorldStage`, `ReplayPlayer`.
13. `CameraRig`, `EntityView`, `FxLayer`/`FloatingText`, `PixelBurst`/`BurstDef`, `ScreenFx`.
14. The 5 shaders.
15. `UiSpring`/`UiMotion`/`UiSounds`.
16. `check_scripts.gd`, `test_runner`/`test_case`, `godot_locked.sh`, `retro_sfx.gd`.

**Over-engineered for a prototype** (skip or postpone):

- The process: module ownership "one owner per file", waves, multi-agent orchestration, parity audits,
  FILE_MANIFEST, three docs over 500 KB, frozen schemas.
- Testing at DD's scale: 3,000+ tests, golden checksums of the full run, the visual-log pins (one small golden sim is
  enough later).
- Save hardening: `.tmp`/`.bak`/`.corrupt-<date>` rotation, schema migrations 1→11, name glyph rules, ironman run
  marker, network date, F12 save editor.
- Menu choreography: staged openings (`UiOpening`), warm-up caching of menu screens, the Library and party-select
  motion, the menu hall.
- Settings breadth: the full settings matrix (keep shake, hit pause, volumes and animation speed at first).
- Display edge cases: DisplayScale's window-mode hold logic (keep only the factor rule).
- Content tooling: table-driven generators (`tools/content`, 2,000+ rows of TSV) before content exists.

---

## 4. Coupling to dropped features (and how to cut it)

| Where | Dropped-feature hooks | How to cut |
|---|---|---|
| `scripts/game/app.gd` | `start_run` pays the guild payroll (`Payroll.quote`, `GuildHall.yard_plan`, `PetOps.meal_source`, `SaveManager.pay_payroll`, `debt_leavers`); `start_bout` (Colosseum); `start_dev_visit` (Abyss bosses, F12) | Rewrite `start_run(selection)` to only store the selection and change scene. Keep `_change_scene`, `_fade_to`, `hold_change`, `go_to_menu`, `end_run` |
| `scripts/game/boot.gd` | `SaveManager.load_notices()`, `resolve_unclean_run()` (ironman, bout yield), `TimeService.fetch_today()` | Delete those calls; keep the DB validation dialog |
| `scripts/core/run/run_session.gd` | Party/members/companions, pets, stash and stash sessions, bouts and arenas, Abyss stretches, daily/weekend, descend and floors, feats/codex records, stealth/sneak, champions, encounters, payroll, ironman, leave/exit door | Write a new slim `WorldSession` (one map, no floors) reusing its patterns: `create`, `start`, `submit`, `dispose`, `round_resolved`, `run_ended`, the injected `def_resolver` |
| `scripts/core/turns/turn_system.gd` | Step 2 sneak creeping rounds; step 4b party phase (`CompanionBrain`); step 6 descend; step 8 stash closing; step 9 bout cleared | Keep steps 1, 3, 4, 5, 7, 8 (minus stash), 9 (death). Add a corruption-timer check at round end |
| `scripts/view/replay_player.gd` | `_in_party` (members, pets), bout finale, Abyss whisper/landing, champion doors/roar, traps, sneak, floor change (FLOOR_OUT/BUILD/REVEAL, stairs sink) | Strip those branches; keep the hit-stop, cues, bursts, blood, loot flare, fog rules. Keep the finale hold for the boss kill |
| `scripts/view/dungeon_view.gd`, `entity_view.gd` | Champion halo/light, sneak pattern, party marks, member bars, pet, bout cheer, stash, traps, paperdoll | Drop, but keep `cheer_hop` (a victory hop) and the boss bits |
| `scripts/game/dungeon_scene.gd` | `BoutFanfare`, stash, daily, feats, library | Drop; keep run start/end, music per biome, ambience pause under modals |
| `scripts/game/db.gd` | Validators for pets, champions, encounters, feats, library, weekend content | Delete those checks; keep the generic ones |
| `scripts/game/save_manager.gd` | Everything (guild, colosseum, market, pets, library...) | Drop. If BE needs persistence, write a small meta save (records, unlocks) over the same `FileStore` + atomic write idea |
| `scripts/core/enums.gd` | `CompanionOrder`, `Stance`, `ItemCategory` (market), `BoutTier`, `FeatKind`, `EncounterKind`, `DungeonKind.DAILY/BOUT/ABYSS`, `RunEnd.LEFT_SAVED/LEFT_UNSAVED/WON/YIELDED`, `InteractKind.STASH/STAIRS_DOWN/EXIT/ENCOUNTER/CHAMPION_DOOR` | New BE enums: `InteractKind {NONE, CHEST, TRADER, QUEST_GIVER, FOUNTAIN, STRUCTURE}`, `RunEnd {NONE, BOSS_SLAIN, DIED, CORRUPTED, ABANDONED}` |
| `scripts/core/visual/*` | `floor_changed`/`floor_change_at`, `turn_actors` of members | Drop the floor change. Keep `TERRAIN` (destroyed structures, opened paths) and `boss` |
| `scripts/core/util/seed_service.gd` | Stream names per floor (`generation:<f>`...) | Rename for one world: e.g. `world`, `biome`, `spawn`, `loot`, `combat`, `dodge`, `respawn`, `boss`, `quest` |
| `data/` | `guild`, `hall`, `market`, `smith`, `pets`, `colosseum`, `abyss`, `champions`, `encounters`, `feats`, `library`, `stealth`, `weekend`, `traps` | Not copied |
| Cues | `crowd_*`, `fanfare_bout`, `party_*`, `abyss_whisper`, `toll`, `jingle_daily`, `jingle_record`, `stash_open`, `stairs_down`, `exit_door`, `jingle_floor_clear` | Repurpose: `encounter_chime` → NPC quest offered; `jingle_record` → quest complete; `fanfare_bout` + `crowd_roar` → boss defeated; `toll` → defeat by corruption; `jingle_floor_clear` → the boss's lair found |
| UI | `scripts/ui/{guild, market, colosseum, abyss, library, graveyard, party}`, main menu screens | Not copied, except as building blocks (below) |

**Dropped-feature code that is a reusable building block for BE:**

- **Encounters** (`scripts/core/encounters/*`, `scripts/ui/windows/encounter_window.gd`):
  - a world prop whose window opens on a bump or a click, at no turn cost; its act validates, refuses inline or
    submits one turn;
  - `EncounterKind.MERCHANT` ("three wares for gold") → **traders**;
  - `FOUNTAIN` ("Restores your health and mana in full", then Cursed in DD) → **fountains**;
  - the window's staged opening (picture well BOUNCE from 6 px above, title, text, choice buttons) and
    `encounter_chime` → **NPC quest dialogs**.
- **Market UI and payment feel** (`scripts/ui/market/*`, `UiSounds.payment`): the trader store panel (buy/sell
  rows, payment cues, coin flights, count-ups).
- **Boss lairs** (`scripts/core/levels/{bosses, boss_room, boss_theme, hazards}.gd`, `BossKi`, `BossStorm`,
  `BossBackdrop`, `FloorBanner.show_boss`):
  - BossTheme = biome + aura colour + summon + kinds/families: the same shape as BE's "each boss has its own biome and
    minions";
  - the lair is revealed at first sight (DECISIONS BL6);
  - burning ground for a dragon.
- **Abyss tall bosses' backdrops** (`giygas_backdrop.gdshader`, `cosmos_backdrop.gdshader`): the Lovecraftian boss's
  corrupted zones; the void becoming the backdrop.
- **Colosseum fanfare** (`scripts/ui/play/bout_fanfare.gd`, `hit_stop_finale`, `victory_*` timings,
  `Audio.swell_ambience`): the boss-defeated victory sequence.
- **Colosseum bout cards** (3 cards bouncing up 6 px, 0.05 s apart) and **party select** (cards bouncing from 8 px,
  dolls hopping, flights): the Boss Selection and Character Selection screens.
- **Run summary sequence** (`scripts/ui/menu/run_summary_screen.gd`): lines 0.12 s apart, count-ups, stamps,
  confetti; the victory and defeat summary.
- **Feats and Library stamps** (`ui_stamp` + 3 dust puffs, 2-px drop over 0.08 s): side-quest completion.
- **Menu hall** (`scripts/ui/menu/menu_hall.gd`, `menu_hall_light.gdshader`): a lit diorama behind the main menu
  (e.g. the chosen boss's lair).
- Not mine but noted: auto-allocated attribute points, abilities unlocked by level, and quest records are covered
  by the stats/progression and skills readers.

---

## 5. Recommendations for Boss Extermination

### 5.1 Verdicts on the spine

| System | Verdict | Why |
|---|---|---|
| Layers (core / game / view / ui) and the record-then-replay model (`VisualEvent` → `ReplayPlayer`) | **Reuse as-is (pattern)** | It is what makes juice cheap and safe: every effect is presentation, the simulation never waits, hit-stop holds the replay clock, not the game. Instant speed and fast-forward come free |
| `SeededRng` + `SeedService` | **Reuse** (new stream names) | Reproducible maps per boss (a seed shown and shared), reproducible bugs, golden tests. Presentation stays unseeded |
| `Pathfinder`, `LineOfSight`, `Fov`, `Dir8`, `HookRegistry`, `Stat` | **Reuse** | Small and decoupled. Raise or scope `Pathfinder.MAX_EXPLORED` (4096) for long travel on a big map |
| `TurnSystem`/`Scheduler`/`Action` | **Adapt** | Strip party, sneak, stash and descend. Add an **active radius** (only actors within N cells of the hero, or awake, act each round; far ones sleep or tick cheaply) and the corruption timer |
| `RunSession`, `RunQueries` | **Adapt (rewrite slim)** | 1,996 + 1,038 lines heavy with dropped features |
| `DB` / `.tres` content with ids | **Reuse pattern** | Boot validation catches broken content early |
| `Settings`, `Audio` + `SoundCue`, `UiSounds` | **Reuse** | Generic, data-driven, tested |
| `DisplayScale` | **Adapt** | New base size (§5.2) |
| `App`/`boot` | **Adapt** | New flow: main menu → boss select (with Random) → character select → world → summary |
| Replay files (`visual_timings`, `beat_compiler`, `replay_stage`, `replay_world_stage`, `replay_cues`, `replay_bursts`, `replay_player`) | **Adapt** | Rescale pixel values (§5.3). Make beats whose actor and targets are all unseen **non-blocking** (DD's compiler blocks on any motion: fine in DD where all enemies fight the hero, but an open world has off-screen monster-vs-creature fights, fleeing animals and the Lich's off-screen spawns) |
| `DungeonView` + `TerrainView` + `FogView` | **Rewrite for an open world** | DD draws one canvas item with every tile of a ≤ 40×40 floor and a fog of row runs. A big map needs chunked drawing (TileMapLayer with quadrants, or 16×16-cell chunk nodes) and a fog drawn as one shader quad over an R8 explored/visible texture (`WorldLight` already samples such masks) |
| `EntityView`, `EntityBars`, `FxLayer`/`FloatingText`, `ProjectileFx`, `CameraRig`, `ScreenFx` | **Adapt** | Cell 128, drop paperdoll/sneak/party; `CameraRig.SIDEBAR_WIDTH` 240 must follow BE's HUD |
| `PixelBurst` + `BurstDef` + bursts | **Reuse** (rescale) | Data-driven, budgeted, pixel-exact, settings-aware |
| Shaders (`flash_white`, `dither_dissolve`, `screen_wipe`, `rarity_glint`, `vignette`) | **Reuse** | Small and independent |
| `BossKi`, `BossStorm`, `BossBackdrop`, `BossTheme`, boss banner and entrance | **Adapt** | Made for exactly this (§5.6) |
| `WorldLight`, `LootAura`, `BloodView` | **Adapt later (v2)** | High value, but the light assumes a dark dungeon (an outdoor world may want day light), and blood needs 128-px decals (DCSS ones are 32 px) |
| `UiSpring` | **Reuse + extend** | Add scale and rotation channels for DH-style hovers (§5.5) |
| `UiMotion`, `UiOpening` | **Reuse the core** (visual offsets, vanish, count-up, press); `UiOpening` later | |
| Tooltips (`Overlay` + `tooltip_*` + builders) | **Reuse** (kept feature) | Rescale for the new canvas |
| `check_scripts.gd`, `test_runner`, `test_case`, `godot_locked.sh` | **Reuse as-is** (rename lock prefix and env vars) | Cheap and proven on this exact machine |
| `retro_sfx.gd`, `retro_music.gd` + scripts | **Reuse** | 81 sounds and all the music were made without downloads. The user prefers Claude to pick sounds itself (memory note `sound-choices-feedback.md`) |
| Theme painter / `game_theme.tres` | **Adapt or replace** | Tied to a 960×540 pixel UI (Pixeloid 9 px). See §5.2 |
| SaveManager, TimeService, save editor, dailies, smoke check | **Drop** (smoke check later) | |

### 5.2 Rendering with 128×128 cells

**The art.** I measured `BE:docs/sprites/*.png` (System.Drawing):

- every file is 128×128 RGBA;
- only 5-52 % (mostly 10-35 %) of opaque 2×2 blocks are uniform, so this is **native 128-px pixel art**, not
  upscaled 32/64-px art;
- 19-302 colours per sprite, but the "illuminated" variants 22-26 have 846-1,543 colours (glow gradients).

So the art must be drawn at 1:1 (or at whole multiples) to stay crisp.

**What the screen shows** at 1:1 (cells across × cells down):

| Canvas | Full canvas | With a sidebar of DD's proportion (480 px at 1920) |
|---|---|---|
| 1920×1080 | 15 × 8.4 | 11.25 × 8.4 |
| 2560×1440 (factor 1) | 20 × 11.25 | |
| 1366×768 | 10.7 × 6 | |

For comparison:

- DD shows about 22.5 × 16.9 cells (a 720×540 map area, FOV radius 8 = 17 cells across).
- DH shows about 13.5 × 6 cells: `DH:Scenes/Game.unity` orthographic size 4 = 8 world units tall; cells 1.05 × 1.3
  units (`DH:ScriptableObjects/Resources/MapData.asset`); map −10..10.

**Recommended:**

- `viewport` 1920×1080; `stretch canvas_items` / `expand`.
- DD's `DisplayScale` rule with `BASE_SIZE` (1920, 1080) and a `MIN_LOGICAL_SIZE` of about (1280, 720): ×1 at
  1080p and 1440p, ×2 at 4K.
- Nearest filter, pixel snapping, `use_oversampling = false`.
- World sprites at 1:1. A 1080p player then sees about 15×8 cells, slightly more than DH.
- The HUD as overlays (corner panels and a bottom ability bar), not a sidebar that eats a quarter of the map.
- If more view is wanted, a camera zoom of 0.5 (64 px/cell, about 30×17 cells: DD's view) or 0.75 (about 20×11)
  needs downscaled art. Nearest at exactly 0.5 drops every other texel. That calls for linear filtering with mipmaps,
  or a "sharp bilinear" pixel-AA canvas shader (sample at `(floor(uv·size) + clamp(fract(uv·size) / fwidth(uv·size),
  0, 1) − 0.5) / size` with a linear sampler). **This is a GDD decision** (§6).
- **UI at 1920×1080:** to keep DD's pixel UI language, double every token:
  - fonts: Pixeloid 18, Silkscreen 16 and 32, Jersey 38, 74 and 112. Doubles of the measured sizes stay
    pixel-exact;
  - theme boxes and margins ×2 (the painters can nearest-upscale their PNGs);
  - cursors 32×32.
  - Or design a new UI for the 128-px art.
- **Single grid constant.** `CELL = 32` is duplicated in 9 view files:
  - `dungeon_view.gd` (`CELL_SIZE`), `terrain_view.gd`, `fog_view.gd`, `blood_view.gd`, `cell_overlays.gd`,
    `fx_layer.gd`, `fx/loot_aura.gd`, `fx/world_light.gd` (and its shader's `cell_size`), `fx/boss_ki.gd` (`TILE`);
  - plus `EntityView` (`AURA_SIZE` 32, `AURA_CENTER` (16, 17), `%Head` (0, −32)), `EntityBars` (30×5 at (1, 27)),
    `menu_hall.gd`, the map overlay's pitch and the minimap's px per cell.
  - Use one constant (e.g. `Grid.CELL := 128`) from day one.
- **Z order:** 128×128 sprites fit their cell, so DD's fixed z by category is enough (ground 0, corpse 1, pile 2,
  prop 3, actor 4, hero 5, lunging 6).
  - Trees and rocks drawn taller than a cell, or a boss drawn bigger than 128 px, need either DD's head-child trick or
    Godot `y_sort_enabled` on one actors-and-obstacles layer with sprite origins at the feet.
  - DD has no multi-cell entities (one entity = one cell).
- **Renderer:** keep **GL Compatibility**. This dev machine is ARM64 with an Adreno X1-45 GPU, and DD proved
  Compatibility there. Export both x86_64 and arm64 (templates are installed).

### 5.3 Converting DD's pixel values to 128-px cells (times stay the same)

- **World-space** distances keep their proportion to the cell: **×4**.
- **Screen-space and UI** values keep their proportion to the canvas: **×2** (from 960 to 1920).

| DD value (32-px cell, 960 canvas) | BE suggestion (128-px cell, 1920 canvas) |
|---|---|
| Lunge 11 px (diagonal 8+8) | 44 px (32+32) |
| Bump 6 px | 24 px |
| Cast recoil 2 px | 8 px |
| Spawn drop 2 px | 8 px |
| Tick shake [2, −2, 1, 0] (crit [3, −3, 1, 0]) | [8, −8, 4, 0] ([12, −12, 4, 0]) |
| Recoil KNOCK 2 / crit 3 / hero 1 px; kicks 90/180/300 px/s; `MAX_KICK` 300 | 8 / 12 / 4 px; kicks 360/720/1200; `MAX_KICK` 1200 (or switch to a scale/rotation knock, §5.5) |
| Number rise 16 px (crit 32); stack lift 12/20 | 64 (crit 128); 24/40 (font-relative, ×2) |
| "Level N!" rise 24 px; boss entrance drop 18 px | 96 px; 72 px |
| Enemy bar 30×5 at (1, 27); bar knock 1/2 | 120×10 at (4, 108); 4/8 (or 2/4) |
| Pile hover lift 1 px | 4 px (or a DH-style scale pop) |
| Particle size 1-2 px | 2-4 px (texel-true at 2, cell-proportional at 4). Speeds and gravity ×4: sparks 280-520 px/s, blood 240-600 px/s with gravity 2,800. Floor lines 4-28 → 16-112 px |
| Projectile 576 px/s (18 cells/s) | 2,304 px/s; keep the clamp 0.08-0.35 s |
| Loot glow 20×6..30×12 at foot 26; beam 48 px | 80×24..120×48 at foot 104; beam 192 px |
| Light radii: hero 160, torch 112, loot 48/64/80 px | 640, 448, 192/256/320 px |
| `BLINK_DISTANCE` 48 px (1.5 cells) | 192 px |
| Camera shake max Gentle 2 / Full 4 px | 4 / 8 px (×2 screen) or 8 / 16 px (×4, the same feel per cell); tune by eye |
| Damage band 3 px; vignette 24 px; edge shade 64 px | 6, 48, 128 px |
| UI springs: SNAP from 4/6; HOP lift 1; KNOCK 1/2/3; window rise 4; toast rise 6 | 8/12; 2; 2/4/6; 8; 12 |
| Flight icon 16 px; flight lift 20 px; click ripple 6 → 19 px | 32; 40; 12 → 38 |
| Cursors 16×16 | 32×32 |

### 5.4 Open-world adaptations of DD's machinery

- **Terrain:** use a `TileMapLayer` (a 128-px atlas, rendering quadrants for culling) or chunk nodes, not one
  canvas item for the whole map. Terrain variants stay a cell hash (DECISIONS P5).
- **Fog:** keep DD's per-cell `explored`/`visible` PackedByteArray and the 0.12-s cross-fade, but draw the fog as one
  shader pass over R8 textures.
  - World map: render explored cells into an `Image` (1 px per cell), updated incrementally, and draw it scaled with
    nearest filtering.
  - DD's MapPainter draws per-cell rects: fine at 28×28, too slow at 200×200.
- **Biome tint and music per region:**
  - DD tints the whole World with one `CanvasModulate` per floor and plays music by the floor's biome.
  - In BE, tween the tint toward the biome under the hero (about 1 s).
  - Call `Audio.play_music(Audio.music_for_biome(id))` and `play_ambience(...)` on biome change: the 2-s
    crossfade is already there.
  - The boss's exclusive biome gets its boss track.
- **Simulation scope:** `TurnSystem` resolves every turn taker each round, and A* costs about 0.9 ms per query on
  28×28. An open world with dozens of roaming creatures needs:
  - an awake set (within aggro and hunt radius, or hunting);
  - throttled pathing for far actors;
  - a budget test like DD's `CHASE_BUDGET_RATIO`.
- **Replay pacing:** only the visible world should take time. Off-screen beats should be zero-length, while their
  events still update the log, the map markers and the corruption state. Off-screen spawns are already non-blocking in
  DD.
- **Floor-change machinery** (curtain, stairs sink, `floor_changed` batches): drop. The scene's wipe (`screen_wipe`)
  serves the start, victory and defeat transitions.
- **Persistence:** DD has **no mid-run save**. A run is short and an interrupted run is discarded. A long open-world
  hunt may need save and resume, which DD's core cannot do today (no world serialization; only profile records).
  This is a scope decision (§6).

### 5.5 Juice plan for the prototype ("must be juicy")

**Tier 1, the first playable** (largest feel per effort; all presentation-only on the replay):

1. The **Audio** service with SoundCues. Generate cues with `retro_sfx.gd` recipes: swings, hits by body, deaths,
   casts and impacts by element, pickups, chest, level-up and boss jingles, UI hover and click. Include ducking and
   the Master limiter.
2. **Hit-stop** (2/4/6/18 frames rule) and **trauma shake** (trauma², decay 1.8/s, along the blow).
3. **Hit flash** (`flash_white` with element colours) plus **recoil knock** plus **numbers** (pop/hop, crit
   outline, stacking) plus enemy **HP bar** ghost and knock.
4. **Deaths:** kill flash, then `dither_dissolve` with a family burst, or a corpse tint.
5. **PixelBurst** with about 20 bursts (sparks, blood, bone, dust, the 6 element bursts, heal, level-up, chest,
   coins, XP orbs, boss ki), and **flights to the HUD** with count-ups.
6. **Springs on hover** for everything the cursor can point at:
   - world entities: monsters, bosses, chests, NPCs, traders, fountains, piles, structures;
   - UI slots and buttons;
   - tooltips popping in.
7. **Scene wipe** transitions; the **low-HP vignette and heartbeat**; the **level-up pillar**, "Level N!" and jingle;
   **ability unlocked** sparkle and a banner.
8. **Boss presentation:** banner on first sight, entrance (fade + drop + roar + trauma 0.75), ki aura in the boss
   colour, a 0.30-s death hold with a victory fanfare (the bout fanfare's timeline).

**Tier 2:**

- loot aura and rarity glint;
- staged openings for the boss and character select screens;
- blood droplets and dots (needs 128-px decals);
- torchlight or day light;
- biome music and ambience crossfades;
- boss storm and backdrop;
- the summary sequence with stamps;
- the full settings matrix (Reduce flashing, Interface motion, Particles, Blood, Light).

**DH-style hover springs on DD's UiSpring:**

- `UiSpring` already integrates any `Vector2` with whole-pixel rounding. Add channels `scale` (target `Vector2.ONE`)
  and `rotation` (radians in x) whose `apply` sets `CanvasItem.scale` and `rotation` **without rounding**.
- Port DH's tuning:
  - scale: k 150 / c 10 (f ≈ 1.95 Hz, ζ ≈ 0.41);
  - icon rotation: k 600 / c 16 (f ≈ 3.9 Hz, ζ ≈ 0.33);
  - on hover: a scale velocity of −3/s (squash, then rebound) and a rotation kick toward the cursor's side;
  - slots: target scale 1.2 while hovered; tooltips: scale velocity +3 on show.
- Keep DD's fixed 1/240-s stepping, the 64-spring cap, the world/UI clocks (the hit-stop holds world springs) and the
  Calm/Off settings.
- Scaling or rotating 128-px nearest-filtered art duplicates texel rows (DD's reason to forbid it). With 128-px
  sprites the artefact is proportionally 4× smaller than in DD. If it still shows, apply the pixel-AA shader to
  sprites that spring.
- Keep the DD rule: **motion moves only the drawing**. Never move a click target or delay input.

### 5.6 Bosses with DD's building blocks

| Boss | Aura and colour | Entrance and presence | Signature presentation |
|---|---|---|---|
| Lich King (dark blue) | Ki in dark blue (cf. `boss_theme.undead` (0.56, 1.0, 0.72), cocytus (0.55, 0.85, 1.0)) | Banner + entrance + `die_undead`-style roar | Each off-screen undead spawn could pulse the world map, with a cold toll cue on spawn waves; corruption tint toward blue |
| Armored blue lizard ("cold presence") | Ki in ice blue | `cold presence`: a frost burst (`frost`) ticking around it; a `status_tint` frozen look on the hero when inside its aura | Armour hits throw `sparks` (body `armour`); a "Blocked/Resisted" word popup |
| Lovecraftian purple creature | Ki in violet (cosmos (0.74, 0.58, 1.0)) | `cosmos`/`giygas` backdrop shaders as the void of its corrupted zones, with a 12 % veil | Tentacles spawning: `TERRAIN`/`SPAWN` events with `wisps_dark` and `arcane` rings; converting a creature to its "illuminated" form: a dissolve-and-reappear (`dither_fade`) with `motes_holy` gold sparks and a chime |
| Red dragon | Ki in fire orange (dragon (1.0, 0.58, 0.22)) | Entrance with embers; storm swapped for falling ash or embers | Fire breath: a cone `blast_burst` in fire colour, a cast light flash, burning ground (`Hazards` + a cloud-fire sprite) |

All bosses: the death hold of 0.30 s (`hit_stop_finale`), `boss_death`, trauma 0.90, then the bout-fanfare
victory sequence (crowd swell, petals → embers or confetti, hops, VICTORY stamp, rewards count-up). The
`VisualEvent.boss` flag already carries what the replay needs.

### 5.7 Tooling and process for BE

- Godot **4.7.2** Steam editor at `C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\godot.windows.opt.tools.64.exe`
  (x86_64, emulated on ARM64). Use `config/features ("4.7", "GL Compatibility")`.
- Copy `tools/dev/godot_locked.sh`. Rename the lock and APPDATA prefixes (e.g. `bossext_`) and the env flag
  (`BE_AUTOMATED`), so DD and BE runs never share a lock or `user://`.
- From the first commit, gate every change on `check_scripts.gd` → `CHECK OK` (with `-d --ignore-error-breaks` for
  warnings) and a small `test_runner` suite: RNG, grid utilities, the turn loop, one golden sim later.
- Keep `.gitattributes` LF and the `.gitignore` of DD.
- Juice is tuned by data: `VisualTimings` (`.tres`), `BurstDef` and `SoundCue` files. For tuning sessions, DD
  recorded real-speed videos with `--write-movie <file>.avi --fixed-fps 60` (Movie Maker) and a `perf_*` state. Claude
  cannot hear, so sounds are chosen by recipe and offered as an optional preview, not a big board.

---

## 6. Open design questions

1. **Zoom and resolution.** Draw the world at 1:1 (128-px cells, about 15×8 cells visible at 1080p, DH-like), or
   zoom out (0.75 ≈ 20×11, 0.5 ≈ 30×17 = DD's view) with smoothed downscaling? Should the player control zoom with
   the wheel? The answer bounds sight, aggro and hunt radii: at 1:1 only about 4 rows show above and below the hero.
2. **Pixel purity vs DH's springs.** Is DH's scale and rotation "squash and wobble" on hover wanted on world sprites
   (needs a pixel-AA shader or linear filtering for clean results), or DD's whole-pixel lift and knock only, or both
   (scale on UI, translate in the world)? Which things react to hover: every map element, slots, buttons, tooltips?
3. **UI scale and style.** Reuse DD's Torchlit Stone skin doubled for a 1920×1080 canvas (fonts ×2, boxes ×2), or a
   new UI that matches the 128-px art? Sidebar (DD) or overlay HUD (more map)?
4. **Off-screen time.** Should off-screen creature actions (fights, fleeing, spawns, conversions) take zero replay
   time? Should off-screen events be summarised in the log or on the world map?
5. **Simulation radius.** How far from the hero do monsters and creatures act each round? Do far ones freeze, roam
   cheaply, or simulate fully? This affects performance and the Lich King's "spawns across the map".
6. **Save and resume.** Is a run long enough to need save and quit (DD has none), or is a run one sitting?
7. **Seeds.** Keep deterministic seeded maps (show the seed, replay a map, share it), or not? It costs little if the
   core keeps DD's stream discipline.
8. **Juice scope for the prototype.** Which of Tier 1 and Tier 2 (§5.5) ship first? Is blood and gore in tone
   (DD's Blood setting: Off, Light, Full)?
9. **Lighting.** An outdoor open world: keep DD's torchlight model (dark ambient plus lights), use day light, or make
   corruption darken the world over time (ambient tied to the corruption timer)?
10. **Corruption feedback.** How should the rising corruption timer feel? Options: banners at thresholds, a world
    tint shift, an edge vignette, a music layer or track change, a heartbeat-like drone, the map showing the boss's
    spread.
11. **Boss scale.** Do bosses occupy 1 cell (the art is 128×128) or 2×2 cells drawn at 256 px? DD supports neither
    multi-cell entities nor y-sort.
12. **Music source and mapping.** Synthesize with DD's `retro_music.gd` (chip style) or source other tracks? Music
    per biome, per boss, or per threat state?
13. **Settings in v1.** Which accessibility toggles ship from the start? Suggested minimum: Screen shake, Hit pause,
    Particles, Reduce flashing, Animation speed, volumes.
14. **Targets.** Windows x86_64 and ARM64 (the dev machine is ARM64)? Keep the GL Compatibility renderer?
15. **Tall obstacles.** Do trees and rocks overflow their cell upward (then y-sort, and fade when the hero stands
    behind, DD's TM7 idea)?
16. **Automated testing.** How much for a prototype? Suggested: `check_scripts` + core unit tests + one golden sim;
    no UI or autoplay suites yet.
