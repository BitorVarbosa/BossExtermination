## §14 World Map & Exploration

The island starts hidden. Every cell the hero sees stays explored for the rest of the run, every static thing seen is remembered with its last known state, and creatures show only while in view. The World Map (M) is a pannable, zoomable, WoW-style map with filters, tooltips and click-to-travel; everything that helps against the current boss pulses in the boss's colour under "The Hunt". The sidebar minimap shows a local 28 × 28-cell window.

### 14.1 Exploration memory

| What | Remembered | Updated |
|---|---|---|
| Explored cells | forever: `explored` = `explored` OR `visible` each round (§4.9); nothing ever re-fogs a cell | at the end of every round, inside the FOV box; Scroll of Magic Mapping (§14.7) |
| Terrain | static after generation, so the maps draw the true terrain of every explored cell | — |
| The island's silhouette | land vs sea, **known from turn 0** (no terrain, no content): the hunters know the island's shape | — |
| Region names | from the first entry; the boss's exclusive region also at Lair Intel 1, which the first step into that region or onto a boss-biome patch, or the first sight of a boss structure, guarantees (§12.4, §14.5) | — |
| Static things: POIs, chests, guarded shrines, item piles, boss structures, Radiant Tendrils, the lair | once **seen** (on a visible cell) or **mapped** (§14.7), at the last known state. **From Lair Intel 2, every living director tendril** (The Gleaming One), seen or not (§12.4) | the hero's own acts update at once (chest opened, fountain drunk, quest accepted, structure destroyed); announced world events update at once (a scorched fountain, an Intel gain, a trader restock); from Intel 2, director tendrils update at once as they are placed and cut; anything else when seen again |
| Creatures, the boss included | never | live while on a visible cell (§14.8) |

The maps are UI: the corruption tint of the world layer never reaches them.

### 14.2 The World Map window (M)

#### Layout and look

- A modal over the **map area only**: the sidebar (corruption bar, boss tracker, vitals) stays visible. DD window frame inset 8 px; title bar "WORLD MAP · M" with the zoom step; the **map viewport** on the left, the **legend column** (148 px, DD `LEGEND_WIDTH`) on the right, a footer of key hints. At 960 × 540 the viewport is about 528 × 473 px.
- Opening is free and first skips the replay to its end (§4.1). The map opens centred on the hero at the last zoom step used this run (the first time: Island) and unrolls from the hero's cell (DD Bayer wipe, 0.25 s); the first key, click or wheel tick finishes it; Interface Motion Calm / Off: no unroll. Markers added since the map was last open ping once.

| Cell | Drawn as |
|---|---|
| Unexplored land | the island silhouette: flat `stone_lo` #24202A, coast outlined 1 px in `border` #3A3443 |
| Unexplored sea | `void` #0C0B10 |
| Explored cell | its terrain colour by biome (GROUND, TREE, ROCK, BUSH, WATER, sea; palette in §17) |
| Explored, out of view | 75 % brightness |
| In view this round | 100 % |
| Region borders | 1-px dotted `border_hi` where a discovered region meets another region |

#### Zoom and pan

| Step | Pitch (canvas px per cell) | Standard at 960 × 540 | Expert at 960 × 540 |
|---|---|---|---|
| 1 Island | Fit: the largest whole pitch ≥ 2 at which the whole island fits the viewport | 4 px: the whole island (≈ 380 px) | 3 px: the whole island |
| 2 Region | 2 × Fit | 8 px: 66 × 59 cells | 6 px: 88 × 78 cells |
| 3 Local | 4 × Fit | 16 px: 33 × 29 cells (≈ 3 × the world view) | 12 px: 44 × 39 cells |

- At 1280 × 720 the steps are 6 / 12 / 24 (Standard) and 5 / 10 / 20 (Expert). The terrain image is drawn at whole pitches with nearest filtering, so it stays crisp.
- Icons stay 12 × 12 at every step; circles, outlines and borders scale with the map.
- Pan: no pan at Island (the island fits); at Region and Local the view pans until the island's edge reaches the viewport's centre.

#### Mouse

| Input | Effect |
|---|---|
| Hover | tooltip after the standard delay (a keyboard-selected marker: at once); over a reachable explored cell, a dotted path from the hero with its step count |
| Left click (the press moved < 4 px) | travel: the map closes, the flag is set, the hero walks (§4.5); a marker gets its arrival act (a trader opens its panel for 1 turn, a dialog opens free, a chest opens); a click in unexplored ground travels toward it, to the edge of the known map |
| Shift + left click | the same without the arrival act |
| Left or middle drag (≥ 4 px) | pan |
| Wheel | zoom one step about the pointer |
| Right click | menu: marker "Travel and open/talk/drink · Travel only · Place flag"; cell "Travel here · Place flag"; flag "Travel to the flag · Clear flag" |
| Click a legend row | toggle that category |

#### Keyboard

| Key | Effect |
|---|---|
| Arrows, numpad, Home / PgUp / End / PgDn | move the map cursor 1 cell (Shift: 8 cells); the view pans to keep it ≥ 4 cells inside the viewport |
| Wheel, `+` / `=`, `−` | zoom in / out (about the pointer, or about the cursor for keys) |
| Space | cursor to the hero, view centred |
| Tab / Shift+Tab | next / previous marker among the shown categories, nearest to the hero first |
| H · Q · T · F · C · R | jump to the nearest marker of that category (The Hunt, Quests, Traders, Fountains, Chests & loot, Regions); again: the next nearest |
| Shift + H / Q / T / F / C / R | toggle that category |
| Enter / Shift+Enter | travel to the cursor, with / without the arrival act |
| Delete | clear the flag |
| M, Esc | close |

World keys do not apply inside the map (it is a modal); Help lists these keys under "World Map" (§15).

#### Legend and filters

| Category (key) | Colour | Contains | Count in its row |
|---|---|---|---|
| The Hunt (H) | the boss's colour | §14.4 | markers shown |
| Quests (Q) | `accent` #F2C14E | quest givers, quest sites | givers with ! or ? |
| Traders (T) | `success` #7BD66A | traders, the Hunter's Camp | traders known |
| Fountains (F) | `mana` #4A86E8 | fountains | ready / known |
| Chests & loot (C) | `gold` #FFE27A | chests, big chests, guarded shrines, item piles | unopened known |
| Regions (R) | `title_text` #E9C97E | region names and borders | discovered / total, e.g. 5 / 12 |
| Always shown | — | you, the flag, creatures in view | — |

All categories start on; the choice holds for the run. The **HUNT block** at the top of the column is §14.5.

#### Tooltips (DD presenter, anchored to the icon)

| Hovered | Title · lines |
|---|---|
| Explored cell | "Greywater Woods" (its region) · "Whispering Woods · Lv 5-9 · 14 steps" (or "No known path."); before the region is named (first entry; Intel 1 for the exclusive region, §14.1), the biome is the title: "Whispering Woods" · "Lv 5-9 · 14 steps" |
| Unexplored cell | "Unexplored" (+ the region name when Intel names it) · "Travel toward it: 18 steps to the edge of the known map." |
| Trader | "Trader" · region · "New wares since your last visit." · steps |
| Quest giver | NPC name · "! New quest" / "… Thin the Owlbears 1/3" / "? Ready to turn in" · steps |
| Fountain | "Fountain" · "Ready: restores health and Energy in full." / "Cooling: 42 turns." / "Scorched by Pyraxis: dry for good." |
| Chest, big chest | "Chest" · "Unopened." · steps |
| Intel circle | "Rumored Frost Obelisk" (Pyraxis: "Rumored hoard") · "It lies somewhere inside this circle." |
| Structure | "Frost Obelisk" · "Intact: shields Glacius while it stands." / "Destroyed on turn 520." |
| Radiant Tendril | "Radiant Tendril" · "It turns nearby creatures into Illuminated hunters." · "Seen on turn 431." / "Marked by Lair Intel." |
| Lair | "Glacius's lair" · "Marked by Lair Intel." / "Seen on turn 512." |
| You | "You" · region · "Turn 412" |

Footer: "CLICK: TRAVEL · SHIFT+CLICK: TRAVEL ONLY · RIGHT-CLICK: MORE". Several markers under the pointer are listed in one tooltip, in draw priority.

#### Travel from the map

Rules, stops, the flag and `>`: §4.5. A click in fog sets the flag there and walks to the reachable explored cell closest to it ("You reach the edge of the known map."), then the player explores onward and presses `>` again. Every step is a corruption turn; the hover preview shows the count first.

#### Recall mode (Scroll of Recall)

Reading a Scroll of Recall (§9) opens the World Map titled "RECALL · choose a destination". Only the **Hunter's Camp** and every discovered fountain that is **not scorched** are selectable (cooling ones show their turns left); everything else is dimmed. Tab, arrows or the pointer choose; Enter or a click confirms: the scroll is used (1 turn) and the hero lands on the free cell nearest the chosen place (the camera cuts, §4.11). Esc cancels: no turn, the scroll is kept.

#### Regions and discovery banners

- **First entry** into a region (the hero's cell joins it): DD's floor banner (in 0.20 s, hold 1.20 s, out 0.40 s, letters revealed over 0.3 s) with §10.3's text plus the XP gained: title "Discovered: Greywater Woods", line "Whispering Woods · Ring 2 · Levels 5-9 · +9 XP" (K, the XP unit, at the band low: K(5) = 8, × 1.1 on a Standard hunt = 8.8; §6); log "You discover Greywater Woods. (+9 XP)"; the region's name fades in on both maps.
- **The boss's exclusive region** (§10.3): the banner reads "The Frozen Wastes — Glacius's domain" in the boss's colour, with "Lair Intel 1" as its second line when entering raises Intel (§12.4), else the usual line.
- **Boss-biome patches and structure sightings** (§12.4): the first step onto a patch of the exclusive biome around an outer structure (§10.8), or the first sight of a boss structure, also sets Lair Intel to at least 1. Such a gain shows the Intel toast (§14.5) and no region banner of its own: a patch keeps its surrounding region's name, and that region's first-entry banner plays as usual.
- The starting region (R0 Heartland) counts as discovered at turn 0: no banner, no XP.
- Labels sit at each region's anchor (precomputed at generation, §10) in the theme's micro face (Handjet 600, uppercase, §17.6); the level band (the region's ring band) is in the tooltip and the banner, not on the label.
- Banners queue behind stage and boss banners and never overlap them (§15).

### 14.3 Icons

All map icons are **12 × 12 UI pixel art** at canvas scale (like DD's UI glyphs, scaled by the UI factor), with a 1-px dark outline. Circles and outlines are drawn in cells.

| Icon | Meaning | Appears | States shown | Category |
|---|---|---|---|---|
| Arrow with an accent ring | You | always | points along your last step; the ring breathes every 2 s | always |
| White pennant | The travel flag | set by travel or "Place flag" | — | always |
| Tent and fire | Hunter's Camp | turn 0 | — | Traders |
| Coin scale | Trader | once seen or mapped | a "new wares" dot after each stage restock until you open it | Traders |
| Figure with a glyph | Quest giver | once seen or mapped | **!** gold: quest offered · **…** muted: accepted · **?** gold: ready to turn in · dim figure: done. A clue quest's glyph is in the **boss colour** (Hunt) | Quests |
| Dashed circle, radius 3 | Quest site (SCOUT, SLAY_CHAMPION target) | when the quest is accepted | removed when the quest is done | Quests |
| Water drop | Fountain | once seen or mapped | **ready**: bright blue · **cooling**: grey-blue with a clock pip (turns left in the tooltip) · **scorched**: cracked black-ember, for good | Fountains |
| Chest | Chest (a disguised mimic looks the same) | once seen or mapped | until opened; a revealed mimic removes it | Chests & loot |
| Large chest, brass trim | Big chest | once seen or mapped | until opened | Chests & loot |
| Chest between pillars | Guarded shrine | once seen or mapped | dim once its chest is opened | Chests & loot |
| Small sack | Item pile | once seen | until picked up or seen gone | Chests & loot |
| Boss glyph: grave, obelisk, eye | Boss structure (Cursed Graveyard, Frost Obelisk, Anchor Eye) | once seen or mapped | **intact**: pulsing · **destroyed**: grey rubble cross, still | Hunt |
| "?" in a circle, radius 4 (Pyraxis's hoard circle: radius 10) | Rumored structure (or the Dragon's Hoard) | Lair Intel 2 | removed once that structure (or a hoard chest) is seen, mapped or destroyed | Hunt |
| Gate with a crowned skull | Boss lair | Lair Intel 3, or seen or mapped | pulsing until the boss dies | Hunt |
| Heaped coins | Dragon's Hoard (Pyraxis) | once a hoard chest is seen or mapped | "2 of 3 hoard chests left" | Hunt |
| Magnifier "?" | Clue site | once seen or mapped | **uninspected**: pulsing · **inspected**: dim with a check | Hunt |
| Radiant stalk | Radiant Tendril | once seen; from Lair Intel 2, every living director tendril (§14.5) | pulsing; removed when destroyed | Hunt |
| Dashed outline + name | The boss's exclusive region | Lair Intel 1 (the first step into the region or onto a boss-biome patch, or the first sight of a structure, sets it; §14.5) | — | Hunt |
| Region name | Region label | first entry | — | Regions |
| Dots | Creatures | only while in view | red: threat · red with a gold ring: champion · muted: unprovoked non-hostile · the boss: crowned skull in its colour, 14 × 14 | always |

- **Draw order** (bottom → top): terrain → region borders and the exclusive outline → quest and Intel circles → labels → item piles → chests → traders → fountains → quest givers → Hunt markers → creatures → the flag → you → the keyboard cursor.
- Markers keep their place at every zoom; where icons overlap, priority decides what is on top and the tooltip lists everything under the pointer.

### 14.4 The Hunt highlights

Everything that helps against the current boss joins **The Hunt** category and is drawn in the **boss's colour**, §12.1's `BossDef.color` (the `hunt` token, §15.1): Morvath necrotic teal-blue #3BA7B5, Glacius frost cyan #8FE6FF, Pyraxis ember orange #FF7A1F, The Gleaming One radiant gold #F7D25C with its violet accent #9A6BFF. The Gleaming One's pulse rings use the violet accent, so its gold markers read apart from the gold quest and loot markers:

| Hunt marker | Pulses while |
|---|---|
| The exclusive region's outline and name (Intel 1) | always (outline alpha 70 ↔ 30 %) |
| Intel circles (Intel 2) | until replaced or removed |
| Boss structures | intact |
| The lair | until the boss dies |
| The Dragon's Hoard | hoard chests remain |
| Clue sites | not yet inspected |
| Clue-quest givers (boss-colour !, …, ?) | until the clue quest is turned in |
| Radiant Tendrils | standing |
| The boss, while in view | always |

- **Pulse:** a 1-px ring around the icon (circles: their outline) at 100 ↔ 40 % alpha on a 1.2 s sine; markers that no longer matter (rubble, inspected sites, turned-in quests) stop pulsing but stay.
- **Ping:** a new Hunt marker pings twice on both maps (minimap: DD's ring 3 → 9 px over 0.6 s; World Map: 12 → 36 px).
- Hunt markers draw above every other marker, spring on hover like world entities (§16) and are the first stops of Tab and H.
- **Reduce flashing:** rings static at 100 %; a ping becomes a static ring for 1.2 s (DD's rule).

### 14.5 Lair Intel display

Lair Intel rules and sources are §12; this is how they show.

| Intel | Added to the maps | HUNT block "Next" line (a Glacius run) |
|---|---|---|
| 0 | nothing; the island silhouette and the Hunter's Camp only | "Find clues: clue sites, clue quests, rumors from traders, or Glacius's land." |
| 1 | the exclusive region's dashed outline and name, even over unexplored ground | "Its land is known. Intel 2 marks its structures." |
| 2 | a "?" circle of radius 4 for every boss structure not yet seen or mapped. Each circle's centre is offset up to 3 cells from the true cell (hash of world seed and structure id), so the structure is inside but not at the centre. **Pyraxis:** one wide circle of radius 10 around the Dragon's Hoard, its centre offset up to 6 cells, with every hoard chest inside: it narrows the lair to an area, so Intel 3 still matters. **The Gleaming One:** also every living director tendril, exact, kept live as tendrils are placed and cut (§12.4) | "Search the circles. Intel 3 marks the lair." |
| 3 | the lair's exact icon | "The lair is marked." |

Seeing or mapping a structure, a hoard chest or the lair always marks it exactly, at any Intel.

**Intel 1 for free** (§12.4): the first step into the exclusive region or onto a boss-biome patch (the exclusive biome around an outer structure, §10.8), or the first sight of a boss structure, sets Intel to at least 1. Entering the region also plays its domain banner (§14.2); a patch or a sighting raises Intel with the Intel toast and no region banner.

**HUNT block** (top of the legend column): the boss's portrait (64 × 64, the 128-px sprite at 1:2, §15.1) and name in its colour; "LAIR INTEL ◆◆◇ 2/3"; the objective line, worded as the Hunt row of the objective tracker (map area, top-left, §15.3; as settled by §20 Q30), e.g. "Shatter the Frost Obelisks 1/3", with the boss tracker's gate chip (§15.2); the "Next" line above; **every `BossDef.counters` entry, one line each, however many the boss has** ("Frost Obelisks 1/3"; Pyraxis "Greed 9 · next raid at 16"), the full home of the hunt's numbers now that the sidebar's boss tracker shows only the name and gate chip [USER, M2 review]; "Clue sites 2/3 · clue quests 0/2 · rumors bought 1".

**Sidebar boss tracker** (layout: §15): the Intel pips fill and ping on a gain; its tooltip repeats the "Next" line; clicking it opens the World Map with the cursor on the nearest Hunt marker.

**On an Intel gain** (every source, the free Intel 1 included): a toast of the `hunt` kind (§15.3: "Lair Intel 2/3: the Frost Obelisks are marked on your map."), a log line, the pip ping, and pings on the new markers.

**Example (Glacius, Standard).** Turn 140: a rumor bought at an R1 trader (40 g) raises Intel to 1, and the Frozen Wastes' frost-cyan outline appears on the north-east rim. Turn 380: inspecting a Frozen Caravan (1 turn) raises it to 2: three "?" circles appear, one inside the Wastes and one in each region beside it (§10.8). Turn 512: the hero sees an obelisk, and its circle becomes the exact icon. Turn 520: the obelisk falls (banner "Frost Obelisk shattered (1/3)"), Intel 3, and the lair is marked.

### 14.6 Sidebar minimap

| Item | Rule |
|---|---|
| Frame | DD's 86 × 86 frame at sidebar row H6 (146, 28) (§15.2), 84 × 84 drawing area |
| Window | **28 × 28 cells at 3 px**, north up, following the hero (13 cells to its west and north, 14 to its east and south); beyond the grid: sea |
| Terrain | the World Map's drawing: explored cells (in view 100 %, else 75 %), the land silhouette, sea |
| Camera box | a 1-px `border_hi` rectangle for the free rect's world area (≈ 11 × 8 cells = 34 × 25 px at 1080p) |
| Markers | 3 × 3 squares in their category colour (quest givers: ! and ? gold, … muted); Hunt markers in the boss colour with a pulsing 5 × 5 ring; Intel and quest circles as 1-px rings; item piles 1 × 1 |
| Creatures | in view only: threats 3 × 3 red, unprovoked non-hostiles 3 × 3 muted, the boss 5 × 5 in its colour |
| You · flag | 3 × 3 white with a 1-px accent outline · a 3 × 3 pennant; when the flag is outside the window, a 3-px tick on the frame's edge points at it |
| Mouse | hover: "TRAVEL 14" / "NO PATH"; left click: travel (sets the flag); right click: Travel here · Place flag · Open map (M) |
| Repaint | only at replay beats that change exploration, visibility or positions (DD) |

### 14.7 Scroll of Magic Mapping

| Rule | Value |
|---|---|
| Use | read: 1 turn (§9) |
| Area | every cell with dx² + dy² ≤ 400 around the hero (radius 20): **1,257 cells**, about 19 % of the Standard island (≈ 6,650) and 10 % of the Expert one (≈ 12,000) |
| Terrain | marked explored: it shows on both maps, the world fog lifts to "remembered", and travel can path through it |
| Static things | chests, big chests, guarded shrines, traders, quest givers, fountains, clue sites, boss structures, tendrils and the lair inside the area are added as **mapped**: their markers appear; first-sight log lines, discovery stops, boss wake-ups and a structure's first-sight Intel 1 (§14.5) wait for real sight. A mapped structure, hoard chest or lair replaces its Intel circle with the exact icon (whether the scroll should map structures and the lair at all: §20 Q15) |
| Not revealed | creatures, item piles, a mimic's identity (it maps as a chest), region names (they still need an entry) |
| Feedback | a ring sweeps out from the hero over 0.6 s on both maps; log "The land around you unfolds on your map." |
| Refusal | "Everything nearby is already mapped." when nothing in the area is new: no turn, the scroll is kept (DD `ALREADY_MAPPED`) |

### 14.8 Creatures on the maps

- Creatures are drawn only on cells visible this round, and never remembered: no last-seen marks (DD's "never reveal what the player cannot see"). This holds for the boss too; its lair marker is the lasting landmark.
- Out-of-view world events (director waves, conversions, raids) never place markers; they reach the player through announcements (§12). An announced change to a static thing, such as a scorched fountain, updates its icon at once. The one exception is The Gleaming One's director tendrils from Lair Intel 2: each placement adds its marker (with the Hunt ping) and each cut removes it (§12.4).
- The World Map shows the end-of-replay picture, because opening it skips the replay first.

### 14.9 Performance and data

| Piece | How | Budget |
|---|---|---|
| Terrain colour texture | baked once at world generation: 1 px per cell (96 × 96 or 128 × 128), the colour of each cell's terrain and biome, plus a land / sea bit for the silhouette | once |
| Explored and visible masks | the per-cell R8 textures the world fog shader already uses (§18), written only inside the 13 × 13 FOV box each round (≤ 169 texels), replacing DD's full-map pass | ≤ 0.1 ms per round |
| Map drawing | one shader quad: explored ? (visible ? colour : colour × 0.75) : (land ? silhouette : sea), integer pitch, nearest filtering | one draw |
| Markers | a core-side `MapMarkers` registry updated by events (first sight in `update_fov`, mapping, state changes, Intel, and from Intel 2 the director's tendril placements and cuts), never by scanning entities; the view culls to the viewport (≤ ≈ 150 icons) | ≤ 0.5 ms per frame while open |
| Minimap | the same quad with a 28 × 28-cell source rect at 3 px, plus the markers inside it | repaint on beats only |
| Borders, anchors, exclusive outline | precomputed at generation (§10): a border mask and one label anchor per region | once |
| Magic Mapping | one bulk write of the masks in a 41 × 41 box, plus marker adds | one frame |
| Hover path | one `AStarGrid2D` query when the hovered cell changes | ≤ 1 ms |

Template data replaces DD's hard-coded `InteractKind` switch in `MapPainter`: `map_icon`, `map_memory` (NONE / IN_VIEW / ONCE_SEEN), `map_category` and `hunt_for` (boss ids) on each EntityTemplate (§18).

### Built from

- **DD memory and drawing:** `DD: scripts/core/dungeon/dungeon_floor.gd` (`explored`, `visible`, `apply_view`), `DD: scripts/core/util/fov.gd`; `DD: scripts/ui/hud/map_painter.gd` (remembered vs in-view rules), `DD: scripts/view/fog_view.gd` and `DD: scripts/view/fx/world_light.gd` (per-cell R8 masks for a shader fog).
- **DD UI:** `DD: scripts/ui/windows/map_overlay.gd` (legend column 148 px, travel cursor, 0.25 s unroll), `DD: scripts/ui/hud/minimap.gd` (86 × 86 frame, `ping` 0.6 s × 2, travel on click), `DD: scripts/ui/hud/floor_banner.gd` (0.20 / 1.20 / 0.40 s, letters 0.3 s), the tooltip presenter in `DD: scripts/ui/framework/`.
- **DD effects:** `DD: scripts/core/skills/effects/reveal_floor_effect.gd` (Magic Mapping, `ALREADY_MAPPED`), `DD: scripts/core/levels/boss_lair.gd` (`BossLair.reveal`).
- **DH:** `DH: Assets/Scripts/UI/Map/MapPanelUI.cs` (a popup map with hero and boss icons: the seed of the Hunt markers).

### Decisions made here

- **[USER]** A WoW-like map that reveals as you explore, with boss highlights; the boss lair hidden and revealed through clues (quests, rumors, structures). Built here as exploration memory, The Hunt category and the Lair Intel display.
- **Island silhouette** (land vs sea only) shown from turn 0.
- **Window:** modal over the map area only (sidebar visible); opens on the hero at the last zoom step; zoom steps ×1 / ×2 / ×4 of a fit pitch; no pan at Island.
- **Categories and keys:** Hunt, Quests, Traders, Fountains, Chests & loot, Regions; jump keys H Q T F C R, Shift+letter toggles, Tab, Space.
- **Fog clicks** travel to the edge of the known map. A marker click travels there and performs its arrival act (a trader then opens for 1 turn); Shift+click travels only (§4.5). **Recall mode** on the World Map; a scorched fountain is never a destination; cancel is free.
- **Intel 2 circles:** radius 4, centre offset ≤ 3 cells (hash-seeded). Pyraxis gets one wide hoard circle, radius 10, centre offset ≤ 6, so Intel 3 still narrows its lair (§12.4).
- **Intel 1 display:** the first step into the exclusive region or onto a boss-biome patch, or the first sight of a boss structure, sets Intel to at least 1 (§12.4). Every gain shows the `hunt` toast; only the region adds its domain banner. Mapping a structure does not raise Intel.
- **Director tendrils:** from Lair Intel 2 every living director tendril is shown and kept live as tendrils are placed and cut, the one director change that reaches the maps out of view (§12.4).
- **Markers:** clue-quest glyphs in the boss colour (§12.1's values; The Gleaming One's pulse rings in its violet accent); radius-3 quest circles for SCOUT and SLAY_CHAMPION; item piles remembered; trader "new wares" dot; rubble and inspected clue sites stay, unpulsed.
- **HUNT block:** its objective line is the Hunt row of the map-area objective tracker (§15.3).
- **Magic Mapping** marks static things "mapped" (no first-sight triggers); never creatures, piles, mimics or region names.
- **Regions:** R0 discovered at turn 0 (no banner, no XP); labels carry names only; banner texts follow §10.3, plus the XP gained after the hunt's XP rate (§6); an explored cell's tooltip is titled with its region's name once the region is named, else with its biome (so it never reveals an unentered region's name).
- **Look and budget:** maps never tinted; 12 × 12 UI pixel-art icons; colour texture baked once, masks updated only in the FOV box.

### Open questions

1. **Boss last-seen marker (§20 Q14).** The brief says anything important to the boss gets highlighted on the map. v1 keeps DD's rule that creatures, the boss included, show only while in view, and relies on the lair marker. Should the boss (and SLAY_CHAMPION targets) instead leave a "last seen here, turn N" marker after they leave view?
