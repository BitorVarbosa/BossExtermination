extends "res://tools/screenshot/tune_states.gd"
## Milestone 21's captures for the screenshot tool (DECISIONS MJ6, MJ15; ARCHITECTURE §40.1 M17, §40.2; UI_DESIGN
## 33.2), built on MotionStates (whose strip helpers it inherits; since step 7 through TuneStates, whose real-speed
## scenes, sampler and marks the tuning's states reuse). Step 1's `springs_*` states play every spring site
## of UI_DESIGN 33.2 through the real scenes and save frame strips, each frame enlarged ×ZOOM with nearest filtering so
## a 1-px lift reads: <out>/<state>_<part>.png, frames left to right, one row per motion. Run windowed with Godot's
## --fixed-fps 60 before the "--", so each frame is 1/60 s of game time (the springs' 60-Hz frames of 33.2).
##
## The tool's window lies off screen, where the root viewport reads the OS pointer, so a hover is given as the engine
## gives it: the control's NOTIFICATION_MOUSE_ENTER and _EXIT (a tile's mouse_entered and mouse_exited signals, the map's
## hover through CursorHints.show_at); everything else goes through the sites' own calls (a drop's knock is the call
## SlotView._drop_data makes; the HP bar's knock a replayed HP event; the gold row's hop a landing of held gold).
##
## - springs_slots: a bag slot hovered (lift, shadow, glint) and left, then a drop's knock; a hotbar slot used (its
##   icon's knock) and its cooldown ending (the hop).
## - springs_hud: a command button hovered, the Bag button's knock, the gold row's hop as it counts, the level line's
##   3-px hop, the HP bar knocked by a hit taking 55 % of the health.
## - springs_world: the hero crits a Goblin (KNOCK 3 recoil, the bar's KNOCK 2, the crit number's stronger hop) and hits
##   it (2 px, 1 px, a hit's hop), the hit-stop holding them; a hovered pile lifting.
## - springs_windows: the Character window opening (SNAP from 4), its tab switch (SNAP from 6) and a dialog's pop.
## - springs_menu: the main menu's pointer sliding in as the focus moves down the column; a key cap lifting on hover.
## - springs_goods: a Market goods tile hovered (lift, shadow, glint) and left.
## - springs_party: a party frame's HP bar knocked by a hit taking 60 % (a standalone frame over the menu).
## - springs_calm, springs_off: the window's opening and a slot's hover at Interface motion Calm and Off.
##
## Step 2's `menus_*` states (DECISIONS MJ7; ARCHITECTURE §40.3; UI_DESIGN 33.3) record each complex menu's staged
## opening as the player sees it: the whole canvas (or the window's, the map's, the dialog's area) every second frame
## for 0.4 s from the call that opens it (12 frames, 1/30 s apart at --fixed-fps 60), saved as <state>_strip.png (4 a
## row) with its first four frames whole as <state>_f00.png to _f03.png for a zoomed look; a tab switch or a reopen
## adds <state>_tab.png or _reopen.png. Run them at --canvas=960x540 and 800x450.
## - menus_guild (and its Applicants tab), menus_market, menus_library, menus_colosseum, menus_abyss, menus_party,
##   menus_characters, menus_create, menus_graveyard, menus_settings (and its Audio tab), menus_help;
## - menus_window (the Character window, its Stats tab, a quick reopen), menus_map (the unroll), menus_escape,
##   menus_encounter, menus_door;
## - menus_calm, menus_off: the Guild at Interface motion Calm and Off.
##
## Step 3's `loot_*` states (DECISIONS MJ4; ARCHITECTURE §40.4; UI_DESIGN 33.4) show the loot aura:
## - loot_catacombs, loot_lair, loot_volcano, loot_temple: a row of piles, Common to Legendary, 2 to 6 cells from the
##   hero on the floor drawn as the biome (the darkest tint to the brightest), at each Dungeon light setting:
##   <state>_<full|soft|off>.png (the room round the hero, as the player sees it) and _zoom.png (the row ×3);
## - loot_flare: a Rare, an Epic and a Legendary dropped in view through the replay at the Normal speed (every frame for
##   0.6 s, ×4); loot_motes: the breath, the beam's drift and the motes over 2.4 s; loot_remembered: the row in view,
##   then remembered under the fog; loot_settings: Reduce flashing (still), Particles Reduced and Off (the ring);
## - perf_loot: frame times with 24 glowing piles in view, the aura shown and hidden, with vsync and unlimited (run it
##   without --fixed-fps).
##
## Step 4's `blood_*` states (DECISIONS MJ5; ARCHITECTURE §40.5; UI_DESIGN 33.5) play real fights (the hero's own
## blows through the keys, the monsters striking back) at the Normal speed, Particles and Blood Full, the blood's RNG
## seeded:
## - blood_fight: a long melee fight in the largest room, one foe of each body in turn (a Goblin, a rat, a cave spider,
##   a jelly, a beast skeleton, a clay golem), each struck until it dies (its health cut to 1 after three blows, setup
##   outside the rules, so the fight ends); strips ×2 of the Goblin's first blows (<state>_hits.png), its kill with the
##   pool spreading and the gush (×3, _kill.png), each other body's first blow and kill (_bodies.png), then the room
##   after the fight (_after.png, the BIG crop) and ×3 (_after_zoom.png);
## - blood_floor: a longer fight beside the stairs with a found trap and an Epic pile two cells from the hero, then the
##   floor as the player sees it (_after.png, _zoom.png ×3), and the same floor in the Catacombs (the darkest) and the
##   Marble Halls (the brightest);
## - blood_settings: the same crit kill at Blood Off, Light and Full and at Particles Reduced (strips ×3);
## - perf_blood: frame times with 4,000 dots on the floor and a fight's droplets landing, with vsync and unlimited, the
##   dots shown and hidden, and the cost of a hit's landings (run it without --fixed-fps).
##
## Step 5's `arena_*` states (DECISIONS MJ8; ARCHITECTURE §40.6; UI_DESIGN 33.6) win a real Colosseum bout (the fixture's
## Veteran bout with Brannoc, colosseum_states' _bout) at the Normal speed with every effect at the player's defaults
## (sound, music and the crowd, Particles Full, Hit pause, Interface motion Full; the petals' and coins' RNG seeded):
## every foe but one falls as setup, the last (its health cut to 1) to the hero's real blow, then the victory sequence
## plays out and the win is written; the summary that opens is shown from the result the scene handed on.
## - arena_victory: the whole canvas every third frame for 3.6 s from the key press: <state>_strip.png (every 0.1 s, at
##   half size), whole frames <state>_f<nn>.png at the kill, the hold's end, the stamp, the shine and the hops, the
##   coins and the clean stamp, and the petals lying; the banner ×3 from its drop to the clean stamp (_banner.png); the
##   arena ×2 at 1.5 s (_sand.png); then the summary's sequence (_summary.png, every 0.15 s at half size).
## - arena_settings: the same win at Reduce flashing, Particles Reduced and Interface motion Calm (_calm.png: no shine,
##   no hops, no drop, half the petals), then at the Instant speed (_instant.png: the short form).
## Under Movie Maker (--write-movie <file>.avi --fixed-fps 60) the mixer's and the UI's clocks are put on the frame
## clock first (tune_states' rule), so the movie's sound keeps the frames' pace.
##
## Step 6's `screens_*` states (DECISIONS MJ9, MJ10; ARCHITECTURE §40.7; UI_DESIGN 33.7, 33.8) play party select and the
## Library through their own calls (a pick is the screen's toggle_member, a hover the control's mouse_entered, a held
## arrow its key's echo events), Particles Full, and save strips (whole frames at half size, crops ×2 to ×4):
## - screens_party: the guild fixture (Brannoc in the last party, Sylla, Orrin wounded, Pip leaving; the pets): the
##   opening (_open, _open_cards, _open_count), Sylla picked into slot 2 (_pick, _pick_well), taken out (_drop), swapped
##   for Brannoc (_swap), slot 2 chosen and the locked third card pressed (_cards), a tile and a card hovered (_hover),
##   P (_pet), the payroll turning short (_short) and the start (_start, _start_cards);
## - screens_party_calm: a pick at Interface motion Calm (_calm);
## - screens_library: the library fixture: a found, a mastered and a locked enemy hovered (_hover), an item and a
##   property tile (_kinds), a page turn (_turn), held arrows (_held), the well's hop (_well), a book's caption (_tabs), a
##   tab switch (_tab), a ready chapter's row hovered (_row) and claimed (_claim, _claim_row, _claim_treasury);
## - screens_feats: an earned and a locked feat hovered (_hover), a title worn (_wear).
##
## Step 7's `tune2_*` states (DECISIONS MJ13, MJ15; ARCHITECTURE §40.8; docs/status/juice2_tune.md) put milestone 21's
## effects together with milestone 20's at real speed, every setting at the player's default (sound, music, ambience,
## Screen shake, Hit pause, Particles, Blood, Dungeon light, Interface motion), to be recorded one by one with Movie
## Maker (--write-movie <file>.avi --fixed-fps 60, windowed; the mixer and the UI on the frame clock, TuneStates' rule).
## They print TuneStates' TUNE lines (marks, voices, holds, one sample a frame) and "TUNE j <frame> ..." (JuiceSampler:
## the blood's dots, droplets and spreading pools, the loot aura's glows, lights and motes, the live springs and the
## driver's time a frame in µs):
## - tune2_melee, tune2_melee_fast: Goblins round the hero struck down with real blows, the first against a wall; a real
##   crit kill; a champion (Entity.champion set as setup) struck down for its two pools and its hoard; a centaur's
##   arrows on the hero; a real crit on the hero;
## - tune2_loot: a room of piles of every rarity walked into view by real steps (the flares and chimes), a champion's
##   hoard, a Goblin standing on a pile and one on the cell above another;
## - tune2_menus: every complex main-menu screen opened from home in turn, a tab of each that has one, Help, the
##   Character window and the map in a run;
## - tune2_party: party select from its opening to the start, the scene's wipe played as App plays it (App.await_hold,
##   then its fade) since the tool never changes scenes;
## - tune2_library: the Library's hovers, page turns, a held arrow, a tab switch and a claim;
## - tune2_bout: a won bout from the last blow to its summary;
## - tune2_extremes: Blood Off, Interface motion Off, Particles Off, Dungeon light Off and Reduce flashing, then Calm and
##   Blood Light; tune2_skip, tune2_instant: TuneStates' skip and Instant rounds with milestone 21's residues;
## - perf_juice2: perf_tune's busiest load plus 20 aura piles, 4,000 dots and a crit's blood every tenth frame, recoils
##   every sixth: frame times with vsync and unlimited, the springs' driver time, memory, and the first frame of the
##   complex menus (run without --fixed-fps, at each window size).
## - perf_menus (fix/menu-open-stall): the menus' switches from home, lighter than perf_juice2's: each screen's first
##   show in a fresh menu, then PERF_MENUS_SWITCHES switches each with nothing changed and as many after a change to
##   the save (the gold through SaveManager.replace_profile), then each screen's first show in a new menu (as after a
##   run): the switch call, the screen's own on_shown (MainMenu.last_shown_usec), its staged opening's start
##   (MainMenu.last_opening_usec) and the next frame drawn (run without --fixed-fps, at each window size);
## - menus_reopen (fix/menu-open-stall): the five screens' staged openings shown again, unchanged and after a change
##   (strips; run with --fixed-fps 60).
## - perf_library (fix/library-first-show): the Library's first show at launch, then in PERF_LIBRARY_MENUS new menu
##   scenes (as after a run), PERF_MENUS_SWITCHES switches unchanged and as many after a change, and the Items book's
##   first build (a tab switch): the switch call, on_shown, the opening's start, the next frame drawn and the longest
##   of the PERF_LIBRARY_AFTER frames after it (run without --fixed-fps, at each window size);
## - library_first (fix/library-first-show): the Library's staged opening on its first show in a new menu (a strip),
##   then the settled grid, a found tile hovered and a locked one (run with --fixed-fps 60).

const MarketStates := preload("res://tools/screenshot/market_states.gd")
const GuildStates := preload("res://tools/screenshot/guild_states.gd")
const LibraryStates := preload("res://tools/screenshot/library_states.gd")
const AbyssStates := preload("res://tools/screenshot/abyss_states.gd")
const GraveyardStates := preload("res://tools/screenshot/graveyard_states.gd")
const DungeonStates := preload("res://tools/screenshot/dungeon_states.gd")
## A staged opening's strip: this many frames, every second frame (0.4 s at 60 fps).
const OPENING_FRAMES := 12
## How much each strip frame is enlarged.
const ZOOM := 4
## Step 3: the loot aura's biomes, from the darkest tint (the Catacombs) to the brightest (the Marble Halls).
const LOOT_BIOMES := {
	"loot_catacombs": &"biome.catacombs",
	"loot_lair": &"biome.lair",
	"loot_volcano": &"biome.volcano",
	"loot_temple": &"biome.temple",
}
## A pile of each rarity, Common to Legendary.
const LOOT_ITEMS: Array[StringName] = [&"it.ankus", &"it.arbalest", &"it.agate_ring_of_wizardry",
	&"it.amethyst_ring_of_vitality", &"it.amulet_of_bloodlust"]
## The light settings each biome is captured at, and their names in the files.
const LOOT_LEVELS := {"full": Settings.LIGHT_FULL, "soft": Settings.LIGHT_SOFT, "off": Settings.LIGHT_OFF}
## The motes' presentation seed in the captures.
const LOOT_SEED := 20261108
## perf_loot: the glowing piles in view and how long each run is timed.
const LOOT_PERF_PILES := 24
const LOOT_PERF_SECONDS := 3.0
## Step 4: the blood's presentation seed in the captures.
const BLOOD_SEED := 20261109
## Step 4: the foes of blood_fight, one of each body, with the side of the hero each stands on.
const BLOOD_FOES: Array[Array] = [
	[&"enemy.goblin", Vector2i(1, 0)],
	[&"enemy.rat2", Vector2i(-1, 0)],
	[&"enemy.cave_spider", Vector2i(0, -1)],
	[&"enemy.jelly", Vector2i(0, 1)],
	[&"enemy.beast_skeleton", Vector2i(1, -1)],
	[&"enemy.clay_golem", Vector2i(-1, 1)],
]
## Step 4: blood_floor's foes, struck one after the other round the hero.
const BLOOD_FLOOR_FOES: Array[StringName] = [&"enemy.goblin", &"enemy.rat2", &"enemy.goblin", &"enemy.cave_spider",
	&"enemy.rat2", &"enemy.goblin", &"enemy.jelly", &"enemy.goblin"]
## Step 4: perf_blood's dots, timed runs and the blows a second it throws.
const BLOOD_PERF_DOTS := 4000
const BLOOD_PERF_SECONDS := 3.0
## Step 5: the petals' and coins' presentation seed, and arena_victory's recording: every ARENA_EVERY frames for
## ARENA_FRAMES frames (3.6 s at 60 fps) from the killing blow's key press, with the frames kept whole.
const ARENA_SEED := 20261110
const ARENA_EVERY := 3
const ARENA_FRAMES := 72
const ARENA_WHOLE: Array = [0, 7, 11, 17, 28, 50]

## Step 5: whether the mixer and the UI run on the frame clock (once a run, under Movie Maker).
static var _arena_clock_set: bool = false


func registry() -> Array[Dictionary]:
	var out: Array[Dictionary] = [
		{"id": "springs_slots", "about": "Springs: a bag slot's hover lift, shadow and glint, a drop's knock; a hotbar "
				+ "slot's knock and cooldown hop (strips)", "method": "s_springs_slots"},
		{"id": "springs_hud", "about": "Springs: a command button's hover, the Bag's knock, the gold and level lines' "
				+ "hops, the HP bar's knock (strips)", "method": "s_springs_hud"},
		{"id": "springs_world", "about": "Springs: the recoil, the enemy bar's knock and the numbers' hops of a crit and "
				+ "a hit; a hovered pile (strips)", "method": "s_springs_world"},
		{"id": "springs_windows", "about": "Springs: a window opening, a tab switch, a dialog popping on SNAP (strips)",
				"method": "s_springs_windows"},
		{"id": "springs_menu", "about": "Springs: the main menu's pointer sliding in; a key cap's hover lift (strips)",
				"method": "s_springs_menu"},
		{"id": "springs_goods", "about": "Springs: a Market goods tile's icon lifting over its shadow (strip)",
				"method": "s_springs_goods"},
		{"id": "springs_party", "about": "Springs: a party frame's HP bar knocked by the share lost (strip)",
				"method": "s_springs_party"},
		{"id": "springs_calm", "about": "Springs at Interface motion Calm: a window's opening and a slot's hover",
				"method": "s_springs_calm"},
		{"id": "springs_off", "about": "Springs at Interface motion Off: a window's opening and a slot's hover",
				"method": "s_springs_off"},
		{"id": "menus_guild", "about": "Staged opening: the Guild's roster, then its Applicants tab (strips)",
				"method": "s_menus_guild"},
		{"id": "menus_market", "about": "Staged opening: the Market's Buy page (strip)", "method": "s_menus_market"},
		{"id": "menus_library", "about": "Staged opening: the Library (strip)", "method": "s_menus_library"},
		{"id": "menus_colosseum", "about": "Staged opening: the Colosseum's bouts (strip)", "method": "s_menus_colosseum"},
		{"id": "menus_abyss", "about": "Staged opening: the Abyss (strip)", "method": "s_menus_abyss"},
		{"id": "menus_party", "about": "Staged opening: Choose your party (strip)", "method": "s_menus_party"},
		{"id": "menus_characters", "about": "Staged opening: character select (strip)", "method": "s_menus_characters"},
		{"id": "menus_create", "about": "Staged opening: character creation (strip)", "method": "s_menus_create"},
		{"id": "menus_graveyard", "about": "Staged opening: the Graveyard (strip)", "method": "s_menus_graveyard"},
		{"id": "menus_settings", "about": "Staged opening: Settings, then its Audio tab (strips)",
				"method": "s_menus_settings"},
		{"id": "menus_help", "about": "Staged opening: Help in the menu (strip)", "method": "s_menus_help"},
		{"id": "menus_window", "about": "Staged opening: the Character window, its Stats tab, a quick reopen (strips)",
				"method": "s_menus_window"},
		{"id": "menus_map", "about": "Staged opening: the map unrolling from the hero (strip)", "method": "s_menus_map"},
		{"id": "menus_escape", "about": "Staged opening: the escape menu's buttons (strip)", "method": "s_menus_escape"},
		{"id": "menus_encounter", "about": "Staged opening: a merchant's encounter window (strip)",
				"method": "s_menus_encounter"},
		{"id": "menus_door", "about": "Staged opening: a champion room's door window (strip)", "method": "s_menus_door"},
		{"id": "menus_calm", "about": "Staged opening at Interface motion Calm: the Guild in one block (strip)",
				"method": "s_menus_calm"},
		{"id": "menus_off", "about": "Staged opening at Interface motion Off: the Guild fading in place (strip)",
				"method": "s_menus_off"},
	]
	for id: String in LOOT_BIOMES:
		out.append({"id": id, "about": "Loot aura: a pile of each rarity in %s at Full, Soft and Off (crops)"
				% LOOT_BIOMES[id], "method": "s_" + id})
	out.append_array([
		{"id": "loot_flare", "about": "Loot aura: a Rare, an Epic and a Legendary dropped in view flare (strips)",
				"method": "s_loot_flare"},
		{"id": "loot_motes", "about": "Loot aura: the breath, the beam's drift and the motes over 2.4 s (strip)",
				"method": "s_loot_motes"},
		{"id": "loot_remembered", "about": "Loot aura: piles in view, then remembered under the fog (crops)",
				"method": "s_loot_remembered"},
		{"id": "loot_settings", "about": "Loot aura: Reduce flashing (still) and Particles Reduced and Off (strips)",
				"method": "s_loot_settings"},
		{"id": "perf_loot", "about": "Loot aura: frame times with 24 glowing piles in view, the aura on and off (run "
				+ "without --fixed-fps)", "method": "s_perf_loot"},
		{"id": "blood_fight", "about": "Blood: a long melee fight against every body (strips of the hits, a kill's pool, "
				+ "the bodies; the room after)", "method": "s_blood_fight", "timeout": 300},
		{"id": "blood_floor", "about": "Blood: the floor after a long fight beside the stairs, a found trap and a pile "
				+ "(three biomes)", "method": "s_blood_floor", "timeout": 300},
		{"id": "blood_pool", "about": "Blood: a rat's corpse, its pool spreading and its gush along the killing blow "
				+ "(strip)", "method": "s_blood_pool", "timeout": 120},
		{"id": "blood_settings", "about": "Blood: a crit kill at Blood Off, Light and Full and at Particles Reduced "
				+ "(strips)", "method": "s_blood_settings", "timeout": 120},
		{"id": "perf_blood", "about": "Blood: frame times with 4,000 dots and a fight's droplets (run without "
				+ "--fixed-fps)", "method": "s_perf_blood", "timeout": 120},
		{"id": "arena_victory", "about": "Colosseum fanfare: a Veteran bout's last kill, the 3-s victory sequence and the "
				+ "summary that opens (strips, frames, the banner ×3)", "method": "s_arena_victory", "timeout": 300},
		{"id": "arena_settings", "about": "Colosseum fanfare: the same win at Reduce flashing, Particles Reduced and "
				+ "Interface motion Calm, and at the Instant speed (strips)", "method": "s_arena_settings",
				"timeout": 300},
		{"id": "screens_party", "about": "Party select: the opening, a member picked, dropped and swapped, a slot chosen, "
				+ "a locked card, a hover, P, the payroll turning short, the start (strips)", "method": "s_screens_party",
				"timeout": 300},
		{"id": "screens_party_calm", "about": "Party select at Interface motion Calm: a member picked fades in place "
				+ "(strip)", "method": "s_screens_party_calm"},
		{"id": "screens_library", "about": "The Library: hovers on each kind of tile, a locked tile, a page turn, held "
				+ "arrows, the well, a book's caption, a tab switch, a chapter's row and its claim (strips)",
				"method": "s_screens_library", "timeout": 300},
		{"id": "screens_feats", "about": "The Library's Feats: an earned and a locked feat hovered, a title worn (strips)",
				"method": "s_screens_feats"},
		{"id": "tune2_melee", "about": "Tuning 2: a long real melee (Goblins against a wall, a real crit kill, a "
				+ "champion's two pools and hoard, a centaur's arrows, a crit on the hero) at Normal speed",
				"method": "s_tune2_melee", "timeout": 420.0},
		{"id": "tune2_melee_fast", "about": "Tuning 2: the same melee at Fast speed", "method": "s_tune2_melee_fast",
				"timeout": 420.0},
		{"id": "tune2_loot", "about": "Tuning 2: a room of piles of every rarity walked into view (flares, chimes), "
				+ "a champion's hoard dropped, monsters on and above piles", "method": "s_tune2_loot", "timeout": 420.0},
		{"id": "tune2_menus", "about": "Tuning 2: every complex menu opened in turn from home, with its tab, at real "
				+ "speed", "method": "s_tune2_menus", "timeout": 420.0},
		{"id": "tune2_party", "about": "Tuning 2: party select from its opening to the start through the scene's wipe",
				"method": "s_tune2_party", "timeout": 300.0},
		{"id": "tune2_library", "about": "Tuning 2: the Library's hovers, page turns, held arrows, a tab and a claim",
				"method": "s_tune2_library", "timeout": 300.0},
		{"id": "tune2_bout", "about": "Tuning 2: a won Colosseum bout at real speed and its summary",
				"method": "s_tune2_bout", "timeout": 300.0},
		{"id": "tune2_extremes", "about": "Tuning 2: Blood Off, Interface motion Off, Particles Off, Dungeon light Off, "
				+ "Reduce flashing; then Calm and Blood Light", "method": "s_tune2_extremes", "timeout": 420.0},
		{"id": "tune2_skip", "about": "Tuning 2: busy rounds skipped mid-effect (milestone 21's residues too)",
				"method": "s_tune2_skip", "timeout": 300.0},
		{"id": "tune2_instant", "about": "Tuning 2: the busy rounds at Instant (milestone 21's residues too)",
				"method": "s_tune2_instant", "timeout": 300.0},
		{"id": "perf_juice2", "about": "Tuning 2: the busiest scene with every effect on (blood at the budget, 20 aura "
				+ "piles, springs, particles, light, music), the springs' cost, the menus' first frames (run without "
				+ "--fixed-fps)", "method": "s_perf_juice2", "timeout": 300.0},
		{"id": "perf_menus", "about": "The menus' switches from home (fix/menu-open-stall): each complex screen's first "
				+ "show, then shown again unchanged and after a change, and in a new menu (run without --fixed-fps)",
				"method": "s_perf_menus", "timeout": 300.0},
		{"id": "menus_reopen", "about": "Staged opening shown again (fix/menu-open-stall): the Guild, the Market, the "
				+ "Library, the Colosseum and the Abyss with nothing changed and after a change (strips)",
				"method": "s_menus_reopen", "timeout": 180.0},
		{"id": "perf_library", "about": "The Library's first show (fix/library-first-show): at launch, in new menus "
				+ "as after a run, shown again unchanged and after a change, a book's first build; the frames after "
				+ "(run without --fixed-fps)", "method": "s_perf_library", "timeout": 300.0},
		{"id": "library_first", "about": "The Library's first show in a new menu (fix/library-first-show): the "
				+ "staged opening's strip and the settled grid", "method": "s_library_first", "timeout": 120.0},
	])
	return out


func s_springs_slots(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	var window := d.ctx.windows.character()
	d.ctx.windows.open_character(WindowManager.TAB_BAG, true)
	await ShotUtil.seconds(s.tree, 0.4)
	var slot := _first_item_slot(window)
	if slot == null:
		return "no item in the bag"
	var area := _around(slot, 10)
	slot.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var hover := await _record_region(s, 10, 1, area)
	slot.notification(Control.NOTIFICATION_MOUSE_EXIT)
	hover.append_array(await _record_region(s, 8, 1, area))
	var problem := _save_zoomed(s, hover, 9, "bag_hover")
	if not problem.is_empty():
		return problem
	UiMotion.knock(slot, SlotView.DROP_KNOCK)
	var knock := await _record_region(s, 6, 1, area)
	problem = _save_zoomed(s, knock, 6, "bag_drop")
	if not problem.is_empty():
		return problem
	d.ctx.windows.character().close()
	await ShotUtil.seconds(s.tree, 0.2)
	var hotbar := d.ctx.hud.sidebar().hotbar()
	var used := hotbar.slot_control(0)
	if used == null or not used.has_item():
		return "no skill on the hotbar's first slot"
	var bar_area := _around(used, 6)
	used.knock_icon()
	var frames := await _record_region(s, 6, 1, bar_area)
	used.ready_ping()
	frames.append_array(await _record_region(s, 6, 1, bar_area))
	s.note("bag slot %d: hover 10 frames, leave 8; drop knock 6; hotbar slot 1: knock 6, ready hop 6" % slot.slot_index)
	return _save_zoomed(s, frames, 6, "hotbar")


func s_springs_hud(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	var sidebar := d.ctx.hud.sidebar()
	var commands := sidebar.commands()
	var bag := commands.button(CommandButtons.COMMAND_BAG)
	var row := Rect2i(commands.get_global_rect()).grow(4)
	bag.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var frames := await _record_region(s, 8, 1, row)
	bag.notification(Control.NOTIFICATION_MOUSE_EXIT)
	frames.append_array(await _record_region(s, 4, 1, row))
	var problem := _save_zoomed(s, frames, 6, "commands_hover", 2)
	if not problem.is_empty():
		return problem
	commands.bump(CommandButtons.COMMAND_BAG)
	problem = _save_zoomed(s, await _record_region(s, 6, 1, row), 6, "bag_knock", 2)
	if not problem.is_empty():
		return problem
	# The gold row: a real pickup of 30 gold beside the hero, its coins flying (Particles Full); the frames start as the
	# row starts counting.
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var header := sidebar.header()
	var gold_rows := Rect2i(header.get_global_rect()).grow(4)
	var near := d.free_cells(1, 1)
	if near.is_empty():
		return "no free cell beside the hero"
	var pile := await d.spawn(&"prop.pile", near[0])
	if pile == null:
		return "no pile"
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.item(&"item.gold"), 30))
	await d.flush()
	await ShotUtil.press_action(s.tree, d.move_action_toward(pile.cell))
	if not await ShotUtil.until(s.tree, func() -> bool: return UiMotion.is_counting(header.gold_label()), 4.0):
		return "the gold row never counted"
	var gold := await _record_region(s, 8, 1, gold_rows)
	header.flash_level()
	gold.append_array(await _record_region(s, 8, 1, gold_rows))
	problem = _save_zoomed(s, gold, 8, "gold_level", 3)
	if not problem.is_empty():
		return problem
	await d.wait_idle()
	var hero := d.hero()
	var maximum := hero.stats.hp.maximum()
	var bar := sidebar.vitals().health_bar()
	var hp_area := Rect2i(Vector2i(bar.get_global_rect().position) - Vector2i(4, 6), Vector2i(72, 30))
	d.ctx.replay.play(_batch(hero.id, [VisualEvent.hp(hero.id, maximum * 0.45, maximum)]))
	var hp := await _record_region(s, 8, 1, hp_area)
	s.note("Bag hover 8 + 4, Bag knock 6, gold +30 counting with its hop 8, level hop 8, HP bar at 45 %: KNOCK 3")
	return _save_zoomed(s, hp, 4, "hp_bar")


func s_springs_world(s: ShotSession) -> String:
	var d := await _start(s)
	if d == null:
		return s.failure
	# A Goblin beside the hero, on a side if one is free (the recoil then runs along a row).
	var side := Vector2i(1, 0) if d.free_cells(1, 1).has(d.hero().cell + Vector2i(1, 0)) else Vector2i(-1, 0)
	var goblin := await _neighbour(d, side)
	if goblin == null:
		return "no free cell beside the hero"
	var hero := d.hero()
	var maximum := goblin.stats.hp.maximum()
	var centre := d.cell_rect(goblin.cell).get_center()
	var around := Rect2i(Vector2i(centre) - Vector2i(36, 60), Vector2i(72, 80))
	var crit := _lunge(hero, goblin, true)
	crit.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 9.0, Color(1.0, 0.85, 0.6), &"", true))
	crit.impacts.append(VisualEvent.hp(goblin.id, maximum * 0.6, maximum))
	d.ctx.replay.play(_batch(hero.id, [crit]))
	var frames := await _record_region(s, 24, 1, around)
	await d.wait_idle()
	await ShotUtil.seconds(s.tree, 0.6)
	var hit := _lunge(hero, goblin, false)
	hit.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 4.0, Color.WHITE))
	hit.impacts.append(VisualEvent.hp(goblin.id, maximum * 0.4, maximum))
	d.ctx.replay.play(_batch(hero.id, [hit]))
	frames.append_array(await _record_region(s, 24, 1, around))
	s.note("the Goblin %s of the hero" % ("east" if goblin.cell == hero.cell + Vector2i(1, 0) else "beside"))
	var problem := _save_zoomed(s, frames, 8, "blows", 3)
	if not problem.is_empty():
		return problem
	var cells := d.free_cells(2, 3)
	if cells.is_empty():
		return "no free cell for the pile"
	var pile := await d.spawn(&"prop.pile", cells[0])
	if pile == null:
		return "no pile"
	pile.pile.clear()
	pile.pile.append(ItemStack.new(DB.item(RARE_ITEM), 1))
	await d.flush()
	var spot := Rect2i(d.cell_rect(pile.cell)).grow(8)
	await d.hover(pile.cell)
	var lifted := await _record_region(s, 8, 1, spot)
	var view := d.ctx.world.view_of(pile.id)
	s.note("crit: KNOCK 3 recoil, bar KNOCK 2, crit hop; hit: KNOCK 2, bar KNOCK 1, hit hop; pile %s lifted %s" % [
			pile.cell, str(view.lift_offset()) if view != null else "?"])
	return _save_zoomed(s, lifted, 8, "pile")


func s_springs_windows(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	var window := d.ctx.windows.character()
	d.ctx.windows.open_character(WindowManager.TAB_BAG, true)
	var top := Rect2i(Vector2i(window.get_global_rect().position) - Vector2i(6, 8), Vector2i(110, 40))
	var problem := _save_zoomed(s, await _record_region(s, 10, 1, top), 10, "window_open", 3)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.3)
	(window as CharacterWindow).show_tab(&"stats")
	var page := Rect2i(window.get_global_rect().position + Vector2(8, 40), Vector2i(150, 60))
	problem = _save_zoomed(s, await _record_region(s, 8, 1, page), 8, "tab", 2)
	if not problem.is_empty():
		return problem
	window.close()
	await ShotUtil.seconds(s.tree, 0.3)
	# The dialog is centred in the map area once laid out: the strip watches the area's middle.
	var view := Overlay.dialog(DialogSpec.confirm("Leave the dungeon?", "Your finds go home with you.", "Leave",
			func() -> void: pass))
	var middle := Vector2i(d.ctx.map_area_rect().get_center())
	var frames := await _record_region(s, 10, 1, Rect2i(middle - Vector2i(180, 60), Vector2i(360, 76)))
	s.note("the dialog at %s" % Rect2i(view.get_global_rect()))
	view.close()
	return _save_zoomed(s, frames, 5, "dialog", 2)


func s_springs_menu(s: ShotSession) -> String:
	var menu := await s.open_menu()
	var home := menu.screen_node(MainMenu.SCREEN_HOME) as HomeScreen
	if home == null:
		return "no home screen"
	await ShotUtil.seconds(s.tree, 0.4)
	var frames: Array[Image] = []
	var ids: Array[StringName] = [HomeScreen.BUTTON_DAILY, HomeScreen.BUTTON_RANDOM, HomeScreen.BUTTON_GUILD]
	var column := Rect2i(Vector2i(home.button(ids[0]).get_global_rect().position) - Vector2i(16, 4), Vector2i(90, 130))
	for id: StringName in ids:
		home.button(id).grab_focus()
		frames.append_array(await _record_region(s, 6, 1, column))
	var problem := _save_zoomed(s, frames, 6, "pointer", 3)
	if not problem.is_empty():
		return problem
	var help := home.help_button()
	var cap := Rect2i(help.get_global_rect()).grow(4)
	help.notification(Control.NOTIFICATION_MOUSE_ENTER)
	var lifted := await _record_region(s, 8, 1, cap)
	s.note("the pointer: Daily, Random, Guild focused in turn, 6 frames each; the Help key cap hovered")
	return _save_zoomed(s, lifted, 8, "key_cap")


func s_springs_goods(s: ShotSession) -> String:
	var market: MarketScreen = await MarketStates.new()._market(s)
	if market == null:
		return s.failure
	await ShotUtil.seconds(s.tree, 0.3)
	var tiles := market.tiles()
	if tiles.size() < 2:
		return "no goods on the shelf"
	var tile := tiles[1]
	var area := Rect2i(tile.get_global_rect()).grow(2)
	area.size.y = 56
	tile.mouse_entered.emit()
	var frames := await _record_region(s, 10, 1, area)
	tile.mouse_exited.emit()
	frames.append_array(await _record_region(s, 8, 1, area))
	return _save_zoomed(s, frames, 9, "tile")


func s_springs_party(s: ShotSession) -> String:
	await s.open_menu()
	var layer := CanvasLayer.new()
	layer.layer = 20
	s.stage.add_child(layer)
	var backdrop := ColorRect.new()
	backdrop.color = UiPalette.PANEL
	backdrop.position = Vector2(80, 80)
	backdrop.size = Vector2(240, 42)
	layer.add_child(backdrop)
	var frame := PartyFrame.new()
	frame.position = Vector2(88, 88)
	layer.add_child(frame)
	frame.set_status({"id": 9, "name": "Hobb", "level": 4, "hp": 40.0, "hp_max": 40.0, "mp": 12.0, "mp_max": 20.0,
			"alive": true, "order": "follow"}, null)
	await ShotUtil.frames(s.tree, 3)
	frame.set_hp(16.0, 40.0)
	var frames := await _record_region(s, 8, 1, Rect2i(114, 98, 100, 20))
	return _save_zoomed(s, frames, 4, "frame")


func s_springs_calm(s: ShotSession) -> String:
	return await _level_states(s, Settings.MOTION_CALM)


func s_springs_off(s: ShotSession) -> String:
	return await _level_states(s, Settings.MOTION_OFF)


# --- Step 2: the staged openings (menus_*) ---------------------------------------------------------------------


func s_menus_guild(s: ShotSession) -> String:
	var error: String = GuildStates.new()._install_guild()
	if not error.is_empty():
		return error
	var menu := await _menu_at_home(s)
	var problem := await _record_opening(s, func() -> void: menu.show_screen(MainMenu.SCREEN_GUILD))
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.5)
	var guild := menu.screen_node(MainMenu.SCREEN_GUILD) as GuildScreen
	return await _record_opening(s, func() -> void: guild.show_tab(GuildScreen.TAB_APPLICANTS), Rect2i(), "tab")


func s_menus_market(s: ShotSession) -> String:
	var error: String = MarketStates.new()._install_loot()
	if not error.is_empty():
		return error
	return await _menu_opening(s, MainMenu.SCREEN_MARKET)


func s_menus_library(s: ShotSession) -> String:
	var error: String = LibraryStates.new()._install()
	if not error.is_empty():
		return error
	return await _menu_opening(s, MainMenu.SCREEN_LIBRARY)


func s_menus_colosseum(s: ShotSession) -> String:
	return await _menu_opening(s, MainMenu.SCREEN_COLOSSEUM)


func s_menus_abyss(s: ShotSession) -> String:
	var error: String = AbyssStates.new()._install(true)
	if not error.is_empty():
		return error
	return await _menu_opening(s, MainMenu.SCREEN_ABYSS)


# fix/menu-open-stall: each complex screen's staged opening shown again from home, with nothing changed (its rows kept)
# and after a change to the save (rebuilt): <state>_<screen>_same.png and <state>_<screen>_changed.png. The state fails
# when a screen rebuilds with nothing changed or keeps its rows after a change.
func s_menus_reopen(s: ShotSession) -> String:
	var error := _tune2_fixtures()
	if not error.is_empty():
		return error
	var menu := await _menu_at_home(s)
	for screen: StringName in REOPEN_SCREENS:
		# The first show builds (and a first visit of the day writes the Market's or the Colosseum's date).
		menu.show_screen(screen)
		await ShotUtil.seconds(s.tree, 0.6)
		menu.show_screen(MainMenu.SCREEN_HOME)
		await ShotUtil.seconds(s.tree, 0.4)
		var node := menu.screen_node(screen)
		var builds := node.built_count()
		var problem := await _record_opening(s, func() -> void: menu.show_screen(screen), Rect2i(), "%s_same" % screen)
		if not problem.is_empty():
			return problem
		if node.built_count() != builds:
			return "%s rebuilt with nothing changed" % screen
		menu.show_screen(MainMenu.SCREEN_HOME)
		await ShotUtil.seconds(s.tree, 0.4)
		var profile := SaveManager.get_profile(menu.selected_profile_name())
		profile.gold += 7
		SaveManager.replace_profile(profile.name, profile)
		problem = await _record_opening(s, func() -> void: menu.show_screen(screen), Rect2i(), "%s_changed" % screen)
		if not problem.is_empty():
			return problem
		if node.built_count() != builds + 1:
			return "%s did not rebuild after a change" % screen
		menu.show_screen(MainMenu.SCREEN_HOME)
		await ShotUtil.seconds(s.tree, 0.4)
	return ""


func s_menus_party(s: ShotSession) -> String:
	var error: String = GuildStates.new()._install_guild()
	if not error.is_empty():
		return error
	var menu := await _menu_at_home(s)
	var problem := await _record_opening(s, func() -> void: menu.start_run(ShotFixture.daily_selection()))
	if problem.is_empty() and menu.current_screen() != MainMenu.SCREEN_PARTY:
		return "the daily did not open party select (screen '%s')" % menu.current_screen()
	return problem


func s_menus_characters(s: ShotSession) -> String:
	return await _menu_opening(s, MainMenu.SCREEN_CHARACTERS)


func s_menus_create(s: ShotSession) -> String:
	return await _menu_opening(s, MainMenu.SCREEN_CREATE)


func s_menus_graveyard(s: ShotSession) -> String:
	var error: String = GraveyardStates.new()._install()
	if not error.is_empty():
		return error
	return await _menu_opening(s, MainMenu.SCREEN_GRAVEYARD)


func s_menus_settings(s: ShotSession) -> String:
	var menu := await _menu_at_home(s)
	var problem := await _record_opening(s, func() -> void: menu.show_screen(MainMenu.SCREEN_SETTINGS))
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.5)
	var settings := menu.screen_node(MainMenu.SCREEN_SETTINGS) as SettingsScreen
	return await _record_opening(s, func() -> void: settings.show_tab(SettingsScreen.TAB_AUDIO), Rect2i(), "tab")


func s_menus_help(s: ShotSession) -> String:
	var menu := await _menu_at_home(s)
	return await _record_opening(s, func() -> void: menu.open_help())


func s_menus_window(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	var window := d.ctx.windows.character()
	# The right of the map area, where the window docks (UI_DESIGN 3.8), at full size.
	var map := Rect2i(d.ctx.map_area_rect())
	var area := Rect2i(Vector2i(map.end.x - 416, 0), Vector2i(416, map.size.y))
	var problem := await _record_opening(s, func() -> void: d.ctx.windows.open_character(WindowManager.TAB_BAG, true),
			area)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.3)
	problem = await _record_opening(s, func() -> void: (window as CharacterWindow).show_tab(&"stats"), area, "tab")
	if not problem.is_empty():
		return problem
	window.close()
	await ShotUtil.seconds(s.tree, 0.2)
	s.note("the bag, the Stats tab's switch, then a reopen 0.2 s after the close (the frame only)")
	return await _record_opening(s, func() -> void: d.ctx.windows.open_character(WindowManager.TAB_BAG, true), area,
			"reopen")


func s_menus_map(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	return await _record_opening(s, func() -> void: d.ctx.windows.toggle_map(), Rect2i(d.ctx.map_area_rect()))


func s_menus_escape(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	return await _record_opening(s, func() -> void: d.ctx.dialogs.open_escape_menu(), _middle(d, Vector2i(320, 260)))


func s_menus_encounter(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return "no free cell beside the hero"
	var rules := DB.config.encounters
	var encounter := Encounter.new()
	encounter.def = rules.kind_def(Enums.EncounterKind.MERCHANT)
	encounter.cell = cells[0]
	for item_id: StringName in [&"it.longsword", &"it.ringmail", &"it.ringint"]:
		var def := DB.item(item_id)
		encounter.wares.append(ItemStack.new(def, 1))
		encounter.prices.append(EncounterRoll.price_of(def, rules))
		encounter.sold.append(false)
	var prop := await d.spawn(encounter.def.template.id, cells[0])
	if prop == null:
		return "the merchant could not be placed"
	prop.encounter = encounter
	d.run.current_floor.encounter = encounter
	d.run.player.purse = 70
	return await _record_opening(s, func() -> void: d.ctx.dialogs.open_encounter(prop.id), _middle(d, Vector2i(440, 330)))


func s_menus_door(s: ShotSession) -> String:
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	var room: ChampionRoom = DungeonStates.new()._sealed_room(d)
	if room == null:
		return "no rock for a champion room on this floor"
	await d.teleport(room.outside)
	return await _record_opening(s, func() -> void: d.ctx.dialogs.open_champion_door(room.door_id),
			_middle(d, Vector2i(440, 330)))


func s_menus_calm(s: ShotSession) -> String:
	s.set_setting(Settings.MOTION, Settings.MOTION_CALM)
	return await s_menus_guild(s)


func s_menus_off(s: ShotSession) -> String:
	s.set_setting(Settings.MOTION, Settings.MOTION_OFF)
	return await s_menus_guild(s)


# --- Step 3: the loot aura (DECISIONS MJ4; ARCHITECTURE §40.4; UI_DESIGN 33.4) --------------------------------------


func s_loot_catacombs(s: ShotSession) -> String:
	return await _loot_biome(s, LOOT_BIOMES["loot_catacombs"])


func s_loot_lair(s: ShotSession) -> String:
	return await _loot_biome(s, LOOT_BIOMES["loot_lair"])


func s_loot_volcano(s: ShotSession) -> String:
	return await _loot_biome(s, LOOT_BIOMES["loot_volcano"])


func s_loot_temple(s: ShotSession) -> String:
	return await _loot_biome(s, LOOT_BIOMES["loot_temple"])


# The floor drawn as [param biome_id], the hero in its largest room, a row of piles (Common to Legendary) 2 to 6 cells
# away, captured at each Dungeon light setting: <state>_<level>.png (the BIG crop round the hero, as the player sees
# the room) and <state>_<level>_zoom.png (the row ×3). The breath is held still (the tool's motion_held): its middle
# step.
func _loot_biome(s: ShotSession, biome_id: StringName) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	if not await _redraw_as(d, biome_id):
		return "no biome %s" % biome_id
	var row := await _loot_row(d, LOOT_ITEMS)
	if row.is_empty():
		return "no room for a row of piles"
	var crop := _loot_crop(d, row)
	for level_name: String in LOOT_LEVELS:
		s.set_setting(Settings.LIGHT, LOOT_LEVELS[level_name])
		await ShotUtil.frames(s.tree, 4)
		var problem := _save_grid(s, await _record_every(s, 1, 1, d.hero().cell), 1, level_name)
		if problem.is_empty():
			problem = _save_zoomed(s, await _record_region(s, 1, 1, crop), 1, level_name + "_zoom", 3)
		if not problem.is_empty():
			return problem
	s.set_setting(Settings.LIGHT, Settings.LIGHT_FULL)
	await ShotUtil.frames(s.tree, 2)
	s.note("%s tint %s; piles %s; %s" % [biome_id, d.run.current_floor.biomes[0].ambient_tint, _loot_note(d, row),
			_light_note(d)])
	return ""


# A Rare, an Epic and a Legendary dropped in view (ItemPiles.drop through the replay at the Normal speed), one after
# the other: each flare's 0.6 s, every frame, ×4 (<state>_rare.png, _epic.png, _legendary.png).
func s_loot_flare(s: ShotSession) -> String:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	d.ctx.world.loot_bursts().set_seed(LOOT_SEED)
	var cells := d.free_cells(2, 3)
	if cells.size() < 3:
		return "no free cells for the drops"
	UiMotion.motion_held = false
	var names: Array[String] = ["rare", "epic", "legendary"]
	for i in 3:
		var cell := cells[i * 2 if i * 2 < cells.size() else i]
		var stacks: Array[ItemStack] = [ItemStack.new(DB.item(LOOT_ITEMS[i + 2]), 1)]
		var pile := ItemPiles.drop(d.run, cell, stacks)
		d.run.update_fov()
		var batch := d.run.recorder.take_batch()
		batch.floor_index = d.run.floor_index
		d.ctx.replay.play(batch)
		var spot := Rect2i(d.cell_rect(cell)).grow_individual(20, 52, 20, 12)
		var frames := await _record_region(s, 36, 1, spot)
		await d.wait_idle()
		var aura := d.ctx.world.loot_aura()
		s.note("%s on %s: %d flare(s), half size %s, beam %d" % [names[i], cell, aura.flare_count(pile.id),
				aura.half_size(pile.id), aura.beam_height(pile.id)])
		var problem := _save_zoomed(s, frames, 12, names[i], 4)
		if not problem.is_empty():
			UiMotion.motion_held = true
			return problem
		await ShotUtil.seconds(s.tree, 0.5)
	UiMotion.motion_held = true
	return ""


# A Rare, an Epic and a Legendary pile breathing and throwing motes: 2.4 s, every 6th frame (BIG crops).
func s_loot_motes(s: ShotSession) -> String:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	d.ctx.world.loot_bursts().set_seed(LOOT_SEED)
	var row := await _loot_row(d, LOOT_ITEMS.slice(2))
	if row.is_empty():
		return "no room for the piles"
	UiMotion.motion_held = false
	var frames := await _record_every(s, 24, 6, d.hero().cell)
	var zoomed := await _record_region(s, 24, 6, _loot_crop(d, row))
	UiMotion.motion_held = true
	s.note("%s; motes live %d" % [_loot_note(d, row), d.ctx.world.loot_bursts().world_count()])
	var problem := _save_big(s, frames)
	return problem if not problem.is_empty() else _save_zoomed(s, zoomed, 6, "zoom", 3)


# The row of piles in view (<state>_view.png), then remembered: the cells set out of view (setup outside the rules) and
# shown again, the piles dimmed by the fog with their glow and beam still, no light (<state>_remembered.png).
func s_loot_remembered(s: ShotSession) -> String:
	var d := await _light_start(s, Settings.LIGHT_FULL)
	if d == null:
		return s.failure
	if not await _redraw_as(d, &"biome.catacombs"):
		return "no Catacombs"
	var row := await _loot_row(d, LOOT_ITEMS)
	if row.is_empty():
		return "no room for a row of piles"
	var crop := _loot_crop(d, row)
	var problem := _save_zoomed(s, await _record_region(s, 1, 1, crop), 1, "view", 3)
	if not problem.is_empty():
		return problem
	var dfloor := d.run.current_floor
	for pile: Entity in row:
		for dy in range(-2, 1):
			var c := pile.cell + Vector2i(0, dy)
			if dfloor.in_bounds(c):
				dfloor.visible[dfloor.cell_index(c)] = 0
	d.ctx.world.reconcile()
	d.ctx.world.fog().refresh()
	await ShotUtil.frames(s.tree, 4)
	var aura := d.ctx.world.loot_aura()
	var states: Array[int] = []
	for pile: Entity in row:
		states.append(aura.aura_state(pile.id))
	s.note("aura states after (0 hidden, 1 remembered, 2 in view): %s; %s" % [states, _light_note(d)])
	return _save_zoomed(s, await _record_region(s, 1, 1, crop), 1, "remembered", 3)


# Reduce flashing (the breath and drift held: 1.6 s every 8th frame), then Particles Reduced and Off (a Legendary's flare
# each), ×3.
func s_loot_settings(s: ShotSession) -> String:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	s.set_setting(Settings.REDUCE_FLASHING, true)
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	d.ctx.world.loot_bursts().set_seed(LOOT_SEED)
	var row := await _loot_row(d, LOOT_ITEMS.slice(4))
	if row.is_empty():
		return "no room for a pile"
	UiMotion.motion_held = false
	var spot := Rect2i(d.cell_rect(row[0].cell)).grow_individual(20, 52, 20, 12)
	var problem := _save_zoomed(s, await _record_region(s, 12, 8, spot), 12, "reduce_flashing", 3)
	s.set_setting(Settings.REDUCE_FLASHING, false)
	var cells := d.free_cells(2, 3)
	var labels := {"reduced": Settings.PARTICLES_REDUCED, "off": Settings.PARTICLES_OFF}
	var k := 0
	for label: String in labels:
		if not problem.is_empty() or k >= cells.size():
			break
		s.set_setting(Settings.PARTICLES, labels[label])
		var cell := cells[k]
		k += 1
		var stacks: Array[ItemStack] = [ItemStack.new(DB.item(LOOT_ITEMS[4]), 1)]
		ItemPiles.drop(d.run, cell, stacks)
		d.run.update_fov()
		d.ctx.replay.play(d.run.recorder.take_batch())
		var frames := await _record_region(s, 24, 1, Rect2i(d.cell_rect(cell)).grow_individual(20, 52, 20, 12))
		problem = _save_zoomed(s, frames, 12, "particles_" + label, 3)
		await d.wait_idle()
	UiMotion.motion_held = true
	return problem


# 24 glowing piles round the hero (half of them Legendary), every effect moving: frame times with vsync (the game's
# 60 fps), then unlimited with the aura and without it (the node hidden, the motes off), and the feed's CPU time.
func s_perf_loot(s: ShotSession) -> String:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var world := d.ctx.world
	var placed: Array[Entity] = []
	var kinds: Array[StringName] = [LOOT_ITEMS[4], LOOT_ITEMS[3], LOOT_ITEMS[4], LOOT_ITEMS[2], LOOT_ITEMS[4],
		LOOT_ITEMS[1]]
	for c: Vector2i in d.free_cells(1, 6):
		if placed.size() >= LOOT_PERF_PILES:
			break
		var pile := await d.spawn(&"prop.pile", c)
		if pile == null:
			continue
		pile.pile.clear()
		pile.pile.append(ItemStack.new(DB.item(kinds[placed.size() % kinds.size()]), 1))
		placed.append(pile)
	await d.flush()
	UiMotion.motion_held = false
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	var capped := await _loot_perf_run(world)
	_loot_shown(world, false)
	var capped_dark := await _loot_perf_run(world)
	_loot_shown(world, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var lit := await _loot_perf_run(world)
	_loot_shown(world, false)
	var dark := await _loot_perf_run(world)
	_loot_shown(world, true)
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	UiMotion.motion_held = true
	s.note("%d piles placed, %d auras drawn, window %s" % [placed.size(), world.loot_aura().shown_ids().size(),
			DisplayServer.window_get_size()])
	s.note("with vsync, aura on: %s" % capped)
	s.note("with vsync, aura off: %s" % capped_dark)
	s.note("unlimited, aura on: %s" % lit)
	s.note("unlimited, aura off: %s" % dark)
	return ""


# Shows or hides the loot aura's drawings (the glows and beams, the motes) for perf_loot's comparison.
static func _loot_shown(world: DungeonView, on: bool) -> void:
	world.loot_aura().visible = on
	world.loot_bursts().visible = on


# One timed run of LOOT_PERF_SECONDS: the frames' times, the feed's (DungeonView.update_aura and the aura's light
# sources, timed again by hand) and the most loot lights and motes seen.
func _loot_perf_run(world: DungeonView) -> String:
	await RenderingServer.frame_post_draw
	var started := Time.get_ticks_usec()
	var last := started
	var frame_times: Array[float] = []
	var feed_times: Array[float] = []
	var lights := 0
	var motes := 0
	while float(Time.get_ticks_usec() - started) / 1000000.0 < LOOT_PERF_SECONDS:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_times.append(float(now - last) / 1000.0)
		last = now
		var before := Time.get_ticks_usec()
		world.update_aura(0.0)
		var loot := world.loot_aura().light_sources(world.light_centre())
		feed_times.append(float(Time.get_ticks_usec() - before) / 1000.0)
		lights = maxi(lights, loot.size())
		motes = maxi(motes, world.loot_bursts().world_count())
	frame_times.sort()
	feed_times.sort()
	var n := frame_times.size()
	if n == 0:
		return "no frame measured"
	var mean := 0.0
	for t: float in frame_times:
		mean += t
	mean /= n
	var high := mini(n - 1, int(n * 0.95))
	var over := 0
	for t: float in frame_times:
		if t > 20.0:
			over += 1
	return ("%d frames (%.0f fps); frame ms mean %.2f, median %.2f, p95 %.2f, max %.2f, %d over 20 ms; "
			% [n, n / LOOT_PERF_SECONDS, mean, frame_times[n >> 1], frame_times[high], frame_times[n - 1], over]
			+ "feed ms median %.3f, p95 %.3f; loot lights up to %d, motes up to %d"
			% [feed_times[n >> 1], feed_times[high], lights, motes])


# Piles of [param items] (one each) in a row 2 to 6 cells from the hero, a cell apart when there is room (else side by
# side), spawned as setup and shown at once (no flare). Empty when no row fits.
func _loot_row(d: ShotDungeon, items: Array[StringName]) -> Array[Entity]:
	var out: Array[Entity] = []
	var start := DungeonView.NO_CELL
	var step := 2
	for gap: int in [2, 1]:
		var offsets: Array[Vector2i] = []
		for k in range(1, items.size()):
			offsets.append(Vector2i(k * gap, 0))
		start = d.find_pattern(offsets, 2, 6)
		step = gap
		if start != DungeonView.NO_CELL:
			break
	if start == DungeonView.NO_CELL:
		return out
	for k in items.size():
		var pile := await d.spawn(&"prop.pile", start + Vector2i(k * step, 0))
		if pile == null:
			continue
		pile.pile.clear()
		pile.pile.append(ItemStack.new(DB.item(items[k]), 1))
		out.append(pile)
	await d.flush()
	return out


# The canvas rect over [param row]'s cells, two cells high above them (the beam) and a few pixels round.
static func _loot_crop(d: ShotDungeon, row: Array[Entity]) -> Rect2i:
	var rect := d.cell_rect(row[0].cell)
	for pile: Entity in row:
		rect = rect.merge(d.cell_rect(pile.cell))
	return Rect2i(rect.grow_individual(12, 44, 12, 6))


# The aura of each pile of [param row]: tier, state, half size and beam.
func _loot_note(d: ShotDungeon, row: Array[Entity]) -> String:
	var aura := d.ctx.world.loot_aura()
	var parts := PackedStringArray()
	for pile: Entity in row:
		parts.append("%s t%d s%d %s b%d" % [pile.cell, aura.aura_tier(pile.id), aura.aura_state(pile.id),
				aura.half_size(pile.id) * 2, aura.beam_height(pile.id)])
	return ", ".join(parts)


# --- Step 4: blood (DECISIONS MJ5; ARCHITECTURE §40.5; UI_DESIGN 33.5) -----------------------------------------------


# One foe of each body in turn beside the hero, each struck down with real blows (the foe strikes back): strips of the
# Goblin's first three blows (×2), its kill with the pool spreading and the gush (×3), every other foe's first blow and
# kill (×2), then the room after the fight (×1 and ×3).
func s_blood_fight(s: ShotSession) -> String:
	var d := await _blood_start(s)
	if d == null:
		return s.failure
	var hits: Array[Image] = []
	var kill: Array[Image] = []
	var bodies: Array[Image] = []
	for k in BLOOD_FOES.size():
		var template: StringName = BLOOD_FOES[k][0]
		var foe := await _foe_beside(d, template, BLOOD_FOES[k][1])
		if foe == null:
			return "no free cell for %s beside the hero" % template
		var wide := _pair_rect(d, foe.cell, Vector2i(160, 112))
		var close := _pair_rect(d, foe.cell, Vector2i(112, 80))
		var first := k == 0
		var plan := func(blow: int, killing: bool) -> Array:
			if first:
				if killing:
					return [24, 2, close]
				return [12, 2, wide] if blow < 3 else []
			if killing:
				return [6, 4, wide]
			return [6, 3, wide] if blow == 0 else []
		var fight := await _strike_down(s, d, foe, plan)
		var frames: Dictionary = fight["frames"]
		for blow: int in frames:
			var images: Array[Image] = frames[blow]
			if first:
				if blow == int(fight["killed"]):
					kill.append_array(images)
				else:
					hits.append_array(images)
			else:
				bodies.append_array(images)
		s.note("%s on %s: %d blow(s), %s; dots %d, splattered cells %d" % [template, foe.cell, int(fight["blows"]),
				"killed by blow %d" % (int(fight["killed"]) + 1) if int(fight["killed"]) >= 0 else "alive",
				d.ctx.world.blood().dot_count(), d.ctx.world.blood().cells().size()])
	var problem := ""
	for strip: Array in [[hits, "hits", 2], [kill, "kill", 3], [bodies, "bodies", 2]]:
		var images: Array[Image] = strip[0]
		if images.is_empty():
			s.note("no frames for the %s strip" % strip[1])
			continue
		problem = _save_zoomed(s, images, 6, strip[1], strip[2])
		if not problem.is_empty():
			return problem
	return await _blood_after(s, d, "after")


# A longer fight beside the stairs, a found trap and an Epic pile two cells from the hero; then the floor as the player
# sees it (×1 and ×3), and the same floor drawn as the Catacombs and the Marble Halls.
func s_blood_floor(s: ShotSession) -> String:
	var d := await _blood_start(s)
	if d == null:
		return s.failure
	var stairs := d.entity_of(&"prop.stairs")
	if stairs == null:
		return "no stairs on floor 1"
	var dfloor := d.run.current_floor
	# Beside the stairs first (so the cells round them are in view), then on the most open cell two cells from them.
	for side: Vector2i in Dir8.ALL8:
		var c := stairs.cell + side
		if dfloor.is_walkable(c) and dfloor.occupancy.at(c).is_empty():
			await d.teleport(c)
			break
	var spot := DungeonView.NO_CELL
	var best := 0
	for c: Vector2i in _cells_at(d, stairs.cell, 2):
		if _free_ring(d, c) > best:
			best = _free_ring(d, c)
			spot = c
	if spot == DungeonView.NO_CELL or best < 4:
		return "no open cell two cells from the stairs"
	await d.teleport(spot)
	var taken: Array[Vector2i] = [stairs.cell]
	var trap_cell := _cell_at(d, d.hero().cell, 2, taken)
	taken.append(trap_cell)
	var pile_cell := _cell_at(d, d.hero().cell, 2, taken)
	if trap_cell == DungeonView.NO_CELL or pile_cell == DungeonView.NO_CELL:
		return "no room for the trap and the pile"
	var trap := TrapRoll.put(d.run, dfloor, DB.config.traps.kinds[0], trap_cell)
	if trap == null:
		return "no trap laid at %s" % trap_cell
	Traps.find(d.run, dfloor, trap)
	d.run.update_fov()
	await d.flush()
	var pile := await d.spawn(&"prop.pile", pile_cell)
	if pile != null:
		pile.pile.clear()
		pile.pile.append(ItemStack.new(DB.item(LOOT_ITEMS[3]), 1))
		await d.flush()
	var sides: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1),
		Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
	var blows := 0
	var kills := 0
	for k in BLOOD_FLOOR_FOES.size():
		var foe := await _foe_beside(d, BLOOD_FLOOR_FOES[k], sides[k % sides.size()])
		if foe == null:
			continue
		var fight := await _strike_down(s, d, foe, func(_blow: int, _killing: bool) -> Array: return [])
		blows += int(fight["blows"])
		kills += 1 if int(fight["killed"]) >= 0 else 0
	s.note("stairs %s, trap %s, pile %s, hero %s: %d blows, %d kills" % [stairs.cell, trap_cell, pile_cell,
			d.hero().cell, blows, kills])
	var problem := await _blood_after(s, d, "after")
	if not problem.is_empty():
		return problem
	for biome: Array in [[&"biome.catacombs", "catacombs"], [&"biome.temple", "temple"]]:
		if not await _redraw_as(d, biome[0]):
			return "no biome %s" % biome[0]
		await ShotUtil.frames(s.tree, 4)
		problem = _save_grid(s, await _record_every(s, 1, 1, d.hero().cell), 1, "after_" + String(biome[1]))
		if not problem.is_empty():
			return problem
	return ""


# A rat (a small corpse, no loot) beside the hero killed by one real blow (its health cut to 1, setup outside the
# rules): every second frame for 0.8 s from the key press, ×4 (<state>_strip.png), then the cell once all is still.
func s_blood_pool(s: ShotSession) -> String:
	var d := await _blood_start(s)
	if d == null:
		return s.failure
	var rat := await _foe_beside(d, &"enemy.rat2", Vector2i(1, 0))
	if rat == null:
		return "no free cell beside the hero"
	await d.set_hp(rat, 1.0)
	var rect := _pair_rect(d, rat.cell, Vector2i(112, 72))
	var fight := await _strike_down(s, d, rat, func(_blow: int, _killing: bool) -> Array: return [24, 2, rect], 1.0)
	var frames: Dictionary = fight["frames"]
	var killed := int(fight["killed"])
	if killed < 0 or not frames.has(killed):
		return "the rat lived (%d blows)" % int(fight["blows"])
	var problem := _save_zoomed(s, frames[killed], 6, "strip", 4)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 1.0)
	s.note("rat on %s, killed by blow %d; pools spreading %d, splatters there %d, dots %d" % [rat.cell, killed + 1,
			d.ctx.world.blood().spreading_count(), d.ctx.world.blood().splat_count(rat.cell),
			d.ctx.world.blood().dot_count()])
	return _save_zoomed(s, await _record_region(s, 1, 1, rect), 1, "still", 4)


# The same crit kill of a Goblin (a hand-made batch: its health to 0, a crit, a corpse) at Blood Off, Light and Full and
# at Particles Reduced: 12 frames, every third (0.6 s), ×2 each.
func s_blood_settings(s: ShotSession) -> String:
	var d := await _blood_start(s)
	if d == null:
		return s.failure
	var hero := d.hero()
	var runs: Array[Array] = [["off", Settings.BLOOD, Settings.BLOOD_OFF, Vector2i(1, 0)],
		["light", Settings.BLOOD, Settings.BLOOD_LIGHT, Vector2i(-1, 0)],
		["full", Settings.BLOOD, Settings.BLOOD_FULL, Vector2i(0, 1)],
		["reduced", Settings.PARTICLES, Settings.PARTICLES_REDUCED, Vector2i(0, -1)]]
	for run: Array in runs:
		s.set_setting(run[1], run[2])
		var goblin := await _foe_beside(d, GOBLIN, run[3])
		if goblin == null:
			return "no free cell for the %s Goblin" % run[0]
		var lunge := _lunge(hero, goblin, true)
		lunge.impacts.push_front(VisualEvent.hp(goblin.id, 0.0, goblin.stats.hp.maximum()))
		lunge.impacts.append(VisualEvent.number(goblin.id, goblin.cell, 14.0, Color(1.0, 0.85, 0.6), &"", true))
		var death := VisualEvent.death(goblin.id, true)
		death.body = &"humanoid"
		lunge.impacts.append(death)
		d.ctx.replay.play(_batch(hero.id, [lunge]))
		var frames := await _record_region(s, 12, 3, _pair_rect(d, goblin.cell, Vector2i(128, 96)))
		var problem := _save_zoomed(s, frames, 12, String(run[0]), 2)
		if not problem.is_empty():
			return problem
		await d.wait_idle()
		await ShotUtil.seconds(s.tree, 0.8)
		s.note("%s: dots %d, splattered cells %d" % [run[0], d.ctx.world.blood().dot_count(),
				d.ctx.world.blood().cells().size()])
	return ""


# 4,000 dots on the floor round the hero and 80 splatters, then frame times while a hit's blood lands every tenth frame:
# with vsync (the game's 60 fps), then unlimited with the dots shown and hidden; and the cost of a hit's 35 landings.
func s_perf_blood(s: ShotSession) -> String:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	s.set_setting(Settings.BLOOD, Settings.BLOOD_FULL)
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return s.failure
	var world := d.ctx.world
	var blood := world.blood()
	world.blood_bursts().set_seed(BLOOD_SEED)
	var rng := RandomNumberGenerator.new()
	rng.seed = BLOOD_SEED
	var dfloor := d.run.current_floor
	var cells: Array[Vector2i] = []
	var hero := d.hero().cell
	for y in range(hero.y - 8, hero.y + 9):
		for x in range(hero.x - 12, hero.x + 13):
			var c := Vector2i(x, y)
			if dfloor.is_walkable(c) and dfloor.is_visible(c):
				cells.append(c)
	if cells.is_empty():
		return "no floor in view"
	var started := Time.get_ticks_usec()
	for i in BLOOD_PERF_DOTS:
		var c := cells[rng.randi_range(0, cells.size() - 1)]
		var at := Vector2(c * DungeonView.CELL_SIZE) + Vector2(rng.randi_range(0, 30), rng.randi_range(0, 30))
		blood.add_dot(at, 2 if rng.randf() < 0.8 else 1, Color(0.72, 0.23, 0.18))
	var fill_ms := float(Time.get_ticks_usec() - started) / 1000.0
	for k in mini(40, cells.size()):
		blood.add_hit(cells[k], Vector2.RIGHT, dfloor)
		blood.add_hit(cells[k], Vector2.DOWN, dfloor)
	var landing: Array[float] = []
	for _i in 50:
		var t0 := Time.get_ticks_usec()
		for _j in 35:
			var c := cells[rng.randi_range(0, cells.size() - 1)]
			blood.add_dot(Vector2(c * DungeonView.CELL_SIZE) + Vector2(rng.randi_range(0, 30), rng.randi_range(0, 30)),
					2, Color(0.72, 0.23, 0.18))
		landing.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	landing.sort()
	await ShotUtil.frames(s.tree, 4)
	var dots_node := blood.get_node_or_null("Dots") as CanvasItem
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	var capped := await _blood_perf_run(world, cells, rng)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var shown := await _blood_perf_run(world, cells, rng)
	if dots_node != null:
		dots_node.visible = false
	var hidden := await _blood_perf_run(world, cells, rng)
	if dots_node != null:
		dots_node.visible = true
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	s.note("%d dots (%d added; filled in %.1f ms), %d splattered cells, window %s" % [blood.dot_count(),
			blood.dots_added(), fill_ms, blood.cells().size(), DisplayServer.window_get_size()])
	s.note("a hit's 35 landings over the full budget: median %.3f ms, max %.3f ms" % [landing[landing.size() >> 1],
			landing[landing.size() - 1]])
	s.note("with vsync, dots shown: %s" % capped)
	s.note("unlimited, dots shown: %s" % shown)
	s.note("unlimited, dots hidden: %s" % hidden)
	if blood.dot_count() > BloodView.DOT_BUDGET:
		return "the dot budget was exceeded"
	return ""


# One timed run of BLOOD_PERF_SECONDS: every tenth frame a crit's blood (35 droplets at ×1.5 speed) thrown from a cell
# of [param cells], landing as dots over the full budget. The frames' times and the droplets in the air.
func _blood_perf_run(world: DungeonView, cells: Array[Vector2i], rng: RandomNumberGenerator) -> String:
	await RenderingServer.frame_post_draw
	var started := Time.get_ticks_usec()
	var last := started
	var frame_times: Array[float] = []
	var frame := 0
	var peak := 0
	while float(Time.get_ticks_usec() - started) / 1000000.0 < BLOOD_PERF_SECONDS:
		if frame % 10 == 0:
			var c := cells[rng.randi_range(0, cells.size() - 1)]
			world.blood_bursts().emit(&"blood", DungeonView.cell_center(c), Vector2.from_angle(rng.randf() * TAU),
					Color.WHITE, ReplayBursts.AMOUNT_MOST, ReplayBursts.SPEED_MOST)
		frame += 1
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		frame_times.append(float(now - last) / 1000.0)
		last = now
		peak = maxi(peak, world.blood_bursts().world_count())
	frame_times.sort()
	var n := frame_times.size()
	if n == 0:
		return "no frame measured"
	var mean := 0.0
	for t: float in frame_times:
		mean += t
	mean /= n
	var high := mini(n - 1, int(n * 0.95))
	var over := 0
	for t: float in frame_times:
		if t > 20.0:
			over += 1
	return ("%d frames (%.0f fps); frame ms mean %.2f, median %.2f, p95 %.2f, max %.2f, %d over 20 ms; up to %d droplets"
			% [n, n / BLOOD_PERF_SECONDS, mean, frame_times[n >> 1], frame_times[high], frame_times[n - 1], over, peak])


# The daily at the Normal speed in its largest room, Particles and Blood Full, the bursts seeded, the hero healed.
func _blood_start(s: ShotSession) -> ShotDungeon:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	s.set_setting(Settings.BLOOD, Settings.BLOOD_FULL)
	s.set_setting(Settings.TOOLTIP_DELAY, 5.0)
	var d := await _light_start(s, Settings.LIGHT_FULL, 1.0)
	if d == null:
		return null
	d.ctx.world.bursts().set_seed(BLOOD_SEED)
	d.ctx.world.blood_bursts().set_seed(BLOOD_SEED)
	await d.set_hp(d.hero(), d.hero().stats.hp.maximum())
	return d


# [param template] spawned beside the hero on [param side] (or the first free neighbour), or null.
func _foe_beside(d: ShotDungeon, template: StringName, side: Vector2i) -> Entity:
	var cells := d.free_cells(1, 1)
	if cells.is_empty():
		return null
	var wanted := d.hero().cell + side
	var foe := await d.spawn(template, wanted if cells.has(wanted) else cells[0])
	await ShotUtil.frames(d.tree, 2)
	return foe


# Strikes [param foe] beside the hero with real blows until it dies (at most 10). Setup outside the rules: the foe's
# health is first raised ×[param toughness] (the kit hero kills a floor-1 foe in one blow, and a fight of one blow shows
# no wounds), cut to 1 before the eighth blow so the fight ends, and the hero is healed when below half. [param plan]
# (blow index, killing) gives [count, every, rect] to record that blow's frames from its key press, or []. Returns
# {"frames": {blow: frames}, "blows", "killed": the killing blow's index, or -1}.
func _strike_down(s: ShotSession, d: ShotDungeon, foe: Entity, plan: Callable, toughness: float = 4.0) -> Dictionary:
	var out := {"frames": {}, "blows": 0, "killed": -1}
	var hero := d.hero()
	if toughness > 1.0 and foe.stats != null and foe.stats.hp != null and foe.stats.hp.max_stat != null:
		foe.stats.hp.max_stat.add_modifier(StatModifier.new(foe.stats.hp.maximum() * (toughness - 1.0)))
		foe.stats.hp.set_current(foe.stats.hp.maximum())
		await d.flush()
	for blow in 10:
		if not foe.is_alive():
			break
		if blow == 7:
			await d.set_hp(foe, 1.0)
		if hero.stats.hp.current < hero.stats.hp.maximum() * 0.5:
			await d.set_hp(hero, hero.stats.hp.maximum())
		var action := d.move_action_toward(foe.cell)
		if action == &"":
			break
		await ShotUtil.press_action(s.tree, action)
		var killing := not foe.is_alive()
		var spec: Array = plan.call(blow, killing)
		if not spec.is_empty():
			var frames: Dictionary = out["frames"]
			frames[blow] = await _record_region(s, int(spec[0]), int(spec[1]), spec[2])
		await d.wait_idle()
		out["blows"] = blow + 1
		if killing:
			out["killed"] = blow
	return out


# The room after the fight once everything landed and spread: the BIG crop round the hero (<state>_<suffix>.png) and
# the 9 × 5 cells round it ×3 (<state>_zoom.png when the suffix is "after").
func _blood_after(s: ShotSession, d: ShotDungeon, suffix: String) -> String:
	await d.wait_idle()
	await ShotUtil.seconds(s.tree, 1.2)
	var world := d.ctx.world
	s.note("after: %d dots, %d splattered cells, %d spreading, %d droplets in the air" % [world.blood().dot_count(),
			world.blood().cells().size(), world.blood().spreading_count(), world.blood_bursts().world_count()])
	var problem := _save_grid(s, await _record_every(s, 1, 1, d.hero().cell), 1, suffix)
	if not problem.is_empty():
		return problem
	var centre := d.cell_rect(d.hero().cell).get_center()
	var rect := Rect2i(Vector2i((centre - Vector2(144, 80)).round()), Vector2i(288, 160))
	return _save_zoomed(s, await _record_region(s, 1, 1, rect), 1, "zoom" if suffix == "after" else suffix + "_zoom", 3)


# The canvas rect of [param size] centred between the hero and [param cell].
static func _pair_rect(d: ShotDungeon, cell: Vector2i, size: Vector2i) -> Rect2i:
	var centre := (d.cell_rect(d.hero().cell).get_center() + d.cell_rect(cell).get_center()) / 2.0
	return Rect2i(Vector2i((centre - Vector2(size) / 2.0).round()), size)


# The walkable cells at Chebyshev [param distance] from [param centre] that are empty and in view, in row order.
static func _cells_at(d: ShotDungeon, centre: Vector2i, distance: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dfloor := d.run.current_floor
	for y in range(centre.y - distance, centre.y + distance + 1):
		for x in range(centre.x - distance, centre.x + distance + 1):
			var c := Vector2i(x, y)
			if Dir8.chebyshev(c, centre) != distance or not dfloor.is_walkable(c) or not dfloor.is_visible(c):
				continue
			if dfloor.occupancy.at(c).is_empty() and not dfloor.traps.has_cell(c):
				out.append(c)
	return out


# How many of [param cell]'s eight neighbours are empty floor.
static func _free_ring(d: ShotDungeon, cell: Vector2i) -> int:
	var dfloor := d.run.current_floor
	var n := 0
	for side: Vector2i in Dir8.ALL8:
		var c := cell + side
		if dfloor.is_walkable(c) and dfloor.occupancy.at(c).is_empty():
			n += 1
	return n


# The first cell of [_cells_at] at [param distance] from [param centre] not in [param taken] and not beside any of them,
# or NO_CELL.
static func _cell_at(d: ShotDungeon, centre: Vector2i, distance: int, taken: Array[Vector2i]) -> Vector2i:
	for c: Vector2i in _cells_at(d, centre, distance):
		var near := false
		for other: Vector2i in taken:
			if Dir8.chebyshev(c, other) <= 1:
				near = true
				break
		if not near:
			return c
	return DungeonView.NO_CELL


# --- Step 5: the Colosseum fanfare -----------------------------------------------------------------------------------


func s_arena_victory(s: ShotSession) -> String:
	var d := await _arena_start(s)
	if d == null:
		return s.failure
	var started := [-1]
	d.ctx.replay.finale_played.connect(func(hold: float) -> void:
		started[0] = Engine.get_frames_drawn()
		s.note("the last kill played at frame %d (hold %.2f s)" % [started[0], hold]))
	var press_frame := Engine.get_frames_drawn()
	# Read before the win is written (the run's context goes with it).
	var banner := d.ctx.hud.floor_banner()
	var centre := Vector2i(d.cell_rect(d.hero().cell).get_center().round())
	var problem := await _arena_blow(s, d)
	if not problem.is_empty():
		return problem
	var frames := await _record_region(s, ARENA_FRAMES, ARENA_EVERY, Rect2i(Vector2i.ZERO, s.canvas), ARENA_WHOLE)
	var area := Rect2i(banner.get_global_rect()).grow(10) if is_instance_valid(banner) else Rect2i(100, 60, 520, 130)
	s.note("recorded from frame %d, every %d frames; the kill %d frames after the key press" % [press_frame, ARENA_EVERY,
			started[0] - press_frame if started[0] >= 0 else -1])
	var fanfare := d.scene.fanfare()
	if fanfare == null:
		return "no victory sequence started"
	s.note("thrown: %s; claimed %s (skipped %s)" % [fanfare.counts(), fanfare.is_claimed(), fanfare.was_skipped()])
	var strip: Array[Image] = []
	for i in range(1, frames.size(), 2):
		strip.append(frames[i])
	problem = _save_grid(s, strip, 6, "strip", 0.5)
	if not problem.is_empty():
		return problem
	# The banner from its drop to the clean stamp, ×3.
	var crops: Array[Image] = []
	for i in range(8, 30, 2):
		crops.append(frames[i].get_region(area.intersection(Rect2i(Vector2i.ZERO, frames[i].get_size()))))
	problem = _save_zoomed(s, crops, 4, "banner", 3)
	if not problem.is_empty():
		return problem
	# The sand round the hero at 1.5 s (the coins, the petals, the blood), ×2.
	var sand := Rect2i(centre - Vector2i(160, 100), Vector2i(320, 200)).intersection(Rect2i(Vector2i.ZERO, s.canvas))
	var lying: Array[Image] = [frames[30].get_region(sand)]
	problem = _save_zoomed(s, lying, 1, "sand", 2)
	if not problem.is_empty():
		return problem
	# The summary that opens once the win is written.
	if not await ShotUtil.until(s.tree, func() -> bool: return not d.results.is_empty(), 6.0):
		return "the win was not written"
	var result: RunResult = d.results[0]
	s.note("result: %s, prize %d (clean bonus %d), treasury %d" % [Enums.RunEnd.keys()[result.end], result.prize,
			result.clean_bonus, result.treasury_after])
	d.scene.queue_free()
	await ShotUtil.frames(s.tree, 2)
	App.last_result = result
	var menu := await _open_menu_now(s)
	var screen := menu.screen_node(MainMenu.SCREEN_SUMMARY) as RunSummaryScreen
	if screen == null or not screen.visible:
		return "the summary did not show"
	if screen.bursts() != null:
		screen.bursts().clear()
		screen.bursts().set_seed(SUMMARY_SEED)
	screen.play_sequence()
	var summary := await _record_region(s, 16, 9, Rect2i(Vector2i.ZERO, s.canvas))
	return _save_grid(s, summary, 4, "summary", 0.5)


func s_arena_settings(s: ShotSession) -> String:
	s.set_setting(Settings.REDUCE_FLASHING, true)
	s.set_setting(Settings.MOTION, Settings.MOTION_CALM)
	var d := await _arena_start(s, Settings.PARTICLES_REDUCED)
	if d == null:
		return s.failure
	var problem := await _arena_blow(s, d)
	if not problem.is_empty():
		return problem
	var frames := await _record_region(s, 18, 9, Rect2i(Vector2i.ZERO, s.canvas))
	var fanfare := d.scene.fanfare()
	s.note("calm: thrown %s" % [fanfare.counts() if fanfare != null else {}])
	problem = _save_grid(s, frames, 6, "calm", 0.5)
	if not problem.is_empty():
		return problem
	await ShotUtil.until(s.tree, func() -> bool: return not d.results.is_empty(), 6.0)
	d.scene.queue_free()
	await ShotUtil.frames(s.tree, 2)
	s.set_setting(Settings.REDUCE_FLASHING, false)
	s.set_setting(Settings.MOTION, Settings.MOTION_FULL)
	var instant := await _arena_start(s, Settings.PARTICLES_FULL, Settings.ANIMATION_INSTANT)
	if instant == null:
		return s.failure
	problem = await _arena_blow(s, instant)
	if not problem.is_empty():
		return problem
	frames = await _record_region(s, 12, 9, Rect2i(Vector2i.ZERO, s.canvas))
	fanfare = instant.scene.fanfare()
	s.note("instant: short form %s, thrown %s" % [fanfare.is_short() if fanfare != null else false,
			fanfare.counts() if fanfare != null else {}])
	return _save_grid(s, frames, 6, "instant", 0.5)


# The fixture's Veteran bout with Brannoc (colosseum_states' _bout) at [param speed], Particles at [param particles],
# every other effect at the player's defaults (shake, hit pause, sound with the window in the background), motion free,
# the bursts seeded; every foe but the nearest struck down as setup and that one moved beside the hero with 1 HP.
func _arena_start(s: ShotSession, particles: int = Settings.PARTICLES_FULL,
		speed: float = Settings.ANIMATION_NORMAL) -> ShotDungeon:
	s.set_setting(Settings.PARTICLES, particles)
	s.set_setting(Settings.SCREEN_SHAKE, Settings.SCREEN_SHAKE_FULL)
	s.set_setting(Settings.HIT_PAUSE, true)
	s.set_setting(Settings.AUDIO_MUTE_BACKGROUND, false)
	s.set_setting(Settings.TOOLTIP_DELAY, 5.0)
	_arena_clock()
	var holder: Object = (load("res://tools/screenshot/colosseum_states.gd") as GDScript).new()
	var d: ShotDungeon = await holder.call(&"_bout", s)
	if d == null:
		return null
	UiMotion.motion_held = false
	d.ctx.replay.set_animation_speed(speed)
	d.ctx.world.bursts().set_seed(ARENA_SEED)
	var run := d.run
	var foes := run.living_enemies()
	if foes.is_empty():
		s.failure = "the bout has no foe"
		return null
	var hero_cell := run.player.cell
	foes.sort_custom(func(a: Entity, b: Entity) -> bool:
		return Dir8.chebyshev(hero_cell, a.cell) < Dir8.chebyshev(hero_cell, b.cell))
	run.recorder.begin_round()
	for i in range(1, foes.size()):
		run.damage.apply(DamageRequest.make(run.player.id, foes[i].id, 1000.0, null))
	await d.flush()
	var last := foes[0]
	var beside := d.free_cells(1, 1)
	if Dir8.chebyshev(hero_cell, last.cell) > 1:
		if beside.is_empty():
			s.failure = "no free cell beside the hero"
			return null
		run.current_floor.occupancy.move(last, beside[0])
		run.update_fov()
	await d.set_hp(last, 1.0)
	await d.wait_idle()
	await ShotUtil.seconds(s.tree, 0.6)
	return d


# The hero's real blow at the last foe (beside it), which wins the bout.
func _arena_blow(s: ShotSession, d: ShotDungeon) -> String:
	var foes := d.run.living_enemies()
	if foes.size() != 1:
		return "%d foes left before the last blow" % foes.size()
	var action := d.move_action_toward(foes[0].cell)
	if action == &"":
		return "the last foe is not beside the hero"
	await ShotUtil.press_action(s.tree, action)
	if foes[0].is_alive() or not d.run.bout_won:
		return "the blow did not win the bout"
	return ""


# Under Movie Maker (or with --tune-clock) the mixer's and the UI's clocks become the frame clock, once a run (every
# voice and deck stopped first, so no fade straddles the two clocks), as tune_states does.
static func _arena_clock() -> void:
	if _arena_clock_set or (Engine.get_write_movie_path().is_empty()
			and not OS.get_cmdline_user_args().has("--tune-clock")):
		return
	_arena_clock_set = true
	Audio.stop_all()
	var frames := func() -> float: return Engine.get_process_frames() / 60.0
	Audio.clock = frames
	UiMotion.clock = frames
	print("SCREENSHOT note: the mixer and the UI on the frame clock at 60 frames a second")


# --- Helpers ---------------------------------------------------------------------------------------------------------


# The daily at the Normal speed, the banner gone (the springs need the world's clock running).
func _spring_start(s: ShotSession) -> ShotDungeon:
	s.set_setting(Settings.TOOLTIP_DELAY, 5.0)
	var d := await s.dungeon(1.0)
	if d == null:
		return null
	await d.wait_banner_gone()
	s.blink_period = 0.0
	return d


# The window's opening and a bag slot's hover at Interface motion [param level].
func _level_states(s: ShotSession, level: int) -> String:
	s.set_setting(Settings.MOTION, level)
	var d := await _spring_start(s)
	if d == null:
		return s.failure
	var window := d.ctx.windows.character()
	d.ctx.windows.open_character(WindowManager.TAB_BAG, true)
	var top := Rect2i(Vector2i(window.get_global_rect().position) - Vector2i(6, 8), Vector2i(110, 40))
	var problem := _save_zoomed(s, await _record_region(s, 10, 1, top), 10, "window_open", 3)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.3)
	var slot := _first_item_slot(window)
	if slot == null:
		return "no item in the bag"
	slot.notification(Control.NOTIFICATION_MOUSE_ENTER)
	return _save_zoomed(s, await _record_region(s, 10, 1, _around(slot, 10)), 10, "bag_hover")


# The first SlotView of [param window]'s shown tab that holds an item, or null.
static func _first_item_slot(window: Control) -> SlotView:
	for node: Node in window.find_children("*", "SlotView", true, false):
		var slot := node as SlotView
		if slot.is_visible_in_tree() and slot.has_item() and slot.drag_kind == SlotPayload.KIND_BAG:
			return slot
	for node: Node in window.find_children("*", "SlotView", true, false):
		var slot := node as SlotView
		if slot.is_visible_in_tree() and slot.has_item():
			return slot
	return null


# The main menu on its home screen, settled (its boot slide and fades over).
func _menu_at_home(s: ShotSession) -> MainMenu:
	var menu := await s.open_menu()
	await ShotUtil.seconds(s.tree, 0.4)
	return menu


# The main menu at home, then [param screen]'s staged opening recorded from the switch.
func _menu_opening(s: ShotSession, screen: StringName) -> String:
	var menu := await _menu_at_home(s)
	var problem := await _record_opening(s, func() -> void: menu.show_screen(screen))
	if problem.is_empty() and menu.current_screen() != screen:
		return "the menu did not show '%s' (it shows '%s')" % [screen, menu.current_screen()]
	return problem


# Calls [param start] (what opens the menu), then records [param area] (the whole canvas when empty) every second frame
# for [constant OPENING_FRAMES] frames: <state>_<suffix>.png, 4 a row (at half size when wide), with the strip's first
# four frames saved whole for the "strip" suffix.
func _record_opening(s: ShotSession, start: Callable, area: Rect2i = Rect2i(), suffix: String = "strip") -> String:
	var rect := area if area.has_area() else Rect2i(Vector2i.ZERO, s.canvas)
	start.call()
	var whole: Array = [0, 1, 2, 3, 4, 5] if suffix == "strip" else []
	var frames := await _record_region(s, OPENING_FRAMES, 2, rect, whole)
	return _save_grid(s, frames, 4, suffix, 0.5 if rect.size.x > 480 else 1.0)


# The rect of [param size] at the middle of the map area (a dialog's place).
static func _middle(d: ShotDungeon, size: Vector2i) -> Rect2i:
	var middle := d.ctx.map_area_rect().get_center() - Vector2(size) / 2.0
	return Rect2i(Vector2i(middle.round()), size)


# [param control]'s canvas rect grown by [param margin] pixels.
static func _around(control: Control, margin: int) -> Rect2i:
	return Rect2i(control.get_global_rect()).grow(margin)


# Tiles [param frames], each enlarged ×[param zoom] (nearest), [param columns] a row, into <state>_<suffix>.png.
func _save_zoomed(s: ShotSession, frames: Array[Image], columns: int, suffix: String, zoom: int = ZOOM) -> String:
	for frame: Image in frames:
		frame.resize(frame.get_width() * zoom, frame.get_height() * zoom, Image.INTERPOLATE_NEAREST)
	return _save_grid(s, frames, columns, suffix)


# --- Step 6: party select and the Library ---------------------------------------------------------------------------


func s_screens_party(s: ShotSession) -> String:
	var screen := await _party_open(s, true)
	if screen == null:
		return s.failure
	var problem := ""
	# Sylla picked into the second slot: her doll flies from her tile to the well (×1, ×2, ×3) and lands with dust.
	screen.choose_slot(1)
	await ShotUtil.seconds(s.tree, 0.4)
	screen.toggle_member("m2")
	var frames := await _record_region(s, 24, 1, _canvas(s))
	var path := _union([screen.tile_of("m2"), screen.card_at(2)], 8)
	problem = _save_grid(s, _crops(frames, path), 6, "pick")
	if problem.is_empty():
		problem = _save_zoomed(s, _crops(_every(frames, 10, 22, 1), _union([screen.card_doll(2).get_parent()], 10)), 6,
				"pick_well", 3)
	if problem.is_empty():
		problem = _save_zoomed(s, _crops(_every(frames, 0, 24, 2), _union([screen.payroll_box()], 2)), 3, "pick_count",
				2)
	if problem.is_empty():
		problem = _save_zoomed(s, _crops(_every(frames, 8, 20, 1), _union([screen.tile_of("m2")], 2)), 6, "pick_tile",
				3)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.5)
	# The same Space again: she flies back to her tile, whose doll hops; the card's lines fade in.
	screen.toggle_member("m2")
	frames = await _record_region(s, 20, 1, _canvas(s))
	problem = _save_grid(s, _crops(frames, path), 5, "drop")
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.5)
	# A swap: Sylla takes Brannoc's slot, both fly at once.
	screen.choose_slot(0)
	await ShotUtil.seconds(s.tree, 0.4)
	screen.toggle_member("m2")
	frames = await _record_region(s, 20, 1, _canvas(s))
	problem = _save_grid(s, _crops(frames, _union([screen.card_at(1), screen.tile_of("m1"), screen.tile_of("m2")], 8)),
			5, "swap")
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.5)
	# Slot 2 chosen (its card knocks), then the locked third card pressed (it shakes).
	var cards := _union([screen.card_at(1), screen.card_at(3)], 6)
	screen.choose_slot(1)
	frames = await _record_region(s, 8, 1, _canvas(s))
	screen.choose_slot(2)
	frames.append_array(await _record_region(s, 12, 1, _canvas(s)))
	problem = _save_zoomed(s, _crops(frames, cards), 5, "cards", 2)
	if not problem.is_empty():
		return problem
	# A tile hovered (Brannoc's doll lifts), a wounded member's (it does not), a card's.
	var hovered := {"hover_tile": screen.tile_of("m1"), "hover_wounded": screen.tile_of("m3"),
		"hover_card": screen.card_at(1)}
	for suffix: String in hovered:
		problem = _save_zoomed(s, await _hover_frames(s, hovered[suffix] as Control, 10, 4), 7, suffix, 3)
		if not problem.is_empty():
			return problem
	# P: the pet's tile slides out left, the next slides in from the right and hops.
	screen.cycle_pet()
	frames = await _record_region(s, 16, 1, _union([screen.card_at(0)], 2))
	problem = _save_zoomed(s, frames, 8, "pet", 2)
	if not problem.is_empty():
		return problem
	# The payroll turning short: the box knocks sideways as its danger frame shows, the fixes slide in.
	var profile := SaveManager.get_profile(ShotFixture.HERO)
	profile.gold = screen.quote().total + 3
	problem = SaveManager.commit_run(profile, SaveManager.stash_records())
	if not problem.is_empty():
		return problem
	screen.refresh()
	await ShotUtil.seconds(s.tree, 0.5)
	screen.choose_slot(1)
	await ShotUtil.seconds(s.tree, 0.4)
	screen.toggle_member("m1")
	frames = await _record_region(s, 18, 1, _canvas(s))
	s.note("the payroll is short by %d" % screen.quote().short)
	problem = _save_zoomed(s, _crops(frames, _union([screen.payroll_box()], 8)), 3, "short", 2)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.6)
	# The start: the party nods, the dolls hop, the coins fly to the treasury, which counts down.
	screen.apply_fix(0)
	await ShotUtil.seconds(s.tree, 0.6)
	var paid := screen.quote().total
	screen.start()
	s.note("the start pays %d; started %d" % [paid, s.started.size()])
	frames = await _record_region(s, 30, 1, _canvas(s))
	problem = _save_grid(s, _every(frames, 0, 30, 2), 5, "start", 0.5)
	if problem.is_empty():
		problem = _save_grid(s, _crops(_every(frames, 0, 16, 1), _union([screen.card_at(0), screen.card_at(2)], 6)),
				4, "start_cards")
	if problem.is_empty():
		problem = _save_grid(s, _every(frames, 2, 30, 3), 3, "start_coins")
	return problem


func s_screens_party_calm(s: ShotSession) -> String:
	s.set_setting(Settings.MOTION, Settings.MOTION_CALM)
	var screen := await _party_open(s, false)
	if screen == null:
		return s.failure
	screen.choose_slot(1)
	await ShotUtil.seconds(s.tree, 0.4)
	screen.toggle_member("m2")
	var frames := await _record_region(s, 12, 1, _canvas(s))
	return _save_grid(s, _crops(frames, _union([screen.tile_of("m2"), screen.card_at(2)], 8)), 6, "calm")


func s_screens_library(s: ShotSession) -> String:
	var library := await _library_open(s)
	if library == null:
		return s.failure
	var pages := DB.config.library.bestiary()
	var goblin := pages.find(DB.get_def(&"enemy.goblin") as EntityTemplate)
	var bat := pages.find(DB.get_def(&"enemy.bat") as EntityTemplate)
	var locked := -1
	for i: int in library.tile_count():
		if library.tile_state(i) == LibraryScreen.STATE_LOCKED and locked < 0:
			locked = i
	# Hovers: the Goblin's page (found: it lifts over its shadow, glints), the Giant Bat's (mastered: its square
	# knocks), a locked one (it shivers).
	var hovers: Array[Image] = []
	for index: int in [goblin, bat, locked]:
		hovers.append_array(await _hover_frames(s, library.tile_at(index), 12, 4))
	var problem := _save_zoomed(s, hovers, 16, "hover", 4)
	if not problem.is_empty():
		return problem
	# The other kinds: an item's tile, a property's.
	var kinds: Array[Image] = []
	for tab: StringName in [LibraryScreen.TAB_ITEMS, LibraryScreen.TAB_PROPS]:
		library.show_tab(tab)
		await ShotUtil.seconds(s.tree, 0.4)
		UiOpening.finish_all()
		await ShotUtil.frames(s.tree, 2)
		for i: int in library.tile_count():
			if library.tile_state(i) == LibraryScreen.STATE_OPEN:
				kinds.append_array(await _hover_frames(s, library.tile_at(i), 12, 4))
				break
	problem = _save_zoomed(s, kinds, 16, "kinds", 4)
	if not problem.is_empty():
		return problem
	library.show_tab(LibraryScreen.TAB_BEASTS)
	await ShotUtil.seconds(s.tree, 0.4)
	UiOpening.finish_all()
	library.select(bat)
	await ShotUtil.seconds(s.tree, 0.5)
	# A page turn: the Goblin's picture drops in, its name reveals, its sections rise.
	var panel := _union([library.page_panel()], 2)
	library.select(goblin)
	var frames := await _record_region(s, 24, 1, _canvas(s))
	problem = _save_grid(s, _crops(frames, panel), 8, "turn")
	if problem.is_empty():
		problem = _save_zoomed(s, _crops(_every(frames, 0, 16, 1), _union([library.page_well()], 10)), 8, "turn_well",
				3)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.5)
	# A held arrow: the first press turns with its motion, its repeats at once.
	await ShotUtil.tap_key(s.tree, KEY_RIGHT)
	frames = await _record_region(s, 4, 1, panel)
	for i in 6:
		var echo := InputEventKey.new()
		echo.keycode = KEY_RIGHT
		echo.physical_keycode = KEY_RIGHT
		echo.pressed = true
		echo.echo = true
		s.tree.root.push_input(echo)
		frames.append_array(await _record_region(s, 2, 1, panel))
	problem = _save_grid(s, frames, 8, "held")
	if not problem.is_empty():
		return problem
	library.select(goblin)
	await ShotUtil.seconds(s.tree, 0.5)
	# The page's picture well hovered: the picture hops.
	library.page_well().mouse_entered.emit()
	frames = await _record_region(s, 10, 1, _union([library.page_well()], 6))
	problem = _save_zoomed(s, frames, 10, "well", 3)
	if not problem.is_empty():
		return problem
	# A book's caption lifts 1 px while its tab is hovered. The tool's window lies off screen, so no pointer reaches the
	# bar: its hover style is drawn on the unselected tabs instead (what a hovered tab shows), between plain frames.
	var bar := library.tab_bar()
	var bar_area := _union([bar], 3)
	frames = await _record_region(s, 2, 1, bar_area)
	bar.add_theme_stylebox_override(&"tab_unselected", bar.get_theme_stylebox(&"tab_hovered"))
	frames.append_array(await _record_region(s, 2, 1, bar_area))
	bar.remove_theme_stylebox_override(&"tab_unselected")
	frames.append_array(await _record_region(s, 2, 1, bar_area))
	problem = _save_zoomed(s, frames, 1, "tabs", 4)
	if not problem.is_empty():
		return problem
	# A tab switch: the page slides from the tab's side, its tiles cascade by rows.
	await ShotUtil.tap_key(s.tree, KEY_TAB)
	frames = await _record_region(s, 12, 2, _canvas(s))
	problem = _save_grid(s, frames, 4, "tab", 0.5)
	if not problem.is_empty():
		return problem
	await ShotUtil.seconds(s.tree, 0.5)
	UiOpening.finish_all()
	# A ready chapter's row hovered (its reward and its Claim key cap lift), then claimed.
	var row := library.chapter_row("items.jewellery")
	if row == null:
		return "no Jewellery chapter row"
	var reward: Control = null
	for entry: Dictionary in library.chapter_rows():
		if entry["id"] == "items.jewellery":
			reward = entry["reward_label"]
	var row_rect := _union([row], 4)
	var right_part := Rect2i(Vector2i(int(reward.get_global_rect().position.x) - 6, row_rect.position.y),
			Vector2i(row_rect.end.x - int(reward.get_global_rect().position.x) + 6, row_rect.size.y))
	row.mouse_entered.emit()
	frames = await _record_region(s, 10, 1, right_part)
	row.mouse_exited.emit()
	frames.append_array(await _record_region(s, 4, 1, right_part))
	problem = _save_zoomed(s, frames, 2, "row", 4)
	if not problem.is_empty():
		return problem
	var treasury := Rect2i(Vector2i(s.canvas.x - 200, 0), Vector2i(200, 50))
	var flight := _union([row], 0).merge(treasury).grow(4)
	s.note("claim: '%s'" % library.claim("items.jewellery"))
	frames = await _record_region(s, 40, 1, _canvas(s))
	problem = _save_grid(s, _crops(_every(frames, 0, 40, 4), flight), 2, "claim")
	if problem.is_empty():
		problem = _save_zoomed(s, _crops(_every(frames, 0, 12, 1), right_part), 2, "claim_row", 3)
	if problem.is_empty():
		problem = _save_zoomed(s, _crops(_every(frames, 0, 40, 3), treasury), 7, "claim_treasury", 2)
	return problem


func s_screens_feats(s: ShotSession) -> String:
	var result := RunResult.new()
	result.profile_name = ShotFixture.HERO
	result.end = Enums.RunEnd.LEFT_UNSAVED
	result.kind = Enums.DungeonKind.RANDOM
	result.feats = PackedStringArray(["feat.storm", "feat.thread"])
	var error := SaveManager.record_run(result)
	if not error.is_empty():
		return error
	var library := await _library_open(s)
	if library == null:
		return s.failure
	library.show_tab(LibraryScreen.TAB_FEATS)
	await ShotUtil.seconds(s.tree, 0.4)
	UiOpening.finish_all()
	var rules: FeatRules = DB.config.feats
	var thread := rules.feats.find(rules.feat(&"feat.thread"))
	var locked := -1
	for i: int in library.tile_count():
		if library.tile_state(i) == LibraryScreen.STATE_LOCKED and locked < 0:
			locked = i
	var hovers: Array[Image] = []
	for index: int in [thread, locked]:
		hovers.append_array(await _hover_frames(s, library.tile_at(index), 12, 4))
	var problem := _save_zoomed(s, hovers, 16, "hover", 4)
	if not problem.is_empty():
		return problem
	library.select(thread)
	await ShotUtil.seconds(s.tree, 0.5)
	s.note("wear: '%s'" % library.wear_chosen())
	var frames := await _record_region(s, 18, 1, _canvas(s))
	var strip := library.strip_title()
	if strip == null:
		return "no worn title in the strip"
	var name_rect := Rect2i(strip.get_global_rect())
	name_rect = Rect2i(name_rect.position - Vector2i(48, 6), Vector2i(180, name_rect.size.y + 14))
	problem = _save_zoomed(s, _crops(frames, name_rect), 6, "wear", 3)
	if problem.is_empty():
		problem = _save_zoomed(s, _crops(_every(frames, 0, 8, 1), _union([library.tile_at(thread)], 2)), 8,
				"wear_tile", 4)
	return problem


# The guild fixture (with its pets) in party select, the daily's, Particles Full; with [param record] its opening
# recorded from the switch (_open, _open_cards, _open_count); then settled.
func _party_open(s: ShotSession, record: bool) -> PartySelectScreen:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var error: String = GuildStates.new()._install_pets()
	if error.is_empty():
		error = GuildStates.new()._install_guild()
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await _menu_at_home(s)
	menu.start_run(ShotFixture.daily_selection())
	if menu.current_screen() != MainMenu.SCREEN_PARTY:
		s.failure = "the daily did not open party select (screen '%s')" % menu.current_screen()
		return null
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	if record:
		var frames := await _record_region(s, 24, 2, _canvas(s), [0, 3, 6, 9, 12])
		var problem := _save_grid(s, frames, 6, "open", 0.5)
		if problem.is_empty():
			problem = _save_grid(s, _crops(frames, _union([screen.card_at(0), screen.card_at(3)], 10)), 4, "open_cards")
		if problem.is_empty():
			problem = _save_zoomed(s, _crops(_every(frames, 8, 24, 1), _union([screen.payroll_box()], 2)), 4,
					"open_count", 2)
		if not problem.is_empty():
			s.failure = problem
			return null
	await ShotUtil.seconds(s.tree, 0.5)
	UiOpening.finish_all()
	screen.settle_motion()
	return screen


# The Library fixture, the Library shown and settled, Particles Full.
func _library_open(s: ShotSession) -> LibraryScreen:
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_FULL)
	var error: String = LibraryStates.new()._install()
	if not error.is_empty():
		s.failure = error
		return null
	var menu := await _menu_at_home(s)
	menu.show_screen(MainMenu.SCREEN_LIBRARY)
	await ShotUtil.seconds(s.tree, 0.5)
	UiOpening.finish_all()
	await ShotUtil.frames(s.tree, 2)
	return menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen


# [param control] hovered for [param on] frames (its drawings recorded round it), then left for [param off] frames.
func _hover_frames(s: ShotSession, control: Control, on: int, off: int) -> Array[Image]:
	var area := _around(control, 4)
	control.mouse_entered.emit()
	var frames := await _record_region(s, on, 1, area)
	control.mouse_exited.emit()
	if off > 0:
		frames.append_array(await _record_region(s, off, 1, area))
	return frames


func _canvas(s: ShotSession) -> Rect2i:
	return Rect2i(Vector2i.ZERO, s.canvas)


# [param frames] cut to [param rect] (canvas pixels), copies.
static func _crops(frames: Array[Image], rect: Rect2i) -> Array[Image]:
	var out: Array[Image] = []
	for frame: Image in frames:
		out.append(frame.get_region(rect.intersection(Rect2i(Vector2i.ZERO, frame.get_size()))))
	return out


# Every [param step]th of [param frames] from [param from] to [param to] (exclusive).
static func _every(frames: Array[Image], from: int, to: int, step: int) -> Array[Image]:
	var out: Array[Image] = []
	for i in range(from, mini(to, frames.size()), maxi(step, 1)):
		out.append(frames[i])
	return out


# The canvas rect covering [param controls], grown by [param margin].
static func _union(controls: Array, margin: int) -> Rect2i:
	var rect := Rect2()
	var first := true
	for item: Variant in controls:
		var control := item as Control
		if control == null or not is_instance_valid(control):
			continue
		rect = control.get_global_rect() if first else rect.merge(control.get_global_rect())
		first = false
	return Rect2i(rect.grow(margin))


# --- Step 7: tuning (DECISIONS MJ13, MJ15; ARCHITECTURE §40.8; docs/status/juice2_tune.md) -------------------------


## Step 7: one line of milestone 21's samples a frame while a tune2 state runs, beside TuneStates' Sampler:
## "TUNE j <frame> d=<dots> bd=<droplets in the air> pl=<pools spreading> la=<glows shown> ll=<loot lights>
## lm=<motes> sp=<live springs> spt=<the springs' driver this frame, µs>". It steps the springs itself (UiSpring.driven
## off, the same step on the same signal) to time the driver, and gives it back when it leaves.
class JuiceSampler extends Node:
	var world: DungeonView = null
	var _spring_us: int = 0
	var _stepper: Callable = Callable()

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		process_priority = 100001
		UiSpring.driven = false
		_stepper = func() -> void:
			var before := Time.get_ticks_usec()
			UiSpring.advance_all(get_tree().root.get_process_delta_time())
			_spring_us = Time.get_ticks_usec() - before
		get_tree().process_frame.connect(_stepper)

	func _exit_tree() -> void:
		if _stepper.is_valid() and get_tree().process_frame.is_connected(_stepper):
			get_tree().process_frame.disconnect(_stepper)
		UiSpring.driven = true

	func _process(_delta: float) -> void:
		var dots := 0
		var drops := 0
		var pools := 0
		var auras := 0
		var loot_lights := 0
		var motes := 0
		if world != null and is_instance_valid(world):
			dots = world.blood().dot_count()
			drops = world.blood_bursts().world_count()
			pools = world.blood().spreading_count()
			auras = world.loot_aura().shown_ids().size()
			for entry: Dictionary in world.light().lights():
				if entry.get("kind", &"") == WorldLight.KIND_LOOT:
					loot_lights += 1
			motes = world.loot_bursts().world_count()
		print("TUNE j %d d=%d bd=%d pl=%d la=%d ll=%d lm=%d sp=%d spt=%d" % [Engine.get_frames_drawn(), dots, drops,
				pools, auras, loot_lights, motes, UiSpring.live_count(), _spring_us])


## Step 7: the presentation seed of the tuning scenes' blood and motes.
const TUNE2_SEED := 20261111
## Step 7: how much tougher the melee's Goblins are (setup outside the rules: the kit hero kills a floor-1 Goblin in one
## blow, as a deeper floor's foe would not).
const TUNE2_TOUGHNESS := 3.0
## Step 7: tune2_loot's piles (each rarity twice and gold) and how far the hero walks into their room.
const TUNE2_PILES: Array[StringName] = [&"it.ankus", &"it.arbalest", &"it.agate_ring_of_wizardry",
	&"it.amethyst_ring_of_vitality", &"it.amulet_of_bloodlust", &"it.arbalest", &"it.agate_ring_of_wizardry",
	&"it.amethyst_ring_of_vitality", &"it.amulet_of_bloodlust", &"item.gold"]
const TUNE2_WALK_IN := 3
## Step 7: tune2_menus' complex main-menu screens, in turn, and the tab each switches to (-1, &"": none).
const TUNE2_SCREENS: Array[StringName] = [MainMenu.SCREEN_GUILD, MainMenu.SCREEN_MARKET, MainMenu.SCREEN_LIBRARY,
	MainMenu.SCREEN_COLOSSEUM, MainMenu.SCREEN_ABYSS, MainMenu.SCREEN_GRAVEYARD, MainMenu.SCREEN_CHARACTERS,
	MainMenu.SCREEN_CREATE, MainMenu.SCREEN_SETTINGS]
## Step 7: perf_juice2's aura piles in view, its timed runs (real seconds) and its menus' first frames.
const TUNE2_PERF_PILES := 20
const TUNE2_PERF_SECONDS := 4.0
const TUNE2_FIRST_FRAMES := 5
## fix/menu-open-stall: perf_menus' switches of each screen per case (unchanged, changed).
const PERF_MENUS_SWITCHES := 5
## fix/menu-open-stall: the screens menus_reopen records shown again (the ones that keep their rows).
const REOPEN_SCREENS: Array[StringName] = [MainMenu.SCREEN_GUILD, MainMenu.SCREEN_MARKET, MainMenu.SCREEN_LIBRARY,
	MainMenu.SCREEN_COLOSSEUM, MainMenu.SCREEN_ABYSS]
## fix/library-first-show: perf_library's new menu scenes (each the Library's first show) and the frames after a switch
## whose longest it reports.
const PERF_LIBRARY_MENUS := 5
const PERF_LIBRARY_AFTER := 4
## fix/library-first-show: how long perf_library stays at home in a new menu before the switch (the warm-up's time),
## and the menu's first frames left out of the home frames it reports (its first layout and drawing).
const PERF_LIBRARY_HOME := 0.6
const PERF_LIBRARY_SKIP := 2


func s_tune2_melee(s: ShotSession) -> String:
	return await _tune2_melee(s, Settings.ANIMATION_NORMAL)


func s_tune2_melee_fast(s: ShotSession) -> String:
	return await _tune2_melee(s, Settings.ANIMATION_FAST)


# A long melee at [param speed], every blow real: three Goblins round the hero (the first between it and a wall, so its
# heavy blows splash the wall), struck down in turn while the others strike back; a fresh Goblin killed by a real crit
# (the crit made sure as setup); a champion struck down (its two pools, its hoard's flare); a centaur's arrows on the
# hero from a few cells; a real crit on the hero.
func _tune2_melee(s: ShotSession, speed: float) -> String:
	var d := await _tune2_start(s, speed)
	if d == null:
		return _tune_end(s, s.failure)
	var hero := d.hero()
	var wall := _wall_spot(d)
	if not wall.is_empty():
		await d.teleport(wall[0])
	await _wait(s, 1.0)
	var foes: Array[Entity] = []
	if not wall.is_empty() and d.run.current_floor.is_free(wall[1]):
		var first := await d.spawn(GOBLIN, wall[1])
		if first != null:
			foes.append(first)
	for c: Vector2i in d.free_cells(1, 1):
		if foes.size() >= 3:
			break
		var goblin := await d.spawn(GOBLIN, c)
		if goblin != null:
			foes.append(goblin)
	_mark(s, "melee: %d Goblins round the hero, a wall behind the first: %s" % [foes.size(), not wall.is_empty()])
	await _wait(s, 0.8)
	for foe: Entity in foes:
		if d.run == null or d.run.ended:
			return _tune_end(s, "the hero died in the melee")
		if not foe.is_alive():
			continue
		_mark(s, "melee: the hero strikes Goblin %d" % foe.id)
		var fight := await _strike_down(s, d, foe, _no_frames, TUNE2_TOUGHNESS)
		_mark(s, "melee: Goblin %d %s after %d blows; dots %d, splattered cells %d" % [foe.id,
				"down" if not foe.is_alive() else "alive", int(fight["blows"]), d.ctx.world.blood().dot_count(),
				d.ctx.world.blood().cells().size()])
		await _wait(s, 0.3)
	await _wait(s, 0.6)
	# A real crit kill: a fresh Goblin (one blow kills it) and the hero's crit made sure.
	var cells := d.free_cells(1, 1)
	if not cells.is_empty():
		var goblin := await d.spawn(GOBLIN, cells[0])
		if goblin != null:
			await _wait(s, 0.5)
			_mark(s, "melee: a real crit kill")
			await _sure_crit_blow(s, d, hero, goblin)
			await _wait(s, 1.2)
	# A champion (setup: the core's champion record on a Goblin, its hoard an Epic ring and 40 gold): its body is big,
	# so it leaves two pools, and its hoard drops in view.
	cells = d.free_cells(1, 1)
	if not cells.is_empty():
		var champion := await _champion_at(d, cells[0])
		if champion != null:
			_mark(s, "melee: a champion beside the hero")
			await _wait(s, 0.6)
			var fight := await _strike_down(s, d, champion, _no_frames, 2.0)
			_mark(s, "melee: the champion %s after %d blows; pools spreading %d, splattered cells %d" % [
					"down" if not champion.is_alive() else "alive", int(fight["blows"]),
					d.ctx.world.blood().spreading_count(), d.ctx.world.blood().cells().size()])
			await _wait(s, 1.5)
	# A centaur's arrows from three or four cells (a ranged blow on the hero: the hero's blood).
	cells = d.free_cells(3, 4)
	if not cells.is_empty() and d.run != null and not d.run.ended:
		var centaur := await d.spawn(&"enemy.centaur", cells[cells.size() >> 1])
		if centaur != null:
			_mark(s, "melee: a centaur at %d cells" % Dir8.chebyshev(centaur.cell, hero.cell))
			for _i in 4:
				if d.run == null or d.run.ended:
					break
				if hero.stats.hp.current < hero.stats.hp.maximum() * 0.5:
					await d.set_hp(hero, hero.stats.hp.maximum())
				var before := hero.stats.hp.current
				await ShotUtil.press_action(s.tree, &"wait")
				await d.wait_idle()
				await _wait(s, 0.35)
				_mark(s, "melee: a round waited under the centaur (the hero lost %.0f)" % (before - hero.stats.hp.current))
			if centaur.is_alive():
				d.run.recorder.begin_round()
				d.run.damage.apply(DamageRequest.make(hero.id, centaur.id, 100000.0, null))
				await d.flush()
	# A real crit on the hero: a Goblin beside it, its crit made sure.
	cells = d.free_cells(1, 1)
	if not cells.is_empty() and d.run != null and not d.run.ended:
		var brute := await d.spawn(GOBLIN, cells[0])
		if brute != null:
			await d.set_hp(hero, hero.stats.hp.maximum())
			var crit := _crit_modifier(brute)
			_mark(s, "melee: a real crit on the hero")
			await ShotUtil.press_action(s.tree, &"wait")
			await d.wait_idle()
			_drop_modifier(brute, crit)
	await _wait(s, 2.5)
	s.note("melee at speed %.1f: dots %d, splattered cells %d" % [speed, d.ctx.world.blood().dot_count(),
			d.ctx.world.blood().cells().size()])
	return _tune_end(s, "")


func s_tune2_loot(s: ShotSession) -> String:
	var d := await _tune2_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	var plan := _unseen_room(d)
	if plan.is_empty():
		return _tune_end(s, "no room out of the hero's sight")
	var piles: Array[Vector2i] = plan["piles"]
	var full: Array[Vector2i] = plan["path"]
	var entry: int = plan["entry"]
	var room: Rect2i = plan["room"]
	# The walk starts where none of the room can be seen: up to eight cells before its edge (the hero's own cell at
	# worst), then into it TUNE2_WALK_IN cells.
	var start := -1
	for k in range(entry - 8, entry - 2):
		if k < 0:
			continue
		await d.teleport(full[k])
		if not _sees_any(d, room):
			start = k
			break
	if start < 0:
		return _tune_end(s, "every cell before the room sees into it")
	var path: Array[Vector2i] = full.slice(start + 1, mini(full.size(), entry + TUNE2_WALK_IN))
	var placed: Array[Entity] = []
	for k in mini(piles.size(), TUNE2_PILES.size()):
		var pile := await d.spawn(&"prop.pile", piles[k])
		if pile == null:
			continue
		pile.pile.clear()
		var item := DB.item(TUNE2_PILES[k])
		pile.pile.append(ItemStack.new(item, 37 if TUNE2_PILES[k] == &"item.gold" else 1))
		placed.append(pile)
	await d.flush()
	var seen := 0
	for pile: Entity in placed:
		if d.run.current_floor.is_visible(pile.cell):
			seen += 1
	_mark(s, "loot: %d piles placed in a room the hero cannot see (%d in view), %d steps to walk" % [placed.size(), seen,
			path.size()])
	await _wait(s, 1.0)
	for c: Vector2i in path:
		if d.run == null or d.run.ended:
			break
		for _try in 2:
			var action := d.move_action_toward(c)
			if action == &"" or d.hero().cell == c:
				break
			await ShotUtil.press_action(s.tree, action)
			await d.wait_idle()
			await _wait(s, 0.12)
		var shown := 0
		for pile: Entity in placed:
			if pile.is_alive() and d.run.current_floor.is_visible(pile.cell):
				shown += 1
		_mark(s, "loot: the hero on %s; %d piles in view" % [d.hero().cell, shown])
	await _wait(s, 3.0)
	# A champion's hoard dropped by a real kill (the core's own ItemPiles.drop in the kill's round).
	var cells := d.free_cells(1, 1)
	if not cells.is_empty():
		var champion := await _champion_at(d, cells[0])
		if champion != null:
			_mark(s, "loot: a champion beside the hero (its hoard an Epic ring)")
			await _wait(s, 0.5)
			await _strike_down(s, d, champion, _no_frames, 1.5)
			await _wait(s, 2.0)
	# Monsters on and above piles: a Goblin on a Legendary's cell, one on the cell above an Epic's.
	var on_pile := false
	var above_pile := false
	for pile: Entity in placed:
		if not pile.is_alive() or not d.run.current_floor.is_visible(pile.cell):
			continue
		var tier := d.ctx.world.loot_aura().aura_tier(pile.id)
		if not on_pile and tier >= 4 and d.run.current_floor.is_free(pile.cell):
			on_pile = await d.spawn(GOBLIN, pile.cell) != null
		elif not above_pile and tier == 3 and d.run.current_floor.is_free(pile.cell + Vector2i(0, -1)):
			above_pile = await d.spawn(GOBLIN, pile.cell + Vector2i(0, -1)) != null
	_mark(s, "loot: a Goblin on a Legendary's pile %s, one above an Epic's %s" % [on_pile, above_pile])
	await _wait(s, 3.0)
	var aura := d.ctx.world.loot_aura()
	s.note("loot: %d glows shown, flares %s" % [aura.shown_ids().size(), _flares(aura, placed)])
	return _tune_end(s, "")


func s_tune2_menus(s: ShotSession) -> String:
	_tune2_settings(s)
	var error := _tune2_fixtures()
	if not error.is_empty():
		return _tune_end(s, error)
	var menu := await _open_menu_now(s)
	_tune2_logs(s, null)
	await _wait(s, 1.5)
	for screen: StringName in TUNE2_SCREENS:
		_mark(s, "menus: home → %s" % screen)
		menu.show_screen(screen)
		await _wait(s, 1.2)
		if _tune2_tab(s, menu, screen):
			await _wait(s, 0.9)
		_mark(s, "menus: %s → home" % screen)
		await ShotUtil.tap_key(s.tree, KEY_ESCAPE)
		await _wait(s, 0.4)
		if menu.current_screen() != MainMenu.SCREEN_HOME:
			menu.show_screen(MainMenu.SCREEN_HOME)
		await _wait(s, 0.6)
	_mark(s, "menus: Help")
	menu.open_help()
	await _wait(s, 1.2)
	await ShotUtil.tap_key(s.tree, KEY_ESCAPE)
	await _wait(s, 0.8)
	# Quick switches, as a player hunting for a screen does: the Guild, home, the Market, home within 2 s.
	for screen: StringName in [MainMenu.SCREEN_GUILD, MainMenu.SCREEN_HOME, MainMenu.SCREEN_MARKET,
			MainMenu.SCREEN_HOME]:
		_mark(s, "menus: quick switch to %s" % screen)
		menu.show_screen(screen)
		await _wait(s, 0.45)
	await _wait(s, 1.0)
	# The dungeon's complex windows: the Character window, the map, the escape menu.
	menu.queue_free()
	if _sampler != null and is_instance_valid(_sampler):
		_sampler.queue_free()
	_sampler = null
	await ShotUtil.frames(s.tree, 2)
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	_juice_world(s, d)
	await _wait(s, 1.0)
	for action: StringName in [&"toggle_character", &"toggle_character", &"toggle_map", &"toggle_map"]:
		_mark(s, "menus: %s" % action)
		await ShotUtil.press_action(s.tree, action)
		await _wait(s, 1.0)
	_mark(s, "menus: the escape menu")
	await ShotUtil.tap_key(s.tree, KEY_ESCAPE)
	await _wait(s, 1.0)
	await ShotUtil.tap_key(s.tree, KEY_ESCAPE)
	await _wait(s, 1.0)
	return _tune_end(s, "")


func s_tune2_party(s: ShotSession) -> String:
	_tune2_settings(s)
	var error: String = GuildStates.new()._install_pets()
	if error.is_empty():
		error = GuildStates.new()._install_guild()
	if not error.is_empty():
		return _tune_end(s, error)
	var menu := await _open_menu_now(s)
	_tune2_logs(s, null)
	# The run's start as App plays it: the hold party select asked for in the same frame, then the wipe out of the
	# middle (App._fade_to: the tool never changes scenes), the void a moment, and back.
	menu.run_starter = func(selection: RunSelection) -> void:
		s.started.append(selection)
		_tune2_wipe(s)
	await _wait(s, 1.5)
	_mark(s, "party: the daily → party select")
	menu.start_run(ShotFixture.daily_selection())
	if menu.current_screen() != MainMenu.SCREEN_PARTY:
		return _tune_end(s, "the daily did not open party select (screen '%s')" % menu.current_screen())
	var screen := menu.screen_node(MainMenu.SCREEN_PARTY) as PartySelectScreen
	await _wait(s, 1.5)
	_mark(s, "party: slot 2 chosen, Sylla picked")
	screen.choose_slot(1)
	await _wait(s, 0.5)
	screen.toggle_member("m2")
	await _wait(s, 1.0)
	_mark(s, "party: Sylla taken out")
	screen.toggle_member("m2")
	await _wait(s, 1.0)
	_mark(s, "party: Sylla picked again")
	screen.toggle_member("m2")
	await _wait(s, 1.0)
	_mark(s, "party: slot 1 chosen, Sylla swapped for Brannoc")
	screen.choose_slot(0)
	await _wait(s, 0.4)
	screen.toggle_member("m2")
	await _wait(s, 1.0)
	_mark(s, "party: P")
	screen.cycle_pet()
	await _wait(s, 1.0)
	_mark(s, "party: Enter")
	var refusal := screen.start()
	_mark(s, "party: started (%s), the wipe held %s" % ["refused: " + refusal if not refusal.is_empty() else "paid",
			App.is_holding_change()])
	await _wait(s, 2.0)
	return _tune_end(s, "" if s.started.size() == 1 else "the start was not asked once (%d)" % s.started.size())


func s_tune2_library(s: ShotSession) -> String:
	_tune2_settings(s)
	_tune2_logs(s, null)
	var library := await _library_open(s)
	if library == null:
		return _tune_end(s, s.failure)
	await _wait(s, 1.0)
	# The pointer sweeping the first row of tiles, a quarter second on each.
	_mark(s, "library: hovers along a row")
	for i in mini(8, library.tile_count()):
		var tile := library.tile_at(i)
		tile.mouse_entered.emit()
		await _wait(s, 0.25)
		tile.mouse_exited.emit()
	await _wait(s, 0.5)
	_mark(s, "library: page turns by the arrow, 0.5 s apart")
	for _i in 4:
		await ShotUtil.tap_key(s.tree, KEY_RIGHT)
		await _wait(s, 0.5)
	_mark(s, "library: an arrow held (the OS's repeats, 30 a second, after 0.5 s)")
	var down := ShotUtil.key_event(KEY_RIGHT, true)
	s.tree.root.push_input(down)
	await _wait(s, 0.5)
	for _i in 15:
		var echo := InputEventKey.new()
		echo.keycode = KEY_RIGHT
		echo.physical_keycode = KEY_RIGHT
		echo.pressed = true
		echo.echo = true
		s.tree.root.push_input(echo)
		await ShotUtil.frames(s.tree, 2)
	s.tree.root.push_input(ShotUtil.key_event(KEY_RIGHT, false))
	await _wait(s, 0.8)
	_mark(s, "library: the page's well hovered")
	library.page_well().mouse_entered.emit()
	await _wait(s, 0.6)
	library.page_well().mouse_exited.emit()
	_mark(s, "library: a tab switch")
	await ShotUtil.tap_key(s.tree, KEY_TAB)
	await _wait(s, 1.2)
	var row := library.chapter_row("items.jewellery")
	if row != null:
		_mark(s, "library: the Jewellery row hovered, then claimed")
		row.mouse_entered.emit()
		await _wait(s, 0.6)
		s.note("claim: '%s'" % library.claim("items.jewellery"))
		await _wait(s, 2.0)
		# The claim's save rebuilds the strip: the hovered row may be gone.
		if is_instance_valid(row):
			row.mouse_exited.emit()
	await _wait(s, 0.5)
	return _tune_end(s, "")


func s_tune2_bout(s: ShotSession) -> String:
	_tune2_settings(s)
	_arena_clock_set = true
	var d := await _arena_start(s)
	if d == null:
		return _tune_end(s, s.failure)
	_tune_world(s, d, Settings.ANIMATION_NORMAL)
	_juice_world(s, d)
	d.ctx.world.bursts().set_seed(ARENA_SEED)
	await _wait(s, 1.5)
	_mark(s, "bout: the last blow")
	var problem := await _arena_blow(s, d)
	if not problem.is_empty():
		return _tune_end(s, problem)
	if not await _until_frames(s, func() -> bool: return not d.results.is_empty(), 8.0):
		return _tune_end(s, "the win was not written")
	_mark(s, "bout: the win written")
	var fanfare := d.scene.fanfare()
	s.note("bout: thrown %s; claimed %s (skipped %s)" % [fanfare.counts() if fanfare != null else {},
			fanfare.is_claimed() if fanfare != null else false, fanfare.was_skipped() if fanfare != null else false])
	await _wait(s, 0.6)
	return _tune_end(s, await _summary(s, d.results[0], 6.0))


func s_tune2_extremes(s: ShotSession) -> String:
	_tune2_settings(s)
	s.set_setting(Settings.BLOOD, Settings.BLOOD_OFF)
	s.set_setting(Settings.MOTION, Settings.MOTION_OFF)
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_OFF)
	s.set_setting(Settings.LIGHT, Settings.LIGHT_OFF)
	s.set_setting(Settings.REDUCE_FLASHING, true)
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL, false)
	if d == null:
		return _tune_end(s, s.failure)
	_juice_world(s, d)
	var report := PackedStringArray()
	report.append("off: %s" % await _extreme_pass(s, d))
	s.set_setting(Settings.MOTION, Settings.MOTION_CALM)
	s.set_setting(Settings.BLOOD, Settings.BLOOD_LIGHT)
	s.set_setting(Settings.PARTICLES, Settings.PARTICLES_REDUCED)
	s.set_setting(Settings.LIGHT, Settings.LIGHT_SOFT)
	s.set_setting(Settings.REDUCE_FLASHING, false)
	await _wait(s, 0.5)
	report.append("calm and light: %s" % await _extreme_pass(s, d))
	for line: String in report:
		s.note(line)
	return _tune_end(s, "")


func s_tune2_skip(s: ShotSession) -> String:
	_tune2_settings(s)
	return await s_tune_skip(s)


func s_tune2_instant(s: ShotSession) -> String:
	_tune2_settings(s)
	return await s_tune_instant(s)


func s_perf_juice2(s: ShotSession) -> String:
	_tune2_settings(s)
	var d := await _tune_start(s, Settings.ANIMATION_NORMAL)
	if d == null:
		return _tune_end(s, s.failure)
	if not await _redraw_as(d, &"biome.orc"):
		return _tune_end(s, "no Orcish Mines biome")
	d.scene.play_floor_sound()
	if _sampler != null and is_instance_valid(_sampler):
		_sampler.process_mode = Node.PROCESS_MODE_DISABLED
	var logging := Audio.voice_started.is_connected(_on_voice)
	if logging:
		Audio.voice_started.disconnect(_on_voice)
	var world := d.ctx.world
	var hero := d.hero()
	var goblins: Array[Entity] = []
	for c: Vector2i in d.free_cells(1, 3):
		if goblins.size() >= 12:
			break
		var goblin := await d.spawn(GOBLIN, c)
		if goblin != null:
			goblins.append(goblin)
	var kinds: Array[StringName] = [LOOT_ITEMS[4], LOOT_ITEMS[3], LOOT_ITEMS[4], LOOT_ITEMS[2], LOOT_ITEMS[4],
		LOOT_ITEMS[1]]
	var piles := 0
	for c: Vector2i in d.free_cells(4, 8):
		if piles >= TUNE2_PERF_PILES:
			break
		var pile := await d.spawn(&"prop.pile", c)
		if pile == null:
			continue
		pile.pile.clear()
		pile.pile.append(ItemStack.new(DB.item(kinds[piles % kinds.size()]), 1))
		piles += 1
	await d.flush()
	# The floor's blood at its budget: 4,000 dots and 40 cells splattered twice round the hero.
	var blood := world.blood()
	var rng := RandomNumberGenerator.new()
	rng.seed = TUNE2_SEED
	var dfloor := d.run.current_floor
	var floor_cells: Array[Vector2i] = []
	for y in range(hero.cell.y - 8, hero.cell.y + 9):
		for x in range(hero.cell.x - 12, hero.cell.x + 13):
			var c := Vector2i(x, y)
			if dfloor.in_bounds(c) and dfloor.is_walkable(c) and dfloor.is_visible(c):
				floor_cells.append(c)
	if floor_cells.is_empty():
		return _tune_end(s, "no floor in view")
	for _i in BloodView.DOT_BUDGET:
		var c := floor_cells[rng.randi_range(0, floor_cells.size() - 1)]
		blood.add_dot(Vector2(c * DungeonView.CELL_SIZE) + Vector2(rng.randi_range(0, 30), rng.randi_range(0, 30)),
				2 if rng.randf() < 0.8 else 1, Color(0.72, 0.23, 0.18))
	for k in mini(40, floor_cells.size()):
		blood.add_hit(floor_cells[k], Vector2.RIGHT, dfloor)
		blood.add_hit(floor_cells[k], Vector2.DOWN, dfloor)
	world.screen_fx().set_low_health(0.6)
	UiMotion.motion_held = false
	await ShotUtil.frames(s.tree, 10)
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	var capped := await _perf2_busy(d, world, hero, goblins, floor_cells, rng)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var unlimited := await _perf2_busy(d, world, hero, goblins, floor_cells, rng)
	var quiet := await _perf_quiet(world)
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	s.note("perf2 window %s factor %d: %d Goblins, %d piles (%d glows shown), %d dots, %d splattered cells, music %s, "
			% [s.tree.root.size, s.factor, goblins.size(), piles, world.loot_aura().shown_ids().size(), blood.dot_count(),
			blood.cells().size(), Audio.playing_music()] + "ambience %s" % Audio.playing_ambience())
	s.note("busy at the 60 fps cap with vsync: %s" % capped)
	s.note("busy unlimited: %s" % unlimited)
	s.note("idle unlimited (no particles, flashes or shake; the dots, glows and lights stay): %s" % quiet)
	s.note("memory: static %.1f MB (peak %.1f), video %.1f MB, textures %.1f MB, objects %d, nodes %d" % [
			Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
			Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0,
			int(Performance.get_monitor(Performance.OBJECT_COUNT)),
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	world.screen_fx().set_low_health(0.0)
	# The complex menus' first frames at this window (UI_DESIGN 33.10: the Guild's ≤ 16.7 ms at 1920×1080): the call
	# that shows the screen, and the time to the next frame drawn, TUNE2_FIRST_FRAMES times each.
	d.scene.queue_free()
	await ShotUtil.frames(s.tree, 3)
	var error := _tune2_fixtures()
	if not error.is_empty():
		return _tune_end(s, error)
	var menu := await _open_menu_now(s)
	# Unlimited frames (no vsync wait in what is timed).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await ShotUtil.seconds(s.tree, 0.6)
	for screen: StringName in TUNE2_SCREENS:
		var calls: Array[float] = []
		var frames: Array[float] = []
		for _i in TUNE2_FIRST_FRAMES:
			await RenderingServer.frame_post_draw
			var before := Time.get_ticks_usec()
			menu.show_screen(screen)
			calls.append(float(Time.get_ticks_usec() - before) / 1000.0)
			await RenderingServer.frame_post_draw
			frames.append(float(Time.get_ticks_usec() - before) / 1000.0)
			await ShotUtil.seconds(s.tree, 0.5)
			menu.show_screen(MainMenu.SCREEN_HOME)
			await ShotUtil.seconds(s.tree, 0.4)
		s.note("first frame of %s: the switch ms %s; to the next frame drawn ms %s" % [screen, _fmt(calls),
				_fmt(frames)])
	# The switch's parts, on each screen shown: its own rebuild (on_shown: the screen's refresh, older than milestone 21)
	# and milestone 21's staged opening (play_opening, then the next frame, where the opening resolves its parts); and a
	# still menu's frame beside them.
	var idle: Array[float] = []
	await RenderingServer.frame_post_draw
	var last := Time.get_ticks_usec()
	for _i in 30:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		idle.append(float(now - last) / 1000.0)
		last = now
	idle.sort()
	s.note("a still menu's frame ms (unlimited): median %.2f, max %.2f" % [idle[idle.size() >> 1], idle[-1]])
	for screen: StringName in TUNE2_SCREENS:
		menu.show_screen(screen)
		await ShotUtil.seconds(s.tree, 0.5)
		var node := menu.screen_node(screen)
		var shown: Array[float] = []
		var opened: Array[float] = []
		var resolved: Array[float] = []
		for _i in TUNE2_FIRST_FRAMES:
			UiOpening.finish_all()
			await RenderingServer.frame_post_draw
			var t0 := Time.get_ticks_usec()
			node.on_shown({})
			var t1 := Time.get_ticks_usec()
			node.play_opening()
			var t2 := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var t3 := Time.get_ticks_usec()
			shown.append(float(t1 - t0) / 1000.0)
			opened.append(float(t2 - t1) / 1000.0)
			resolved.append(float(t3 - t2) / 1000.0)
			await ShotUtil.seconds(s.tree, 0.4)
		# The same rebuild without an opening: its next frame is the rebuilt layout's own cost.
		var plain: Array[float] = []
		for _i in TUNE2_FIRST_FRAMES:
			await RenderingServer.frame_post_draw
			node.on_shown({})
			var t4 := Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			plain.append(float(Time.get_ticks_usec() - t4) / 1000.0)
			await ShotUtil.seconds(s.tree, 0.4)
		s.note(("parts of %s: its rebuild (on_shown) ms %s; play_opening ms %s; the next frame drawn ms %s; without "
				+ "an opening, the next frame ms %s") % [screen, _fmt(shown), _fmt(opened), _fmt(resolved), _fmt(plain)])
		menu.show_screen(MainMenu.SCREEN_HOME)
		await ShotUtil.seconds(s.tree, 0.4)
	# The springs' driver through real staged openings (the busiest UI springs: every part on its SNAP).
	UiSpring.driven = false
	var spring_times: Array[float] = []
	var live := {"most": 0}
	var stepper := func() -> void:
		var t0 := Time.get_ticks_usec()
		var n := UiSpring.live_count()
		UiSpring.advance_all(s.tree.root.get_process_delta_time())
		if n > 0:
			spring_times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			live["most"] = maxi(int(live["most"]), n)
	s.tree.process_frame.connect(stepper)
	for screen: StringName in [MainMenu.SCREEN_GUILD, MainMenu.SCREEN_HOME, MainMenu.SCREEN_MARKET,
			MainMenu.SCREEN_HOME, MainMenu.SCREEN_LIBRARY, MainMenu.SCREEN_HOME, MainMenu.SCREEN_ABYSS]:
		menu.show_screen(screen)
		await ShotUtil.seconds(s.tree, 0.6)
	s.tree.process_frame.disconnect(stepper)
	UiSpring.driven = true
	spring_times.sort()
	var count := spring_times.size()
	if count > 0:
		s.note("springs in the staged openings: up to %d live; the driver ms median %.3f, p95 %.3f, max %.3f (%d frames)"
				% [int(live["most"]), spring_times[count >> 1], spring_times[mini(count - 1, int(count * 0.95))],
				spring_times[count - 1], count])
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	UiMotion.motion_held = true
	if logging:
		Audio.voice_started.connect(_on_voice)
	return _tune_end(s, "")


func s_perf_menus(s: ShotSession) -> String:
	_tune2_settings(s)
	var error := _tune2_fixtures()
	if not error.is_empty():
		return _tune_end(s, error)
	UiMotion.motion_held = false
	var menu := await _open_menu_now(s)
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	# Unlimited frames (no vsync wait in what is timed); no per-frame print runs (no sampler, no voice log).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await ShotUtil.seconds(s.tree, 0.6)
	s.note("perf_menus window %s factor %d" % [s.tree.root.size, s.factor])
	# The first show of each screen in a fresh menu (the launch's first visit).
	for screen: StringName in TUNE2_SCREENS:
		var parts := await _perf_switch(menu, screen)
		s.note("first show of %s: the switch ms %.1f; its on_shown ms %.1f; the opening ms %.1f; to the next frame "
				% [screen, parts[0], parts[1], parts[2]] + "drawn ms %.1f" % parts[3])
		menu.show_screen(MainMenu.SCREEN_HOME)
		await ShotUtil.seconds(s.tree, 0.4)
	# Once more each, unrecorded: a first visit of the day writes the save (the Market's and the Colosseum's dates),
	# which every screen built before it must show.
	for screen: StringName in TUNE2_SCREENS:
		menu.show_screen(screen)
		await ShotUtil.seconds(s.tree, 0.3)
		menu.show_screen(MainMenu.SCREEN_HOME)
		await ShotUtil.seconds(s.tree, 0.3)
	# Shown again with nothing changed, then after a change to the save before each switch (the gold, one up and one
	# down in turn, through SaveManager as the developer save editor writes it).
	for changed: bool in [false, true]:
		for screen: StringName in TUNE2_SCREENS:
			var times: Array = [[] as Array[float], [] as Array[float], [] as Array[float], [] as Array[float]]
			for i: int in PERF_MENUS_SWITCHES:
				if changed:
					var profile := SaveManager.get_profile(menu.selected_profile_name())
					if profile != null:
						profile.gold += 1 if i % 2 == 0 else -1
						SaveManager.replace_profile(profile.name, profile)
				var parts := await _perf_switch(menu, screen)
				for k: int in parts.size():
					(times[k] as Array[float]).append(parts[k])
				await ShotUtil.seconds(s.tree, 0.4)
				menu.show_screen(MainMenu.SCREEN_HOME)
				await ShotUtil.seconds(s.tree, 0.3)
			s.note(("%s %s: the switch ms %s; its on_shown ms %s; the opening ms %s; to the next frame drawn ms %s")
					% ["changed" if changed else "unchanged", screen, _fmt(times[0]), _fmt(times[1]), _fmt(times[2]),
					_fmt(times[3])])
	# Back from a run: App opens a new menu scene, whose screens build their rows on their first show (the session's
	# caches of content stay warm).
	menu.queue_free()
	await ShotUtil.frames(s.tree, 2)
	menu = await _open_menu_now(s)
	await ShotUtil.seconds(s.tree, 0.6)
	for screen: StringName in TUNE2_SCREENS:
		var parts := await _perf_switch(menu, screen)
		s.note("first show in a new menu (after a run) of %s: the switch ms %.1f; its on_shown ms %.1f; the opening "
				% [screen, parts[0], parts[1]] + "ms %.1f; to the next frame drawn ms %.1f" % [parts[2], parts[3]])
		menu.show_screen(MainMenu.SCREEN_HOME)
		await ShotUtil.seconds(s.tree, 0.4)
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	return _tune_end(s, "")


# perf_menus' one switch to [param screen] after a drawn frame: [the switch call, the screen's on_shown, its staged
# opening's start, the time to the next frame drawn], in ms.
static func _perf_switch(menu: MainMenu, screen: StringName) -> Array[float]:
	await RenderingServer.frame_post_draw
	var before := Time.get_ticks_usec()
	menu.show_screen(screen)
	var switch_ms := float(Time.get_ticks_usec() - before) / 1000.0
	var shown_ms := float(menu.last_shown_usec) / 1000.0
	var opening_ms := float(menu.last_opening_usec) / 1000.0
	await RenderingServer.frame_post_draw
	var frame_ms := float(Time.get_ticks_usec() - before) / 1000.0
	return [switch_ms, shown_ms, opening_ms, frame_ms]


# fix/library-first-show: the Library's first show at launch (the session's caches cold), in new menu scenes (as after
# a run, the caches warm), shown again unchanged and after a change, and the Items book's first build (a tab switch).
# Each switch line: the switch call, on_shown, the opening's start, the time to the next frame drawn (from before the
# call) and the longest of the PERF_LIBRARY_AFTER frames after that one, in ms; each new menu also its load (the scene
# instantiated and added) and its frames at home before the switch (the warm-up's share), and the same in new menus
# with the warm-up off (MainMenu.warm_up_enabled: the rows built at once on the show). Nothing prints while timed.
func s_perf_library(s: ShotSession) -> String:
	_tune2_settings(s)
	var error := _tune2_fixtures()
	if not error.is_empty():
		return _tune_end(s, error)
	UiMotion.motion_held = false
	var logging := Audio.voice_started.is_connected(_on_voice)
	if logging:
		Audio.voice_started.disconnect(_on_voice)
	var old_vsync := DisplayServer.window_get_vsync_mode()
	var old_max := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var opened := await _perf_open_menu(s, true)
	var menu: MainMenu = opened[0]
	s.note("perf_library window %s factor %d" % [s.tree.root.size, s.factor])
	var library := menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen
	var parts := await _perf_library_switch(menu, MainMenu.SCREEN_LIBRARY)
	s.note("launch: %s (%d tiles); the menu's load ms %.1f; at home, frames ms median %.1f, longest %.1f"
			% [_perf_parts(parts), library.tile_count(), opened[1], _median(opened[2]), _longest(opened[2])])
	await ShotUtil.seconds(s.tree, 0.4)
	# A book's first build: the Items book (its grid built on the switch).
	await RenderingServer.frame_post_draw
	var before := Time.get_ticks_usec()
	library.show_tab(LibraryScreen.TAB_ITEMS)
	var tab_ms := float(Time.get_ticks_usec() - before) / 1000.0
	await RenderingServer.frame_post_draw
	var tab_frame := float(Time.get_ticks_usec() - before) / 1000.0
	var tab_after := await _perf_longest_frame()
	s.note("the Items book's first build: the call ms %.1f; to the next frame drawn ms %.1f; the longest after ms %.1f "
			% [tab_ms, tab_frame, tab_after] + "(%d tiles)" % library.tile_count())
	library.show_tab(LibraryScreen.TAB_BEASTS)
	menu.show_screen(MainMenu.SCREEN_HOME)
	await ShotUtil.seconds(s.tree, 0.4)
	for changed: bool in [false, true]:
		var times: Array = [[] as Array[float], [] as Array[float], [] as Array[float], [] as Array[float],
				[] as Array[float]]
		for i: int in PERF_MENUS_SWITCHES:
			if changed:
				var profile := SaveManager.get_profile(menu.selected_profile_name())
				if profile != null:
					profile.gold += 1 if i % 2 == 0 else -1
					SaveManager.replace_profile(profile.name, profile)
			parts = await _perf_library_switch(menu, MainMenu.SCREEN_LIBRARY)
			for k: int in parts.size():
				(times[k] as Array[float]).append(parts[k])
			await ShotUtil.seconds(s.tree, 0.4)
			menu.show_screen(MainMenu.SCREEN_HOME)
			await ShotUtil.seconds(s.tree, 0.3)
		s.note("%s: the switch ms %s; on_shown ms %s; the opening ms %s; to the next frame drawn ms %s; the longest after "
				% ["changed" if changed else "unchanged", _fmt(times[0]), _fmt(times[1]), _fmt(times[2]), _fmt(times[3])]
				+ "ms %s" % _fmt(times[4]))
	# Back from a run: a new menu scene each time, the session's caches warm; then the same with the warm-up off.
	for warm: bool in [true, false]:
		var fresh: Array = [[] as Array[float], [] as Array[float], [] as Array[float], [] as Array[float],
				[] as Array[float]]
		var loads: Array[float] = []
		var medians: Array[float] = []
		var longest: Array[float] = []
		for i: int in PERF_LIBRARY_MENUS:
			menu.queue_free()
			await ShotUtil.frames(s.tree, 2)
			opened = await _perf_open_menu(s, warm)
			menu = opened[0]
			loads.append(opened[1])
			medians.append(_median(opened[2]))
			longest.append(_longest(opened[2]))
			parts = await _perf_library_switch(menu, MainMenu.SCREEN_LIBRARY)
			for k: int in parts.size():
				(fresh[k] as Array[float]).append(parts[k])
			await ShotUtil.seconds(s.tree, 0.4)
			menu.show_screen(MainMenu.SCREEN_HOME)
			await ShotUtil.seconds(s.tree, 0.3)
		s.note(("new menu%s: the switch ms %s; on_shown ms %s; the opening ms %s; to the next frame drawn ms %s; the "
				+ "longest after ms %s; the menu's load ms %s; at home, frames ms median %s, longest %s")
				% ["" if warm else " (warm-up off)", _fmt(fresh[0]), _fmt(fresh[1]), _fmt(fresh[2]), _fmt(fresh[3]),
				_fmt(fresh[4]), _fmt(loads), _fmt(medians), _fmt(longest)])
	DisplayServer.window_set_vsync_mode(old_vsync)
	Engine.max_fps = old_max
	if logging:
		Audio.voice_started.connect(_on_voice)
	return _tune_end(s, "")


# perf_library's new menu (as _open_menu_now): [the menu, its load in ms (instantiated and added), the frames drawn at
# home over PERF_LIBRARY_HOME seconds, in ms, but its PERF_LIBRARY_SKIP first ones]; [param warm]:
# MainMenu.warm_up_enabled (set when the menu has it, so the state also runs on a build without the warm-up).
func _perf_open_menu(s: ShotSession, warm: bool) -> Array:
	var packed := load(ShotSession.MENU_PATH) as PackedScene
	var started := Time.get_ticks_usec()
	var menu := packed.instantiate() as MainMenu
	s.clock = ShotClock.new()
	menu.clock = s.clock
	menu.run_starter = func(selection: RunSelection) -> void: s.started.append(selection)
	menu.quit_handler = func() -> void: pass
	menu.folder_opener = func(_folder: String) -> void: pass
	s.stage.add_child(menu)
	var load_ms := float(Time.get_ticks_usec() - started) / 1000.0
	if &"warm_up_enabled" in menu:
		menu.set(&"warm_up_enabled", warm)
	var frames: Array[float] = []
	var last := Time.get_ticks_usec()
	var deadline := last + int(PERF_LIBRARY_HOME * 1000000.0)
	var count := 0
	while last < deadline:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		count += 1
		# The menu's own first frames (its first layout and drawing, before any warm-up) are left out.
		if count > PERF_LIBRARY_SKIP:
			frames.append(float(now - last) / 1000.0)
		last = now
	return [menu, load_ms, frames]


static func _median(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var sorted: Array[float] = values.duplicate()
	sorted.sort()
	return sorted[sorted.size() >> 1]


static func _longest(values: Array[float]) -> float:
	var out := 0.0
	for value: float in values:
		out = maxf(out, value)
	return out


# perf_library's one switch: _perf_switch's four parts and the longest of the PERF_LIBRARY_AFTER frames after.
static func _perf_library_switch(menu: MainMenu, screen: StringName) -> Array[float]:
	var parts := await _perf_switch(menu, screen)
	parts.append(await _perf_longest_frame())
	return parts


# The longest of the next PERF_LIBRARY_AFTER frames drawn, in ms.
static func _perf_longest_frame() -> float:
	var longest := 0.0
	var last := Time.get_ticks_usec()
	for _i in PERF_LIBRARY_AFTER:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		longest = maxf(longest, float(now - last) / 1000.0)
		last = now
	return longest


static func _perf_parts(parts: Array[float]) -> String:
	return ("the switch ms %.1f; on_shown ms %.1f; the opening ms %.1f; to the next frame drawn ms %.1f; the longest "
			% [parts[0], parts[1], parts[2], parts[3]]) + "after ms %.1f" % parts[4]


# fix/library-first-show: the Library's first show in a new menu: its staged opening (<state>_strip.png, the first
# frames whole), each book settled (<state>_<book>.png, the whole canvas, to compare with an earlier build), the tiles'
# hovers as the engine gives them (the hover style, the lift, the shiver, the knock; <state>_hover.png, ×4) and a click
# on a tile (it chooses its page).
func s_library_first(s: ShotSession) -> String:
	_tune2_settings(s)
	var error := _tune2_fixtures()
	if not error.is_empty():
		return error
	UiMotion.motion_held = true
	var menu := await _menu_at_home(s)
	var problem := await _record_opening(s, func() -> void: menu.show_screen(MainMenu.SCREEN_LIBRARY))
	if not problem.is_empty():
		return problem
	var library := menu.screen_node(MainMenu.SCREEN_LIBRARY) as LibraryScreen
	await ShotUtil.seconds(s.tree, 0.5)
	UiOpening.finish_all()
	for tab: StringName in [LibraryScreen.TAB_BEASTS, LibraryScreen.TAB_ITEMS, LibraryScreen.TAB_PROPS,
			LibraryScreen.TAB_FEATS]:
		if tab != library.current_tab():
			library.show_tab(tab)
		await ShotUtil.seconds(s.tree, 0.5)
		UiOpening.finish_all()
		await ShotUtil.frames(s.tree, 2)
		problem = _save_grid(s, await _record_region(s, 1, 1, _canvas(s)), 1, String(tab))
		if not problem.is_empty():
			return problem
	library.show_tab(LibraryScreen.TAB_BEASTS)
	await ShotUtil.seconds(s.tree, 0.5)
	UiOpening.finish_all()
	await ShotUtil.frames(s.tree, 2)
	var pages := DB.config.library.bestiary()
	var goblin := pages.find(DB.get_def(&"enemy.goblin") as EntityTemplate)
	var bat := pages.find(DB.get_def(&"enemy.bat") as EntityTemplate)
	var locked := -1
	for i: int in library.tile_count():
		if library.tile_state(i) == LibraryScreen.STATE_LOCKED and locked < 0:
			locked = i
	var hovers: Array[Image] = []
	for index: int in [goblin, bat, locked]:
		var tile := library.tile_at(index)
		var area := _around(tile, 4)
		tile.notification(Control.NOTIFICATION_MOUSE_ENTER)
		hovers.append_array(await _record_region(s, 12, 1, area))
		tile.notification(Control.NOTIFICATION_MOUSE_EXIT)
		hovers.append_array(await _record_region(s, 4, 1, area))
	problem = _save_zoomed(s, hovers, 16, "hover", 4)
	if not problem.is_empty():
		return problem
	await ShotUtil.click(s.tree, ShotUtil.centre_of(library.tile_at(goblin)))
	await ShotUtil.seconds(s.tree, 0.5)
	if library.selected_index() != goblin:
		return "a click on the Goblin's tile chose page %d, not %d" % [library.selected_index(), goblin]
	return _save_grid(s, await _record_region(s, 1, 1, _canvas(s)), 1, "clicked")


# --- Step 7: helpers -------------------------------------------------------------------------------------------------


# The player's defaults for milestone 21 too (Blood Full, Interface motion Full, no Reduce flashing), a long tooltip
# delay (no tooltip covers the scenes), and TuneStates' (sound, shake, particles, light, hit pause, the frame clock).
func _tune2_settings(s: ShotSession) -> void:
	_tune_settings(s)
	s.set_setting(Settings.BLOOD, Settings.BLOOD_FULL)
	s.set_setting(Settings.MOTION, Settings.MOTION_FULL)
	s.set_setting(Settings.REDUCE_FLASHING, false)
	s.set_setting(Settings.TOOLTIP_DELAY, 5.0)
	_arena_clock_set = _clock_set


# The daily at [param speed] with every default, TuneStates' world and milestone 21's sampler and seeds.
func _tune2_start(s: ShotSession, speed: float) -> ShotDungeon:
	_tune2_settings(s)
	var d := await _tune_start(s, speed, false)
	if d == null:
		return null
	_juice_world(s, d)
	await d.set_hp(d.hero(), d.hero().stats.hp.maximum())
	return d


# Milestone 21's seeds and sampler on [param d]'s world.
func _juice_world(s: ShotSession, d: ShotDungeon) -> void:
	d.ctx.world.blood_bursts().set_seed(TUNE2_SEED)
	d.ctx.world.loot_bursts().set_seed(TUNE2_SEED)
	_tune2_logs(s, d.ctx.world)


# The voice log and milestone 21's sampler (on [param world], or none in the menus); in the menus also TuneStates'
# Sampler for the voices and the buses' peaks.
func _tune2_logs(s: ShotSession, world: DungeonView) -> void:
	if not Audio.voice_started.is_connected(_on_voice):
		Audio.voice_started.connect(_on_voice)
	if world == null and (_sampler == null or not is_instance_valid(_sampler)):
		UiMotion.motion_held = false
		_sampler = Sampler.new()
		_sampler.label = String(s.state_id)
		s.stage.add_child(_sampler)
	for child: Node in s.stage.get_children():
		if child is JuiceSampler:
			(child as JuiceSampler).world = world
			return
	var juice := JuiceSampler.new()
	juice.world = world
	s.stage.add_child(juice)


# Every fixture the menus need at once (they add to the same hero): the guild with its pets, the Market's loot, the
# Abyss's record, the graveyard's stones, the Library's pages.
func _tune2_fixtures() -> String:
	var guild: Object = GuildStates.new()
	var error: String = guild.call(&"_install_pets")
	if error.is_empty():
		error = guild.call(&"_install_guild")
	if error.is_empty():
		error = MarketStates.new()._install_loot()
	if error.is_empty():
		error = AbyssStates.new()._install(false)
	if error.is_empty():
		error = GraveyardStates.new()._install()
	if error.is_empty():
		error = LibraryStates.new()._install()
	return error


# The tab switch of [param screen] (shown now) that tune2_menus plays, by its own key or call; whether one was played.
func _tune2_tab(s: ShotSession, menu: MainMenu, screen: StringName) -> bool:
	var node := menu.screen_node(screen)
	if node is GuildScreen:
		_mark(s, "menus: the Guild's Applicants tab")
		(node as GuildScreen).show_tab(GuildScreen.TAB_APPLICANTS)
		return true
	if node is MarketScreen:
		_mark(s, "menus: the Market's Smith tab")
		(node as MarketScreen).show_tab(MarketScreen.TAB_SMITH)
		return true
	if node is LibraryScreen:
		_mark(s, "menus: the Library's Items book")
		(node as LibraryScreen).show_tab(LibraryScreen.TAB_ITEMS)
		return true
	if node is SettingsScreen:
		_mark(s, "menus: the Settings' Interface tab")
		(node as SettingsScreen).show_tab(SettingsScreen.TAB_INTERFACE)
		return true
	return false


# Party select's start as App plays it (App._change_scene without the change itself): the hold asked for in this same
# frame (App.await_hold), the wipe out of the middle, the void a moment, the wipe back.
func _tune2_wipe(s: ShotSession) -> void:
	var held := await App.await_hold()
	_mark(s, "party: the wipe starts (it waited: %s)" % held)
	await App._fade_to(1.0, App.FADE_OUT_SECONDS)
	_mark(s, "party: the screen is void")
	await ShotUtil.frames(s.tree, 30)
	await App._fade_to(0.0, App.FADE_IN_SECONDS)


# Waits until [param condition] holds, at most [param seconds] of game time (frames: under Movie Maker the engine runs
# slower or faster than real time); returns whether it held.
static func _until_frames(s: ShotSession, condition: Callable, seconds: float) -> bool:
	for _i in roundi(seconds * _fps()):
		if bool(condition.call()):
			return true
		await s.tree.process_frame
	return bool(condition.call())


# A recording plan for _strike_down that records nothing.
func _no_frames(_blow: int, _killing: bool) -> Array:
	return []


# A cell for the hero with a free cell beside it whose far side is a wall (a blow from the hero points at the wall),
# near the hero and in view, with room round the hero for more foes: [hero's cell, the foe's cell], or [].
func _wall_spot(d: ShotDungeon) -> Array[Vector2i]:
	var dfloor := d.run.current_floor
	var origin := d.hero().cell
	var best: Array[Vector2i] = []
	var best_distance := 1 << 30
	for y in range(origin.y - 7, origin.y + 8):
		for x in range(origin.x - 9, origin.x + 10):
			var foe := Vector2i(x, y)
			if not dfloor.in_bounds(foe) or not dfloor.is_visible(foe) or not dfloor.is_free(foe):
				continue
			# A wall up the screen first: its splash shows on the wall's face.
			for side: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				var wall := foe + side
				var stand := foe - side
				if not dfloor.in_bounds(wall) or dfloor.is_walkable(wall) or not dfloor.in_bounds(stand):
					continue
				if not dfloor.is_free(stand) or _free_ring(d, stand) < 6:
					continue
				var distance := Dir8.chebyshev(stand, origin) + (0 if side.y < 0 else 4)
				if distance < best_distance:
					best_distance = distance
					best = [stand, foe]
	return best


# A Goblin made a champion at [param cell] (setup outside the rules: the core's champion record, as a champion room's
# door would give it; its hoard an Epic ring and 40 gold), its champion glow on; null when it could not spawn.
func _champion_at(d: ShotDungeon, cell: Vector2i) -> Entity:
	var champion := await d.spawn(GOBLIN, cell)
	if champion == null:
		return null
	var room := ChampionRoom.new()
	room.floor_index = d.run.floor_index
	room.interior = Rect2i(cell - Vector2i(2, 2), Vector2i(5, 5))
	room.template = champion.template
	room.hoard = ItemStack.new(DB.item(LOOT_ITEMS[3]), 1)
	room.gold = 40
	room.opened = true
	room.champion_id = champion.id
	champion.champion = room
	var view := d.ctx.world.view_of(champion.id)
	if view != null:
		view.is_champion = true
	await d.flush()
	return champion


# The hero's real blow at [param foe] beside it, its crit made sure for that blow (a Crit modifier as setup).
func _sure_crit_blow(s: ShotSession, d: ShotDungeon, hero: Entity, foe: Entity) -> void:
	var action := d.move_action_toward(foe.cell)
	if action == &"":
		return
	var crit := _crit_modifier(hero)
	await ShotUtil.press_action(s.tree, action)
	_drop_modifier(hero, crit)
	await d.wait_idle()


# A +100 % Crit modifier on [param e] (every crit it can deal is sure), or null without the Crit stat.
func _crit_modifier(e: Entity) -> StatModifier:
	if DB.config == null or DB.config.stat_crit == null or e.stats == null:
		return null
	var stat := e.stats.stat(DB.config.stat_crit)
	if stat == null:
		return null
	var modifier := StatModifier.new(1.0)
	stat.add_modifier(modifier)
	return modifier


func _drop_modifier(e: Entity, modifier: StatModifier) -> void:
	if modifier == null or DB.config == null or DB.config.stat_crit == null or e.stats == null:
		return
	var stat := e.stats.stat(DB.config.stat_crit)
	if stat != null:
		stat.remove_modifier(modifier)


# Whether the hero sees any cell of [param room] now.
static func _sees_any(d: ShotDungeon, room: Rect2i) -> bool:
	var dfloor := d.run.current_floor
	for y in range(room.position.y, room.end.y):
		for x in range(room.position.x, room.end.x):
			if dfloor.is_visible(Vector2i(x, y)):
				return true
	return false


# The nearest room of the floor the hero cannot see now with room for the piles: its free cells (every other one),
# the path of walkable cells from the hero to its middle and where the path enters it:
# {"room": rect, "piles": cells, "path": cells, "entry": index}, or {} when no room fits.
func _unseen_room(d: ShotDungeon) -> Dictionary:
	var dfloor := d.run.current_floor
	var origin := d.hero().cell
	# A breadth-first walk from the hero over walkable cells (doors included).
	var came: Dictionary = {origin: origin}
	var queue: Array[Vector2i] = [origin]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		for side: Vector2i in Dir8.ALL8:
			var n := c + side
			if came.has(n) or not dfloor.in_bounds(n) or not dfloor.is_walkable(n):
				continue
			if side.x != 0 and side.y != 0 and not dfloor.corner_ok(c, n):
				continue
			came[n] = c
			queue.append(n)
	var best: Dictionary = {}
	var best_length := 1 << 30
	for room: Rect2i in dfloor.rooms:
		if room.has_point(origin) or room.get_area() < 20:
			continue
		var cells: Array[Vector2i] = []
		var any_seen := false
		for y in range(room.position.y + 1, room.end.y - 1):
			for x in range(room.position.x + 1, room.end.x - 1):
				var c := Vector2i(x, y)
				if dfloor.is_visible(c):
					any_seen = true
				if dfloor.is_walkable(c) and dfloor.occupancy.at(c).is_empty() and (x + y) % 2 == 0:
					cells.append(c)
		var centre := RawMap.room_center(room)
		if any_seen or cells.size() < TUNE2_PILES.size() or not came.has(centre):
			continue
		var path: Array[Vector2i] = []
		var at := centre
		while at != origin:
			path.push_front(at)
			at = came[at]
		if path.size() < 6 or path.size() >= best_length:
			continue
		var entry := -1
		for i in path.size():
			if room.has_point(path[i]):
				entry = i
				break
		if entry < 4:
			continue
		best_length = path.size()
		best = {"room": room, "piles": cells, "path": path, "entry": entry}
	return best


# The flare counts of [param piles] (LootAura's own).
func _flares(aura: LootAura, piles: Array[Entity]) -> Array[int]:
	var out: Array[int] = []
	for pile: Entity in piles:
		out.append(aura.flare_count(pile.id))
	return out


# One pass of tune2_extremes at the settings set: two Goblins struck down, a real crit kill, a Legendary dropped in
# view, the Character window and the map opened; what milestone 21 left on the screen.
func _extreme_pass(s: ShotSession, d: ShotDungeon) -> String:
	var hero := d.hero()
	await d.set_hp(hero, hero.stats.hp.maximum())
	for c: Vector2i in d.free_cells(1, 1).slice(0, 2):
		var goblin := await d.spawn(GOBLIN, c)
		if goblin != null:
			await _strike_down(s, d, goblin, _no_frames, 2.0)
	var cells := d.free_cells(1, 1)
	if not cells.is_empty():
		var goblin := await d.spawn(GOBLIN, cells[0])
		if goblin != null:
			await _sure_crit_blow(s, d, hero, goblin)
	cells = d.free_cells(2, 3)
	var pile_id := -1
	if not cells.is_empty():
		var stacks: Array[ItemStack] = [ItemStack.new(DB.item(LOOT_ITEMS[4]), 1)]
		var pile := ItemPiles.drop(d.run, cells[0], stacks)
		d.run.update_fov()
		var batch := d.run.recorder.take_batch()
		batch.floor_index = d.run.floor_index
		d.ctx.replay.play(batch)
		pile_id = pile.id if pile != null else -1
	await _wait(s, 0.8)
	var world := d.ctx.world
	var springs_in_world := UiSpring.live_count()
	await ShotUtil.press_action(s.tree, &"toggle_character")
	await _wait(s, 0.6)
	await ShotUtil.press_action(s.tree, &"toggle_character")
	await _wait(s, 0.4)
	await ShotUtil.press_action(s.tree, &"toggle_map")
	await _wait(s, 0.6)
	await ShotUtil.press_action(s.tree, &"toggle_map")
	await _wait(s, 1.5)
	var loot_lights := 0
	for entry: Dictionary in world.light().lights():
		if entry.get("kind", &"") == WorldLight.KIND_LOOT:
			loot_lights += 1
	return ("dots %d, splattered cells %d, droplets %d, pools spreading %d; the Legendary's flares %d, half size %s, "
			% [world.blood().dot_count(), world.blood().cells().size(), world.blood_bursts().world_count(),
			world.blood().spreading_count(), world.loot_aura().flare_count(pile_id) if pile_id >= 0 else -1,
			world.loot_aura().half_size(pile_id) if pile_id >= 0 else Vector2i.ZERO]
			+ "motes %d, loot lights %d; springs live after the fight %d, now %d" % [world.loot_bursts().world_count(),
			loot_lights, springs_in_world, UiSpring.live_count()])


# Milestone 21's residues after TuneStates' own line: droplets in the air, pools spreading, loot motes, live springs.
func _residue(d: ShotDungeon, label: String, frames: int) -> void:
	await super(d, label, frames)
	if d.ctx == null or not is_instance_valid(d.ctx.world):
		return
	var world := d.ctx.world
	var left := PackedStringArray()
	if world.blood_bursts().world_count() > 0:
		left.append("%d droplets" % world.blood_bursts().world_count())
	if world.blood().spreading_count() > 0:
		left.append("%d pools spreading" % world.blood().spreading_count())
	if world.loot_bursts().world_count() > 0:
		left.append("%d motes" % world.loot_bursts().world_count())
	if UiSpring.live_count() > 0:
		left.append("%d springs live" % UiSpring.live_count())
	print("TUNE residue2 %s: %s" % [label, "none" if left.is_empty() else ", ".join(left)])


# perf_juice2's busy run (TUNE2_PERF_SECONDS): perf_tune's load (three bursts a frame, a coin flight every half second,
# fifteen fire flashes and trauma every half second, the vignette, the music and the ambience) plus a crit's blood
# every tenth frame (35 droplets landing as dots over the full budget) and four Goblins' recoils every sixth (springs).
# The frames' times, the springs' driver and the most particles, droplets, lights and springs seen.
func _perf2_busy(d: ShotDungeon, world: DungeonView, hero: Entity, goblins: Array[Entity], cells: Array[Vector2i],
		rng: RandomNumberGenerator) -> String:
	var bursts := world.bursts()
	var ids: Array[StringName] = [&"death_big", &"embers", &"blood", &"sparks", &"frost", &"bubbles", &"motes_holy",
		&"death_flesh", &"level_up_ring", &"confetti"]
	bursts.clear()
	UiSpring.driven = false
	var spring_times: Array[float] = []
	var stepper := func() -> void:
		var t0 := Time.get_ticks_usec()
		UiSpring.advance_all(d.tree.root.get_process_delta_time())
		spring_times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	d.tree.process_frame.connect(stepper)
	await RenderingServer.frame_post_draw
	var started := Time.get_ticks_usec()
	var last := started
	var times: Array[float] = []
	var peak := 0
	var droplets := 0
	var lights := 0
	var springs := 0
	var turn := 0
	var frame := 0
	while float(Time.get_ticks_usec() - started) / 1000000.0 < TUNE2_PERF_SECONDS:
		for _i in 3:
			var at := DungeonView.cell_center(hero.cell + Vector2i(turn % 9 - 4, floori(turn / 9.0) % 7 - 3))
			bursts.emit(ids[turn % ids.size()], at, Vector2.from_angle(turn * 0.7))
			turn += 1
		if turn % 90 == 0:
			bursts.fly(&"coins", DungeonView.cell_center(hero.cell), d.ctx.hud.fly_target(ReplayBursts.FLY_GOLD),
					func() -> void: pass, 12)
		if turn % 30 == 0:
			world.camera().add_trauma(0.5, Vector2.RIGHT)
			for dy: int in [-3, 0, 3]:
				for dx: int in [-6, -3, 0, 3, 6]:
					world.flash_light(hero.cell + Vector2i(dx, dy), FIRE, 2.0, 0.25)
		if frame % 10 == 0:
			var c := cells[rng.randi_range(0, cells.size() - 1)]
			world.blood_bursts().emit(&"blood", DungeonView.cell_center(c), Vector2.from_angle(rng.randf() * TAU),
					Color.WHITE, ReplayBursts.AMOUNT_MOST, ReplayBursts.SPEED_MOST)
		if frame % 6 == 0:
			for k in mini(4, goblins.size()):
				var view := world.view_of(goblins[(floori(frame / 6.0) + k) % goblins.size()].id)
				if view != null:
					view.recoil(view.position - Vector2.from_angle(frame * 0.3 + k) * 32.0, k % 2 == 0)
		frame += 1
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append(float(now - last) / 1000.0)
		last = now
		peak = maxi(peak, bursts.live_count())
		droplets = maxi(droplets, world.blood_bursts().world_count())
		lights = maxi(lights, world.light().lights().size())
		springs = maxi(springs, UiSpring.live_count())
	d.tree.process_frame.disconnect(stepper)
	UiSpring.driven = true
	bursts.clear()
	spring_times.sort()
	var n := spring_times.size()
	var spring_text := "springs: up to %d live, the driver ms median %.3f, p95 %.3f, max %.3f" % [springs,
			spring_times[n >> 1] if n > 0 else 0.0, spring_times[mini(n - 1, int(n * 0.95))] if n > 0 else 0.0,
			spring_times[n - 1] if n > 0 else 0.0]
	return _times_text(times, "peak %d particles, %d droplets, up to %d lights; %s" % [peak, droplets, lights,
			spring_text])
