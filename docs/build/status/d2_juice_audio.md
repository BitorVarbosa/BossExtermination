# D2 juice tier 1 and audio: status (2026-11-30)

Step D2 of phase D (`M3A_PLAN.md`; GDD §16.14 juice tier 1, §16.4-16.10, §16.13, §17.9; §20.3 M3a "Feel and sound":
juice tier 1, DD cues plus the new cues the slice triggers, biome ambience and music beds). Owned files: the replay
(`scripts/view/replay_player.gd`, `scripts/view/replay/**`), `scripts/view/fx/**` and `data/fx/**`, the Audio service
(`scripts/game/audio.gd`, `scripts/game/audio/**`), `data/audio/**`, `assets/audio/**`, `tools/audio/**` and their
tests. Not committed (the gate commits the wave).

## 1. What is done

| Part | Files | GDD |
|---|---|---|
| 24 new cues, retro recipes (DD's chip palette, every in-run pitch on the D grid) | `tools/audio/retro_sfx.gd` (recipes), `assets/audio/retro/*.ogg` (+ `.import`), `data/audio/cues/*.tres` | §16.13, §17.9 |
| Cues retired with their features | `abyss_whisper`, `crowd_cheer`, `crowd_gasp`, `crowd_roar`, `jingle_daily`, `stash_open`, `exit_door`, `door_open`, `stairs_down`, `step_wood` (cue files, their 9 sound files and their recipes); DD's `arena`, `halls`, `underworld`, `wilds` tracks and `crowd`, `drips`, `marsh`, `nest` loops (files, data, recipes and the helpers only they used) | §17.9 "Dropped" |
| `SoundCue.duck_db` (additive) and the service's dip by depth: a boss cue dips the music -9 dB for its length, a jingle DD's -6, the deeper of two sounding wins | `scripts/game/audio/sound_cue.gd`, `audio.gd` | §17.9 "Every boss cue ducks the music −9 dB" |
| Music beds: Heartland Meadow (D Mixolydian, a flute-like square over a plucked arpeggio), Whispering Woods (D Dorian, plucked triangle), the Necropolis (D Phrygian, Morvath's descending motif A G F Eb, a far bell); Morvath's battle stem (L7: drums and a low pulse on D). One grid: 84 BPM, 4/4, 32 bars, **2,925,714 samples each** (91.43 s at 32 kHz), so they stay beat-locked | `tools/audio/retro_music.gd` (`bed_meadow`, `bed_woods`, `bed_necropolis`, `morvath_battle`; instruments `drone_tri`, `flute_sq`), `assets/audio/music/*.ogg`, `data/audio/music/bed_*.tres` (MusicTracks with their biomes) | §17.9 "Music" |
| `MusicLayers` (new, a MusicTrack): one hunt's stems (beds, stage layers L2-L6, battle stem); `data/audio/music/hunt_morvath.tres` (`boss_id = boss.morvath`, 3 beds, no layers, the battle stem) | `scripts/game/audio/music_layers.gd` | §17.9 "Implementation" |
| The hunt's music in the Audio service: `play_hunt_music(id, bed)` builds one `AudioStreamSynchronized` of every stem on a music deck (it crossfades with other tracks as any track); `set_music_bed` (2-s equal-power crossfade; a `play_music` of one of its beds does the same), `set_music_stage` (a layer fades over 4 s from the next bar line), `set_music_battle` (2 s, the bed dipping 4 dB under it); `hunt_music`, `music_bed`, `music_stage`, `music_battle`, `stem_gain`, `hunt_stream`, `next_bar_delay`, `layers_for_boss`. Stems of different lengths are refused at load. Defaults: `DEFAULT_TRACK` `bed_meadow`, `DEFAULT_LOOP` and `PREVIEW_LOOP` `meadow` | `scripts/game/audio.gd` | §17.9 |
| Ambience: new `meadow` loop (a breeze in the grass, far crickets, three kinds of birds; 40 s); DD's `forest` plays the Woods, `crypt` the Necropolis; `wind`, `lava`, `void` point at the M3b biomes | `tools/audio/retro_music.gd`, `data/audio/ambience/*.tres`, `assets/audio/music/ambience_meadow.ogg` | §17.9 "Ambience" |
| `HuntSoundscape` (new): the hunt's music on the bed of the hero's biome, the biome's ambience, the stage's layers, the battle stem while `BossSpawn.is_engaged()` (out 20 rounds after), the Necropolis's distant bell (`bell_far`, Ambience bus) every 20-40 s while the ambience plays; refreshed when the replay catches up, its stage at the stage banner's beat | `scripts/game/audio/hunt_soundscape.gd`; owned by `ReplayPlayer.bind` (hunts only) | §17.9 |
| Replay: the boss's first sight holds 0.10 s on its ANNOUNCE (the HUD's banner, roar and shake play with it) and sounds Morvath's wake accent; DD's champion roar on a boss line is DD's floor bosses' only now | `replay_player.gd`, `replay_cues.gd`, `visual_timings.gd` (`hit_stop_first_sight`) | §16.9 "First sight" |
| Replay: a Cursed Graveyard shatters: its kill always holds (`hit_stop_kill`), 24 shards in the hunt's colour (`shards`), trauma 0.65 (`trauma_structure`), `structure_shatter` + `morvath_shatter` instead of a death cry | same, `data/fx/bursts/shards.tres` | §16.9 "Structure shattered" |
| Replay: the boss's death: the finale hold (C2), a double burst of its own element (Morvath's shadow wisps instead of DD's embers), `boss_death` + `morvath_death`; then from its death beat (§16.10's t): its summons crumble from 0.30 s, 0.05 s apart (no kill flash), three waves of 30 motes turning from its colour to gold from 0.30 s (0.40 s apart), the hero hops 12 world px twice from 0.35 s (0.45 s apart) | same, `motes_tint.tres`, `motes_gold.tres`; `_Act.HOP`, `_Cue.amount` | §16.10 Victory |
| Replay: Charge's dash never joins the move wave; it crosses its cells at 0.06 s each, LINEAR, ends in its lunge, kicks dust up on each cell it leaves, whooshes (`dash`) instead of stepping | `beat_compiler.gd` (`is_dash`), `replay_player.gd`, `visual_timings.gd` (`dash_cell`, `dash_dust`) | §16.5 |
| Replay: SECOND WIND (a death ward's save) in gold at the level-up's title size with 24 gold motes and `second_wind` | `replay_player.gd`, `replay_cues.gd` (`is_ward_save`) | §16.4 |
| Replay: an ability learned throws 24 motes of its school round the hero, 0.30 s after the pillar (martial grey for the Warden) | `replay_player.gd`, `replay_bursts.gd` (`SCHOOL_TINTS`, `school_tint`) | §16.7 |
| Replay: footsteps by biome (soft in the meadow and the woods, stone in the Necropolis; `ReplayCues.BIOME_FLOORS`, DD's texture rule for DD's biomes); a meal's Nourished plays `eat`; the Coin Goblin's alert `goblin_cackle`; a searched clue site `clue_inspect` and a dust puff; a fountain drunk (its log line) `fountain_drink` and 16 blue motes; a Coin Sack opened `coin_sack_open` and a burst of coins; a quest turning READY `quest_ready`, a quest turned in `jingle_record`; Morvath's phase 2 his roar; an undead wave `morvath_wave` | `replay_cues.gd`, `replay_player.gd`, `motes_fountain.tres` | §16.6, §16.13 |
| Provenance | `assets/audio/licenses/SOURCES.txt` (regenerated from the files), `retro_sfx.txt`, `retro_music.txt` (D2 paragraphs): everything new is made by the project's own tools, no third-party material | — |
| Tests | new `tests/test_d2_juice_audio.gd` (15); `test_audio`, `test_music`, `test_world_audio`, `test_music_menus` (`drips` → `meadow`) follow the retired and new ids | — |

The cues the HUD already asked for through `Audio.has_cue` now sound: `stage_gong`, `intel_gain`, `region_discovered`,
`ability_learned`, `boss_roar_morvath` (and the Random reveal's `card_flip` and roar, `MenuMotion.cue`).

## 2. GDD §16.14 tier 1, item by item

| Item | State |
|---|---|
| Hit-stop, trauma, flashes, recoil, numbers and word popups, world HP bars, hit squash | DD's + C2 (×4 scale, boss hit, finale). D2: SECOND WIND's title-size gold popup; the first sight's and the structure's holds; the structure's 0.65 shake |
| Hover springs S1-S4, S6-S13, S15 with the AA path and Interface motion | C2 (S1-S4), C3/C4/C5 (UI). Not D2's files; not re-audited |
| Move, lunge, bump, projectile and blast tweens | C2's (×4). D2: Charge's dash (§16.5). Disengage's leap is the Ranger's (M3b) |
| Dissolve deaths with family bursts; ≈ 20 bursts | DD's; 51 BurstDefs now (4 new: shards, gold motes, tinted motes, fountain motes) |
| Flights and count-ups; chest open, pile glow, Rare+ flare and chime, the Legendary beam | DD's (C2 scaled). M3a has no Legendary |
| Level-up pillar and jingle; the ability-unlock flight and toast | DD's pillar and jingle; C3's flight and toast; D2: the school motes in the world |
| Low-health heartbeat and vignette | DD's HUD (`HeartbeatLoop`) |
| Stage moments, 75/90 % warnings, the corruption vignette | C3 (banners, toasts, ripple, vignette, bar), C2 (tint). D2: `stage_gong` exists; the stage layers' machinery (no Morvath layers: tier 2) |
| Boss first sight, entrance, ki aura | C3 (banner, roar, shake, boss bar), C2 (ki). D2: the 0.10-s hold, the wake accent, the roar's sound. Morvath's first sight has no DD entrance drop: GDD §16.9 gives the drop to the raid landing and the manifestation (M3b) |
| Structure shattered | D2 (above) + C3 (banner, tracker hop, pings) + core (guardians' "!") |
| Gate opened, manifestation, WARDED ripple, telegraphs | **Nothing in M3a triggers them** (Morvath has no gate and no ward; no M3a kit entry has a windup, `HuntBossBehavior`): not built |
| Victory, death and corruption sequences | C5's endings (UI) + D2's world beats of the victory (above) |
| DD window motion, the Hunter's Curtain, §16.12 menu motion | C1/C4/C5 (UI) |
| Cues for all of it | Every cue §16.13 names for an M3a moment exists (§3 lists the hooks still to make in UI files) |
| Sprite facing | C2 |

## 3. Numbers

- Cue table: 127 cues (DD's 113, minus 10 retired, plus 24 new). BurstDefs: 51.
- Audio on disk: 134 Ogg files, **4.9 MB** (GDD §17.9 budget ≤ 40 MB). New stems: `bed_meadow` 406,582 B,
  `bed_woods` 362,729 B, `bed_necropolis` 380,623 B, `morvath_battle` 328,931 B (each 91.429 s, mean -20.0 dB, peaks
  -3.8 to -6.8 dB, -21.6 to -22.6 LUFS); `ambience_meadow` 148,262 B (40 s). `retro_music.gd --check` on the decoded
  files: exact lengths, joins within the files' own steps (global 0.07-0.38, under 1).
- Render times (emulated editor): beds 26-32 s each, the battle stem 10 s, the meadow loop 3 s; the 24 cues at once.

## 4. Decisions where the GDD was silent

1. **The hunt's music is a MusicLayers that is a MusicTrack** (so the content checks file it in `data/audio/music` and
   Audio's music table holds it); its beds are plain MusicTracks too, so `music_for_biome` still names a bed and a
   bed can play alone (an arena run, the world scene's opening call). While the hunt's music plays, a `play_music` of
   one of its beds changes the bed inside it.
2. **The soundscape lives in the replay** (`ReplayPlayer.bind` makes it for a hunt; `bind_stage` never does): the
   replay is the presentation's clock and knows when the screen caught up. The world scene (D4's) could own it.
3. **Accents by table**: `ReplayCues.BOSS_ACCENTS` names Morvath's four accents (BossDef.cues is empty in the data,
   and `data/bosses` is not D2's). The link from a boss to its music is `MusicLayers.boss_id`.
4. **Footsteps by table** (`ReplayCues.BIOME_FLOORS`): the BE biomes' BiomeTiles are placeholders and the Woods' ground
   texture reads as stone by DD's word rule; BiomeDef.footsteps stays unread.
5. **The replay voices the announcements the HUD does not** (first sight's accent, phase roar, undead wave, quest
   READY, quest done); HuntMoments keeps the stage gong, the warnings' toll, the region's and Intel's cues and the
   roar. A boss line no longer plays DD's champion roar in a hunt (it doubled the HUD's roar).
6. **A meal, a Coin Sack, a fountain and a clue site sound from the replay** (their events are the moment the picture
   shows), detected without a core change: the Nourished condition's popup on the hero, a gold PICKUP the hero takes
   from itself, `Pois.DRINK_LINE`'s log line, an OPEN of a `ClueSiteState` prop. A death ward's save is its gold word
   (`DeathWardPassive.SAVE_COLOR`).
7. **The bed dips 4 dB under the battle stem** (`MusicLayers.battle_bed_db`): §17.9 keeps the bed's drone and drops its
   melody, but the beds are one stem each.
8. **The stage layers are not composed**: §16.14 and §20.3 put "music stage and fight layers" in tier 2 (M3b). The
   service, the data and the tests carry them (a test MusicLayers with two layers checks the bar-line fades); the
   battle stem was made because the lead asked for it.
9. **The spot ambience deck** (campfire, fountain, surf, §17.9) is not built: tier 2 ("biome ambience" is tier 2 in
   §16.14; M3a's row asks for the biome loops, done).

## 5. The golden pins

Nothing in D2 touches the simulation (no core file changed): `test_golden_hunt` passes unchanged in D2's runs.

## 6. Known issues

- **The endings play the boss's death cue a second time.** The replay plays `boss_death` + `morvath_death` at the
  death beat (§16.10's t 0); `Endings._victory_blow` plays `BossDef.death_cue` again when its sequence starts, about a
  second later (request to D4).
- **The world scene stops the music and the ambience before the endings** (`WorldScene._on_run_ended`): §16.10's
  victory wants the ambience +6 dB for 3 s and the music ducked under the fanfare, CORRUPTED every layer cut but a
  drone (request to D4).
- **Nothing was heard.** The cues' and stems' wiring is checked by tests and the capture driver's log (bed, battle,
  stage); the stems' levels inside the `AudioStreamSynchronized` are set per frame with `set_sync_stream_volume`
  (Godot reads them at mix time), checked by state, not by ear. The new sounds are untuned first takes for the review.
- **A fountain drink shows no heal numbers**: the core restores HP and the pool without HP/NUMBER events (request to
  D1); the replay keys the drink on its log line.
- **Captures**: the replay's moments read on screen (below), but the 4-8-px shards and the motes are small at 1080p;
  the hero's hops are 6 canvas px. Tuning is for the review.
- `tools/audio/boards/*.tsv` (DD's listening boards) still name DD's retired cues: they are history, not content.

## 7. Requests

**D4 (scripts/ui/**, world_scene.gd):**
1. Hooks for the new UI cues: `trade_open` when a trader's TRADE tab opens; `rumor_buy` when a rumor is bought;
   `quest_accept` on a quest giver's Accept; `quest_progress` when an objective tracker row's count moves (its hop).
2. `ability_learned` 0.3 s after the level-up jingle (§16.7); it plays at once now.
3. `jingle_floor_clear` when the lair is found (Lair Intel reaches 3, §16.13 "Progress"); the warnings' `toll` at
   -10 dB for 75 % and twice at -4 dB for 90 % (§16.8; HuntMoments plays it once at the cue's -6 dB for both).
4. Do **not** add `quest_ready`, `jingle_record`, `eat`, `coin_sack_open`, `fountain_drink`, `clue_inspect`,
   `goblin_cackle`, `second_wind`, `dash` or the boss accents in UI code: the replay plays them.
5. `Endings`: drop the victory's own `boss_death` (the replay played it at the death beat).
6. `WorldScene._on_run_ended`: keep the ambience for the victory (`Audio.swell_ambience(6.0, 3.0)` at its 0.30 s) and
   let the endings fade it; for CORRUPTED, `Audio.set_music_battle(false)` and `Audio.set_music_stage(1)` leave the
   bed's drone before the fade. Optionally own the `HuntSoundscape` (now made by `ReplayPlayer.bind`).

**D1 (core):** record the fountain's restore as HP / MANA / NUMBER events (§16.6 "heal numbers for HP and the pool");
optionally a POPUP tag of its own for a death ward's save.

**Gate / content:** list Morvath's accents in `BossDef.cues` (`morvath_wake`, `morvath_wave`, `morvath_shatter`,
`morvath_death`) and let `ReplayCues` read them; `BossDef.music_bed`, `music_layers`, `battle_stem` and
`BiomeDef.ambience`, `music`, `footsteps` stay unread (the audio tables carry the links).

## 8. Checks (mirror `mirror_d2_juice_audio`)

| Check | Result |
|---|---|
| `tools/check_scripts.gd` with `-d --ignore-error-breaks`, everyone's current files | **CHECK OK 852 scripts, 20 scenes, 1 warning** (D3's `tools/balance/hunt_bot.gd:1207` UNUSED_PARAMETER; none in D2's files) |
| D2's and the audio tests (`test_d2_juice_audio`, `test_audio`, `test_music`, `test_world_audio`) | **all pass** (15 + 17 + 13 + 17) |
| The replay, view and hunt files (18 files: blood, hit feel, juice tune, loot aura, music menus, particles, replay compiler/player/world, world light, world view c2/fx/scene, HUD replay, play hunt, HUD hunt, play scene, golden hunt) | 269 passed, 1 failed (`test_music_menus`, the retired `drips`; fixed) |
| Whole suite, everyone's current files (205 files, 670 s) | **TESTS: 2477 passed, 1 failed**: `test_golden_hunt::test_the_bot_hunt_is_pinned_and_reproducible`, not D2's (§9) |
| Windowed captures (1920 × 1080, the dev hunt in the real world scene, a capture driver kept outside the repository) | 46 shots in the session scratchpad's `review_d2_juice_audio/` (below) |

The new scripts' and test's `.uid` files and the new sounds' `.import` files were copied back from the mirror.

### Capture notes (`review_d2_juice_audio/`)

- `02_fight_hit_*`: hits on Skeleton Spearmen and a Giant Rat at the camp: the crit "39!" over a dissolving skeleton,
  the damage band, the rat's blood and dissolve, a loot sack's glow; bones and blood remains stay.
- `03_levelup_*`: five levels at once (the driver's XP): the pillar and ring, the martial motes of Bloodthirst and
  Charge round the hero, the ability flights and toasts.
- `04_charge_*`: Charge across three cells into a Giant Rat: the arcane ring at the start, the dash, the kill.
- `05_first_sight_*`: "BOSS / Morvath, the Lich King / Lv 15", the boss bar, the "!" and the ki aura; the log line;
  the soundscape switched to the Necropolis's bed and the battle stem (the driver's log).
- `06_shatter_*`: a Cursed Graveyard dissolving in teal shards, "Level 7!", the destroyed banner cutting in.
- `07_boss_death_*`: Morvath's crit and dissolve in shadow wisps, the hero's hop, his raised skeletons crumbling, the
  gold motes over his bones, then the endings' MORVATH FALLS / VICTORY / "1,191 turns to spare".

## 9. Whole suite

Mirror `mirror_d2_juice_audio`, re-synced with everyone's files as they stood, imported: **TESTS: 2477 passed,
1 failed** (205 files, 670 s by the runner's `TIME` line; the Steam binary's exit crash after the result line, as
CLAUDE.md describes).

| Failure | Whose | Why |
|---|---|---|
| `test_golden_hunt::test_the_bot_hunt_is_pinned_and_reproducible` | not D2's: D1's core or D3's data | the bot hunt's state after 300 rounds differs from the pin. With the 20 core and data files D1 and D3 had changed (`scripts/core/**`, `data/world/chest_*.tres`) set back to HEAD in the mirror and every D2 file current, the golden file passes (3/3). D2 changes nothing the simulation reads; the gate re-pins on the combined tree |

Every D2 file passed: `test_d2_juice_audio` 15/15, `test_audio` 17/17, `test_music` 13/13, `test_world_audio` 17/17,
`test_music_menus` 3/3, and the replay, particle, blood, loot, light and world-view files.
