# DD UI framework, HUD, windows and tooltips (items and enemies)

Research note for the Boss Extermination (BE) GDD. Subsystem: DailyDungeonGodot's (DD) presentation layer for the
dungeon screen: the window/overlay framework, the HUD sidebar and map-area HUD, the Character window (bag, paperdoll,
stats and attribute allocation, skills), Inspect (enemy inspection), the one tooltip system and its templates (items,
skills, conditions, enemies, stats, HUD, features), context menus, dialogs, toasts, input routing, cursors, the theme
(Torchlit Stone skin, pixel fonts, palette) and the UI juice (springs, staged openings, glints). A short DyingHero (DH)
contrast is included where the BE brief asks for DH's hover springs.

Conventions:
- Paths are relative to `DailyDungeonGodot/` unless prefixed `DH:` (= `DyingHero/Assets/`).
- **px** = a logical pixel of DD's 960×540 canvas, drawn at an integer factor ×f. DD's world cell is **32 px**.
- **UI_DESIGN** = `docs/UI_DESIGN.md` (DD's binding UI spec, ~9,000 lines; cited as "UI_DESIGN §x.y"). Where it and
  the code disagree, the code (and `data/**`) wins; such cases are marked **code:**.
- "1 turn" = the action resolves a round; "free" = no round passes (DD DECISIONS G20).
- Other BE research notes cover items (`dd_items.md`), skills, stats/progression, combat, enemy AI and turns; this
  note cites their data only where the UI shows it.

**TL;DR for the GDD**
1. DD's UI is a complete, tested, keyboard-and-mouse, themeable pixel UI built for a **960×540 canvas with 32-px world
   cells** and a permanent **240-px right sidebar**. BE's **128×128** cells break that scale assumption: the first
   UI decision is the canvas/world scale (§5.1, §6 Q1). Simplest fit: keep DD's canvas and UI, draw the world at
   camera zoom 0.5 (exact texels at 1080p/4K, 11.25 × 8.4 cells visible beside the sidebar).
2. The **framework** (`scripts/ui/framework/**`, 38 files, 10.4 k lines: Overlay layers, one tooltip presenter with
   pure placement, context menu, modal stack, toasts, drag ghost, slots, bars, windows with docking, springs, staged
   openings, cursors) is almost free of game rules and ports nearly as-is.
3. **Tooltips** are DD's strongest asset: anchored (never follow the pointer), 0.40 s delay with a 0.30 s warm sweep,
   owner tokens, refresh-in-place, Shift comparison, colour-coded lines with 14-px stat icons, live numbers. The enemy
   tooltip and the Inspect window already show name, level badge (gap colour), rank, awareness, distance, HP, the
   threat next turn, attacks with damage predicted against the hero, passives, resistances, conditions, behaviour,
   reward and lore.
4. **Juice** exists (springs SNAP/HOP/KNOCK/BOUNCE, icon hover lift + glint, drop knocks, HP-bar knocks, window/dialog
   pops, staged menu openings, coin/XP flights, count-ups, click ripple, KILL cursor) but DD's springs move drawings
   by **whole 1-3 px offsets and never scale** (UI_DESIGN §33.1). DH's hover springs are **scale + rotation** springs.
   BE needs both: DD's for the pixel UI, DH-style for 128-px world sprites (§5.3).
5. Dropped-feature code that BE should mine: **PointAllocator/FocusBuildDef** (auto attribute allocation),
   **SkillUnlock/MemberSkills/MemberSkillBook** (abilities unlocked by level, "Learned at level 13 (2 levels to
   go)"), **EncounterWindow** merchant and fountain dialogs (traders, fountains), **StashTab** two-grid transfer UI
   (trader buy/sell panel), **BoutFanfare/FloorBanner** (boss-slain and region banners), minimap **ping**.

---

## 1. How it works in play (player-facing rules)

### 1.1 Screen, scale and regions

- **Canvas**: base 960×540, `stretch/mode = canvas_items`, `aspect = expand`, `scale_mode = integer`
  (`project.godot` [display]). The `DisplayScale` autoload (`scripts/game/display_scale.gd`, 224 lines) picks one
  integer factor `f = max(1, round(min(Wpx/960, Hpx/540)))`, lowered while `Wpx/f < 800 or Hpx/f < 450`, then sets the
  canvas to `floor(Wpx/f) × floor(Hpx/f)` (logical minimum 800×450). A bigger window shows **more map, never bigger
  widgets**; there is **no zoom** (world tiles always 32 px at 1:1). A "UI scale" setting (0 = auto, max 8) forces f.
  A window-mode change holds the factor (2-30 frames) so the UI never shrinks mid-change (UI_DESIGN §2.1).
- **Crisp pixels**: nearest filtering (`default_texture_filter=0`), `snap_2d_transforms_to_pixel` and
  `snap_2d_vertices_to_pixel` true, `gui/fonts/dynamic_fonts/use_oversampling=false` (glyphs rasterised at 1× and
  enlarged), renderer GL Compatibility, clear colour #0C0B10 (`void`). Every rect is an integer; centring uses floor.
- **Regions** (UI_DESIGN §2.3): the **sidebar** (240 px, right, always visible, never covered by windows/toasts/
  banners); the **map area** (`0, 0, W−240, H`); the **free rect** = the map area minus open docked windows and their
  8-px gutters. The camera keeps the hero centred in the free rect (anchor eases 0.25 s QUAD out when a window opens or
  closes; snaps on run start/floor change; setting "Keep the hero visible beside windows"). At 960×540 the map area is
  720×540 = **22.5 × 16.9 cells**; at 800×450, 560×450 = 17.5 × 14.1 cells.
- **Layout classes**: compact H < 500 (In-view list ≤ 2 rows), regular 500-719 (4 rows), tall ≥ 720 (6 rows). Widths
  never change a widget's size.

### 1.2 Layers and what sits above what

One `Overlay` autoload (`scenes/ui/overlay/overlay.tscn` + `scripts/ui/framework/overlay.gd`, 762 lines) owns every
shared top layer, so every screen shares **one** tooltip, **one** context menu, **one** modal stack, **one** toast
stack and **one** cursor layer. Every layer root is a full-rect Control with `mouse_filter = IGNORE`; only real
controls, the menu catcher and the modal scrim stop the mouse.

| Layer | CanvasLayer | Contents |
|---|---|---|
| World | 0 | terrain, entity views, fog, biome `CanvasModulate` (the tint never reaches the UI) |
| World overlays | 1 (follows viewport) | cell overlays (range, blast, path, threat), hover/aim cursors, brackets, enemy HP bars and badges, predicted-damage labels, floating text |
| HUD | 10 | sidebar (STOP), map-area HUD (IGNORE except feature chip and edge arrows) |
| (flights) | 11 | coins/XP orbs flying to the HUD (above the HUD, under windows) |
| Windows | 20 | Character window, Inspect, Messages |
| Curtain | 25 | death darkening, leave fade |
| Tooltips | 30 | the single tooltip presenter + its comparison panel (IGNORE) |
| Context menus | 40 | full-rect catcher (STOP) + menu |
| Modal | 50 | one stack: scrim, dialogs, escape menu, in-run settings, help, map overlay, verb prompts, quantity picker |
| Toasts | 60 | toast stack (above modals so a save error stays readable; IGNORE) |
| Cursor | 70 | drag ghost, cursor hint chip |
| (OS) | - | hardware cursor set |

Rules: modal content never shows tooltips or context menus (everything a modal needs is printed inline); Godot's own
drag preview is never used (an empty preview + the Overlay's `DragGhost`); in the dungeon every HUD/window control is
`FOCUS_NONE` (windows draw their own keyboard cursor); menu screens and modals use Godot focus with a 1-px `accent`
ring; Godot's native `tooltip_text` is never set.

### 1.3 The HUD: sidebar (S1-S18)

The sidebar answers every combat question at a glance (UI_DESIGN §1.1, §3.3). Rows S1-S16 keep their y at every
height; the log takes the rest; commands anchor to the bottom. Full rect table in §2.3.

- **Header (S1-S6)**: name (ellipsis at 132 px), "Level 3" (+ IRONMAN badge), dungeon name (+ " · practice"), "Floor
  1/2 · Stone Ruins", mode badge (DAILY/OFFLINE/RANDOM + date ×multiplier or seed; click copies the seed), "Gold 37 ·
  Turn 212" (gold behind a 14-px coin icon, counts up when coins land; turn = round counter as replayed).
- **Minimap (S7)**: 86×86 frame, whole floor at `max(1, floor(84 / max(w, h)))` px per cell (3 px on 28×28 floors);
  explored terrain, remembered stairs/exit, things in view only, the hero; a `border_hi` rectangle shows the free
  rect's world area; hover previews "TRAVEL 14"/"NO PATH", click travels, right-click Travel here · Open map.
- **Vitals (S8-S11)**: HP bar 224×15 ("HP" left, "24/30" right). Threat stripe: when noticed hostiles can hit the
  hero next turn, the last *threat* HP of the fill is striped `hp_threat` and "-8" (danger) precedes the numbers. Heal
  preview "24 » 30" + gain segment while a heal is hovered/aimed. Recent-loss ghost (`hp_ghost`) holds 0.20 s, shrinks
  0.40 s. ≤ 25 % HP: frame pulses `danger` (0.8 s) + low-health heartbeat cue (faster under 10 %). MP bar 224×15 with a
  blinking cost ghost (0.5 s) "13 » 8" while a skill is hovered/aimed, or "3/20 (5)" in danger when unaffordable.
  Regeneration strip 224×2: one segment per turn a mana point takes, lit = turns already gathered. XP bar 224×13 "XP
  45/132" (MAX LEVEL at cap), fill tween 0.30 s. A replayed hit knocks the HP bar's drawing down by the share lost
  (10-25 % → 1 px, 25-50 % → 2 px, ≥ 50 % → 3 px).
- **Conditions row (S12)**: one chip per hero condition, newest first ("BURN 2": number = stacks = turns left;
  permanent shows none), overflow folded into "+N"; each chip has the condition tooltip.
- **Hotbar (S13-S14)**: 9 slots (keys 1-9) + a Wait button, 40×40, two rows; §1.4.
- **Caption (S15)**: names the hovered (else aimed) slot: "1 · Fireball · 5 MP · CD 2 · R6", "9 · Health Potion ×2 ·
  heals 15 HP"; empty: "1-9 cast · drag skills or items here". While aiming it becomes the **cast panel** (224×64:
  "Fireball · 5 MP (13 » 8)" / "Range 6 · 3×3 blast · needs sight" / "Hits 2: Goblin 14 » 4 · Rat 10 » DEAD" / keys).
- **In-view list (S16)**: "IN VIEW n" + one 224×16 row per visible hostile, nearest first (Chebyshev, then lower HP,
  then spawn order; also the Tab order): awareness stripe (danger = noticed you, warning = searching, dim = unaware),
  name (92 px), threat chip ("ATK 5", "SHOT 6", "AREA 9", "MOVE", "-", "z", "?"), mini HP bar 44×5, distance. While
  aiming: predicted damage in the element colour + KILL/KILL? chip. Click = look, double-click = Inspect, right-click =
  Look · Inspect · Aim ▸. Hover = the enemy tooltip with its own footer. Cap 2/4/6 rows, then "+N more · Tab".
- **Message log (S17)**: plain-sentence log (second person, present tense: "You hit the Goblin for 12."), coloured by
  tone; lines appear **at the replay beat they describe**; latest round 100 %, older 65 %; identical lines among the
  last 3 merge " ×N"; wheel scrolls back 3 lines, a NEW badge returns to the end; "+" opens the Messages window (all
  500 lines with "- Turn N -" separators). Whole 15-px lines only (never a half-cut line).
- **Command buttons (S18)**: Bag (I), Stats (C), Skills (S), Map (M), Menu (Esc): 40×28, two lines (name + live key);
  "+N" badge on Stats while attribute points are unspent; "FULL" on Bag at capacity; pressed look while the window
  shows. A click opens the window **without** giving it the keyboard.

### 1.4 Hotbar

- Holds **skills and usable items** (potions, scrolls, wands, food, books, respec potions; never equipment, currency
  or valuables: "Only skills and usable items go on the hotbar."). Items bind by item id, show the total count across
  stacks and use the stack in the lowest bag slot. Basic attacks are never slotted (they are bump/click actions).
- A new bar is seeded with the kit's non-basic skills in order and the first healing potion in slot 9
  (`HotbarModel.POTION_SLOT = 8`). New skills auto-place in the first empty slot with a toast "Heal added to slot 3."
  and a 3.0 s sparkle; with no room: "Heal learned. Drag it from Skills (S) to the hotbar." Only skills new to the
  run auto-place.
- Press = digit or click → validated first (refusals log + toast + shake, nothing spent); aimed skills enter targeting
  (the same digit again = quick cast). Right-click = slot menu (Cast/Use (1 TURN, disabled with the reason: NONE LEFT,
  UNAVAILABLE, FULL HEALTH, NO MANA) · Remove from hotbar (FREE) · Open skills). Drag: skill row/bag item → slot binds
  (swap if bound elsewhere), slot → slot swaps, slot → anywhere else removes (never on a cancel). Ctrl+1-9 binds the
  hovered/cursor skill or item. Wait slot: click waits (1 turn), Shift+click rests, right-click opens Wait a turn ·
  Rest until mana is full.
- **States** (drawn on one 40×40 SlotView): empty, ready, hover, pressed, **Active** (being aimed: 2-px accent frame
  pulsing 100/60 % per 1.0 s), **Cooldown** (void 60 % veil + clockwise radial sweep from 12 o'clock + turns-left digit
  in Jersey 19), **Ready ping** (white frame 0.20 s + icon hop on the turn a cooldown ends), **No mana** (mana veil 55 %,
  cost digits danger), **Blocked** (icon 45 % + 4×4 danger corner tick: e.g. a heal at full HP), **Unavailable**
  (desaturated 40 % + lock glyph: skill lost / no copy left; binding kept), **Queued** (1-px accent inner outline
  blinking 4 Hz: the buffered command), **New** (sparkle 0.5 s blink for 3 s), drop valid/invalid frames, drag source
  (icon 40 %), Rejected (shake ±2 px, 4 half-cycles of 0.04 s), optional rarity pips. Using a slot knocks its icon 2 px.
- Bindings are saved to the profile at once (`SaveManager.save_prefs`) - a dropped-meta coupling (§4).

### 1.5 Windows (framework behaviour)

- **Frame** (`GameWindow`, `scripts/ui/framework/game_window.gd`, 631 lines): `WindowPanel` (5-px carved stone frame
  with brass corner rivets and a 3-px hard shadow) > 16-px title bar (title, key cap, optional counter, 12×12 close
  button) or a 20-px tab bar (Character window) > body (5-px margins) > content; the content's bottom 11 px is a
  footer of key hints when the window has the keyboard, mouse hints otherwise.
- **Docks** (`WindowDocks`): RIGHT (beside the sidebar) holds the Character window; LEFT holds Inspect or Messages;
  one window per dock (opening another replaces it); both docks only while the free rect between them stays ≥ 80 px,
  else opening one closes the other. Docked at 8 px from the map area's edges.
- **Dragging**: left-drag the title or tab bar's empty area; stays inside the map area (never over the sidebar); a
  dragged window is undocked (no longer changes the free rect) and its position is remembered **per device and per
  canvas-size bucket** (`user://settings.cfg`, key `<window_id>@<W>x<H>`); double-click the bar re-docks; Settings →
  Reset positions forgets them.
- **Raise** on any press inside; the press also gives it the keyboard (except presses the Overlay takes).
- **Keyboard ownership**: exactly one owner, the world or one focused window. A window takes the keyboard when opened
  by its key, clicked, reached by Tab (order: RIGHT dock, LEFT dock, undocked windows, then the world); returns it on a
  map click, Esc, or targeting. A focused window **borrows** only: movement keys (its cursor; Shift = carry the item),
  Enter, Shift+Enter/Menu (item menu), Delete, "/", Shift+S, Ctrl+1-9, Backspace, Tab, Ctrl+Tab, Esc and the Stats
  tab's "-"/"=". **Every other key keeps its world meaning** (digits always cast).
- **Motion**: open = fade 0.08 s + SNAP spring from 4 px below; close = the window closes at once (no input) and a
  picture of its last frame fades 0.06 s while sinking 2 px. Complex windows open **staged** (frame, then sections,
  rows 0.02 s apart, nothing after 0.10 s, settled by 0.25 s; reopened within 1.5 s → frame only). Only drawings move:
  every control is clickable from the first frame and the first input finishes the opening.
- **Targeting**: entering targeting hides (suspends) every window and restores it after the cast's replay (fading) or
  at once on cancel; the free rect never changes while aiming; no window ever opens over the aim.
- **Refresh rule**: windows show the simulation at idle; changes a round causes wait for the replay to catch up; a
  window's own free command (move, split, sort, allocate) refreshes at once.

### 1.6 Character window (character sheet + inventory)

One RIGHT-docked window, tab bar = title bar: **Bag · I**, **Stats · C** ("Stats · C (1)" with unspent points),
**Skills · S**, **Stash** (only during a stash session). 396×412 (Stash 484×412, grows left); content 376×372.

| Input | Window closed | Open, unfocused | Open, focused |
|---|---|---|---|
| I / C / S key | opens on that tab, focused | focuses it on that tab | other tab: switches; same tab: closes |
| Bag/Stats/Skills button | opens on that tab, unfocused | same tab: closes; else switches | same tab: closes; else switches |
| Click a tab | - | switches and focuses | switches |
| Ctrl+Tab / Ctrl+Shift+Tab | - | - | next / previous tab |
| Esc | - | - | closes |

**Bag tab** (`scripts/ui/windows/bag_tab.gd`, 942 lines; UI_DESIGN §4.9):
- **Paperdoll**: 10 `EquipSlot`s (36×36, pitch 38) in two columns around a 96×96 doll (3× the 32-px DCSS paperdoll):
  left column (the character's right side) Head, Cape, Right hand, Gloves, Right ring; right column Necklace, Chest,
  Left hand, Boots, Left ring. Empty slots show a micro caption (HEAD, RIGHT/HAND...) or a silhouette; filled slots a
  rarity-tinted frame (45 % frame + 100 % 6-px corner brackets) and the quality numeral at the top-right.
- **Bag**: 5×5 = **25 fixed, stable slots** (capacity from `InventoryLimits.bag_slots`, `data/config/limits.tres`;
  one item or stack per slot, **not** a multi-cell Tetris grid), letters a-y on occupied slots (keyboard letters),
  "×N" count chip, a 4×4 accent "new" dot for pickups since last close. Header "BAG 6/25" (danger when full) · coin +
  gold · [Sort].
- **Caption** (words before icons, 2 lines): hovered/cursor slot's name in rarity colour + one summary line ("Sword ·
  right hand · +4 Attack", "Potion · heals 15 HP", "Head: empty / Accepts helmets and hats.").
- **Stat list** (code: 7 rows in two columns since DECISIONS UL21, each behind its 14-px icon): HP, MP, Attack, Crit |
  STR, DEX, INT. While an equippable is hovered or dragged every value it would change shows "» new" in success/danger
  ("HP 24/30 » 34/40") from the core's equip preview.
- **Try-on**: the hovered/dragged equippable's doll layer is drawn at 60 % on the doll; legal slots light a 2-px
  success frame; during a drag the other paperdoll slots dim to 40 %.
- **Mouse**: hover = tooltip + caption + try-on; click = move the keyboard cursor there (tooltip at once); double-click
  = default action (Equip/Drink/Eat/Read/Apply, 1 turn; gold/gems: opens the menu); right-click = context menu; drag
  = move/merge/swap (free), Shift+drag onto an empty slot = split; drag onto the map = drop (1 turn).
- **Keyboard** (focused): one 7×5 cursor grid (paperdoll col 0, col 1, bag cols 0-4); Enter = default action (on a
  paperdoll slot: unequip, 1 turn); Shift+Enter/Menu = context menu; Delete = drop… (quantity picker for stacks);
  "/" = split… (half); Shift+direction = carry the item one slot (free); Ctrl+1-9 = put on hotbar; Shift+S = sort
  (weapons, armour, jewellery, consumables, books, valuables; then rarity high first, then name).
- **Drag-and-drop matrix** (UI_DESIGN §6.6): bag → empty bag slot = move; → same item = merge; → other item = swap;
  → legal paperdoll slot = equip (displaced item goes to the source slot, 1 turn); → illegal slot = refused + shake
  ("A ring goes in a ring slot." / "A shield goes in the left hand." / "That doesn't go there."); → hotbar = bind;
  → map = drop at your feet (1 turn; Rare+ asks first). Paperdoll → bag slot = unequip into it (1 turn; full bag:
  "Your bag is full: make room before taking it off."); paperdoll → map/hotbar = "Take it off first.". Esc or a right
  click cancels a drag; drags are disabled during targeting and modals.

**Stats tab** (`scripts/ui/windows/stats_tab.gd`, 716 lines; UI_DESIGN §29.1 amending §4.10):
- Header "Aria · Level 3 · Dwarf Warrior" + "45/132 XP". Points row: "ATTRIBUTES", "2 points to spend" (accent; "No
  points to spend" muted), [Reset] [Apply].
- Five 22-px attribute rows (Strength, Dexterity, Intellect, Willpower, Vitality): value, pending "(+1)" in success,
  [-][+] 16×16 steppers, the current effect ("+44% · +11 HP", previewed "» +48%" in success). The per-point rule is the
  row's tooltip (shown at once for the keyboard row). **Pending allocation**: [+]/[-] plan points (free), **Apply**
  commits (`RunSession.allocate_points`, free), **Reset** drops the plan; pending points survive tab switches and
  closing the window; the "+N" badge stays until all are applied.
- DERIVED in two columns of 7 rows: left Max Health, Max Mana, Mana Regen ("4/10 turns"), Health Regen, Armour,
  Evasion, Guard; right Attack, Spell Power, Basic hit, Crit Chance, Crit Damage ("×2.5"), Sneak Damage, Gold Find. A
  zero shows "-"; pending changes show "» new"; every value has a formula tooltip ("5 base +15 from Vitality +6 from
  Strength = 26").
- RESISTS line: "Phys 0 · Fire 20% · Cold 0 · Ltng 0 · Pois 20% · Shad 0 · Holy 0" (positive text, zero muted,
  negative danger). ACTIVE: up to 2 condition lines with exact effects ("Guarded 3: each hit you take -3; 3 turns
  left.", "and N more"). Respec hint ("Respec: drink a Respec Potion (you have 1).").
- Keyboard: Up/Down pick a row, Left/Right or -/= plan, Enter apply, Backspace reset.
- On level-up the "points to spend" turns accent and the [+] buttons pulse once (0.4 s).

**Skills tab** (`scripts/ui/windows/skills_tab.gd`, 410 lines; UI_DESIGN §4.11): BASIC ATTACK row (informational:
"Sword Strike · bump or click an enemy" / "12 Slashing · crit 11.6% · from Sword (right hand)"); SKILLS list of 34-px
rows (8 visible, scrolling): icon, name, hotbar key cap (or "-"), right-aligned state chip READY (success) / READY IN
2 (warning) / NO MANA (danger) / UNAVAILABLE (dim) / FULL HEALTH or BLOCKED (danger); line 2 "5 MP · cooldown 2 ·
range 6 · from Fire Staff" (or "· learned", "· starting skill"; a lost skill: "equip the Fire Staff"). Lost skills
still on the bar are listed so the keyboard can take them off. Mouse: click selects (tooltip at once), double-click
casts, drag to the hotbar, right-click menu. Keys: Enter cast, Ctrl+1-9 bind, Delete unbind. Hovering a ready aimed
skill previews its range on the map and its mana cost on the MP bar.

**Stash tab** (shared stash between characters: a **dropped** feature, §4): stash grid 7 cols × 8 rows (50 slots) +
the bag grid side by side; click moves a whole stack across, Shift+click opens the quantity picker, drag places,
[Deposit all] reports "Moved 5 items. 1 did not fit (stash full)." Its *layout* is the best template for BE's trader
panel (§5).

### 1.7 Inspect window (enemy inspection)

`scripts/ui/windows/inspect_window.gd` (612 lines; UI_DESIGN §4.13). LEFT dock, 200 × min(H − 16, 412), scrolling,
text column 172 px. Opened by **V** (the looked-at entity, else the nearest visible hostile), a double-click on an
In-view row, or the "Inspect" context entry. Live: refreshes on every replayed change; the HP bar follows the replay.
Tab / Shift+Tab inspect the next/previous hostile in In-view order. Content, top to bottom:

1. Portrait row: 68×68 inset well with the sprite at 2× (64 px); name (`HeadingLabel`, ellipsis); level row "Lv 42"
   badge in the level-gap colour + rank word ("Strong", "Elite", "Boss") — or "Tier 3" for unleveled kinds; awareness
   ("Hunting you" danger, "Searching" warning, "Unaware" muted); a champion/boss line "BOSS · VAMPIRIC · MIGHTY"
   (micro danger); SUMMONED badge; "3 cells away"; "Can hit you: 5" (danger) when it threatens the hero.
2. HP bar 172×15 "HP 9/14" (no end caps inside the scroll); defence line "Armour 3 · Evasion 10%"; level-gap effect
   "Its level: -40% to your hits, +40% to its own." (only beyond ±3 levels, in the gap colour).
3. Sections (`SectionHeader`): **POWERS** (champion/boss powers, warning), **ATTACKS** (one line per skill: "Claw:
   melee · 5 Slashing", "Frostbolt: range 6 · 6 Cold · ready in 1"; damage = core's non-crit prediction **against
   the hero, after the hero's resistances**), **PASSIVES** (warning: "Regenerates 2 every 3 turns", "Thorny: 2 back to
   melee"), **RESISTS** (element-coloured "Cold 40% · Immune to Poison" or "none"), **CONDITIONS** (each in its colour
   with its next tick: "Burn 2: 5 Fire at the start of its next turn."), **BEHAVIOUR** (one sentence per AI behaviour,
   §2.11), **REWARD** ("8 XP (×10: 80) · Gold ×4 · its hoard: 3 items and 120 gold"; summons "none: summoned"),
   BESTIARY (codex, dropped), **LORE** (description + lore, muted).
4. Endings: at the replayed death beat "Slain" shows for 1.0 s, then the window closes; out of view → "Out of
   sight"; removed → "Gone".
- Non-combatants use the same window with **consequence-first** text: item pile "2 items: Long Sword, Gold ×4. Step on
  it to pick everything up (part of the move)."; chest "Closed chest. Opening it takes 1 turn and grants 10 XP." (loot
  never revealed); pillar "Blocks movement and sight."; stairs/exit/stash lines (dropped features).

### 1.8 The tooltip system (one presenter)

`TooltipContent` (builder, 226 lines) → `TooltipPresenter` (timing/ownership/placement, 359) → `TooltipView` (layout,
412) → `TooltipPlacement` (pure placement functions, 369), behind `Overlay.show_tooltip(owner, content, immediate)`,
`hide_tooltip(owner)`, `refresh_tooltip(owner, content)`, `block_tooltips(reason, blocked, world_only)`.

- **Owners**: a Control, an entity view, or a stable key (an entity id int / string). **Owner tokens**: only the owner
  that showed a tooltip can hide it, so a late "mouse exit" never hides another owner's tooltip.
- **Timing**: shows after the delay (Settings: 0.20 / **0.40** default / 0.80 s; clamp 0-5 s) once the pointer stays on
  the owner; **warm sweep**: 0 s when another tooltip hid < 0.30 s ago (sweeping across slots neither flashes nor
  waits); keyboard cursor and look mode: instant. World owners use the same delay, are **suppressed while a replay
  plays** (they would describe the future) and anchor to the entity's *view*, never the simulation. Appearance is
  instant (no fade/slide); the panel is laid out hidden for one frame (rich-text heights arrive a frame late), then
  placed and shown.
- **Placement**: anchored to the owner's rect (**never follows the pointer**), 4-px gap, 4-px margin inside the
  bounds; sides tried in a per-owner order, first that fits wins; never covers its anchor or the rects to avoid (the
  hero's cell, the cursor hint chip's reach); when no side fits it picks the nearest clear spot, else clamps (§2.6).
  Docked windows on narrow canvases inset the frame by 8 px so a 248-px tooltip fits beside the content.
- **Hiding**: pointer leaves / keyboard cursor moves; **any mouse press**; drag start; a context menu or modal opens;
  targeting starts (the target card replaces tooltips); the owner hides or is freed; a Control owner moves (its window
  scrolled/closed) — a world owner that moves is followed; world owners when a replay starts.
- **Refresh**: content is rebuilt in place when the owner's model changes (item used/merged/equipped, cooldown tick,
  condition change); position kept unless the size changes. A slot whose provider has nothing left (emptied) hides its
  tooltip.
- **Shift**: holding Shift shows (a) the **comparison panel** (the equipped item the default equip would replace,
  header strip "EQUIPPED · RIGHT HAND") beside the main panel on the side away from the anchor (else below/above; else
  the main panel slides so neither covers the other or the anchor), and (b) rows marked `shift` (formula lines). The
  presenter polls Shift each frame and rebuilds.
- **Layout** (`TooltipView`): `TipPanel` (8/6/8/6 content margins; placeholder fill = inset at 96 %, Torchlit Stone
  texture = grained `panel_raised` with a `border_hi`-lit 1-px bevel and 2×2 brass corner dots) > column: header
  [icon 32×32 + title (heading font, title colour via self_modulate) + optional suffix (" ×5", muted) + uppercase
  micro subtitle (muted); right-aligned LevelBadge (enemy level) or QualityPip (item quality)];
  then per section a 7-px `TipSeparator` (groove with a centred brass diamond) + optional `SectionHeader` + rows; then
  the description (muted); then the footer (micro, muted, wrapped; first click/key on line 1, the rest on line 2).
  Row kinds: text (colour + optional inline 14-px stat icon), parts (one line of differently coloured parts), bar
  (120×5 mini HP bar + text), chips (condition chips). Width = widest line, **96-248 px**, wraps at **232**; text is
  BBCode-escaped (content names cannot inject markup).
- **Formatting** (`UiFormat`): integers without ".0", at most one decimal ("7.2", "16.6%"); damage/heal rounded half up,
  non-zero below 0.5 → "<1"; HP shown as ceil while alive (never 0 for the living); "1 turn"/"2 turns"; signed deltas
  success/danger; "+4 Attack" flat, "+20% Strength" additive, "×1.2 Strength" multiplicative; ASCII "-" for minus, "×"
  for times, " · " separator, " » " for "becomes", "…".
- **Colour coding** (the user's request, DECISIONS UL3: "fire resistance needs to be written in red"): a line about a
  stat takes that stat's colour and 14-px icon (`UiPalette.STATS`, `StatIcons`), a line about an element its element
  text colour and icon, a passive the colour of what it touches; losses stay `danger`.

### 1.9 Tooltip templates

**Item** (`scripts/ui/tooltips/item_tooltips.gd`, 729 lines; UI_DESIGN §5.6.1, §19.2, §34.7, §40.3):
1. Header: icon; title = full item name in its **rarity colour** (+ " ×N" muted for stacks); QualityPip numeral at the
   right (none for Basic); subtitle "UNCOMMON SWORD · RIGHT HAND" / "RARE STAFF · EITHER HAND" / "COMMON POTION ·
   STACK 2/3".
2. Effects (facet order): weapon line "Strength weapon" (muted) or "Scaling: STR A · DEX D" (graded weapons); stat
   grants "+4 Attack" in the stat's colour with its icon (negatives danger); requirement rows "Requires Strength 27"
   (muted when met, danger + "(you have 22)" when not); "Basic attack: Sword Strike" (`tip_skill`) + detail "6
   Slashing · crit 5%" in the element colour; "Grants: Fireball" + "10 Fire in a 3×3 blast · range 6 · 5 MP" with the
   **hero's live damage**; passives (own line e.g. "Resist Fire 20%" in fire red, else "Passive: Gold Fire Ward" +
   description); **PROPERTIES** block for rolled items (affixes: "Sharp: +3 Attack", special ones in `tip_passive`);
   **LEGENDARY** block (gold) for legendary powers. Consumables: use line in `tip_use` ("Drink: heals 15 HP (you would
   gain 6)", "Read: casts Fireball · uses up the scroll · no mana · no cooldown", "Read: teaches Heal"), refusals in
   danger ("Already at full health.", "You already know Heal.", "Nothing to refund.").
3. **CAN'T EQUIP: Requires Strength 27.** (danger) replaces **IF EQUIPPED** when the wearer fails a requirement.
   IF EQUIPPED (code: header alone, DECISIONS UL21) lists every value that changes from `RunQueries.equip_preview`:
   "Attack  4 » 8  +4" (delta coloured), "Max Health  30 » 42  +12  (heals 12)", "Basic hit  12 » 17  +5", "Fireball:
   gained" (success) / "Fireball: lost" (danger); "No change." when nothing does.
4. Description (muted). 5. Footer by surface: bag "DOUBLE-CLICK/ENTER: EQUIP (1 TURN)" / "RIGHT-CLICK: MORE · SHIFT:
   COMPARE"; paperdoll "DOUBLE-CLICK/ENTER: TAKE OFF (1 TURN) · DRAG: MOVE"; hotbar "9: DRINK (1 TURN) · DRAG OFF THE
   BAR: REMOVE"; stash/bag-in-stash "CLICK: TAKE (FREE) · SHIFT+CLICK: SOME"; pile "CLICK: GO THERE AND PICK UP".
   Footers read the **live key bindings**.
- **Floor piles** (DECISIONS UL17, the user's words: "we should be able to read the entire item description just like
  if we were previewing it on the player's bag"): a pile's tooltip is its rarest non-currency item's full tooltip
  (Shift compares), then "ALSO HERE" listing the other stacks in rarity colours, then the click footer.

**Enemy** (`scripts/ui/tooltips/entity_tooltips.gd`, 725 lines; UI_DESIGN §5.6.4, §26.4, §28.4, §34.2). World
hover, look mode, In-view rows and edge arrows all use it; placement WORLD.

```text
+--------------------------------------------+
| Goblin                           [Lv 4]    |  title (text) + LevelBadge in the gap colour ("Lv ??" + skull beyond +10)
| ELITE · HUNTING YOU · 3 CELLS · SUMMONED   |  rank (Strong/Elite/Boss only) · awareness · distance · summoned
|--------------------------------------------|
| BOSS · VAMPIRIC · MIGHTY                   |  champion/boss line (danger) + one power line each (warning)
| [#########-------]  9/14                   |  120x5 mini HP bar + current/max
| Far beyond you.                            |  only for "Lv ??" (danger)
| Can hit you for 5 next turn (Claw).        |  threat line (danger; or muted "Can't reach you next turn." /
|                                            |    "Hasn't noticed you." / "Has lost track of you.")
| Claw: melee · 5 Slashing                   |  one line per attack, damage predicted against the hero,
| Frostbolt: range 6 · 6 Cold · ready in 1   |    live cooldown
| Regenerates 2 every 3 turns                |  innate passives (warning)
| Resists: Cold 40% · Immune to Poison       |  element-coloured parts, or "Resists nothing." (muted)
| [BURN 2] [WEAKENED 1]                      |  condition chips, newest first
|--------------------------------------------|
| CLICK: TRAVEL AND ATTACK                   |  adjacent: "CLICK: ATTACK (1 TURN)"
| RIGHT-CLICK: MORE · V: DETAILS             |  + "ITS HOARD DROPS WHEN IT DIES" for a champion/boss
+--------------------------------------------+
```

The hero's own tooltip: name, "YOU", HP bar, condition chips. In-view rows and edge arrows show the **replayed** HP and
their own footers ("CLICK: LOOK · DOUBLE-CLICK: DETAILS" / "RIGHT-CLICK: LOOK · INSPECT · AIM"; arrows "CLICK: LOOK").
Hovering an enemy also shows its world HP bar, a 1-px silhouette outline, and its **threat zone** (the cells it can
hit next turn, filled `threat`).

**Skill** (`scripts/ui/tooltips/skill_tooltips.gd`, 627 lines; UI_DESIGN §5.6.2, §29.3, §34.8): title in the element
colour of its first damage effect; subtitle element · targeting ("SELF", "AIMED TARGET", "AIMED BLAST", "MELEE") ·
source ("STARTING", "LEARNED", the granting item); shape line ("Line · 6 cells", "Cone · radius 3"); effect lines with
live numbers styled by element/heal/condition ("10 Fire to each enemy in a 3×3 area.", "Applies Burn ×2."); "Scales
with Intellect (+27%)" (muted); crit line "Crit 16.6%: 20."; Shift formula "8 base × (1 + 27% Intellect) = 10.2"
(dim, Shift only); cost "5 MP · cooldown 2 turns · range 6"; requirement; "Needs line of sight."; readiness (live):
"Ready." (success) / "Cooldown: 1 turn left." (warning) / "Not enough mana: 3 of 5 (+1 in 2 turns)." (danger) /
"Unavailable: equip the Fire Staff." (dim) / the core's refusal ("Already at full health."); description; footer
("1 OR CLICK: AIM · AGAIN: CAST · DRAG: MOVE ON THE BAR"; self skills "1 OR CLICK: CAST (1 TURN)").

**Condition** (`scripts/ui/tooltips/condition_tooltips.gd`, 239 lines; §5.6.3): title in the condition colour + icon;
subtitle "2 STACKS · LOSES 1 PER TURN" or "PERMANENT"; exact effect with the core's tick numbers ("Takes 2 Fire per
stack at the start of each turn (+27% from your Intellect): 5 its next turn, 8 in all."); "From: your Fireball." /
"From: the Goblin's Venom Sting."; on an enemy the text says "its turn".

**Stat** (`scripts/ui/tooltips/stat_tooltips.gd`, 911 lines; §5.6.5, §29.1): "Strength 7.2" / ATTRIBUTE or DERIVED;
breakdown "5 base +2 Dwarf +3 Warrior +2 allocated = 12"; one line per modifier source ("×1.2 from Ironweave Vest
(+20%)", "+3 from Fire Staff"); rule "Each point: ..."; "Now: ..."; "Planned: ..." when pending points change it;
footer "LEFT/RIGHT: PLAN · ENTER: APPLY".

**HUD elements** (`scripts/ui/hud/hud_tooltips.gd`, 606 lines; §5.6.6): e.g. HP bar "Health 24/30. No natural
regeneration..." + "If you wait: Goblin 5, Giant Rat 3, Burn 2 = up to 10."; MP "You regain 3.75 every 10 turns: next
point in 2 turns."; XP "45 of 132 XP to level 4."; Level "1 attribute point to spend: press C."; empty slot "Slot 4 is
empty. Drag a skill (Skills, S) or a usable item (Bag, I) here, or press Ctrl+4 on one."; threat chip "Can hit you for
5 next turn with Claw, if it stays where it is."; command buttons "Bag (I)" etc.

**Features** (§5.6.7): chest "Chest" / "Opening it takes 1 turn and grants 10 XP."; corpse "Corpse of a Goblin";
pillar "Blocks movement and sight."; empty paperdoll slot "Head: empty" / "Accepts helmets and hats."; empty bag slot:
none.

### 1.10 Context menus, dialogs, prompts, toasts, tips, level-up

- **Context menus** (`context_menu.gd`, 489): custom (not `PopupMenu`), itself a full-rect catcher that **consumes
  the dismissing click**; rows 19 px: label left, hint right ("1 TURN", "FREE", "DEL", or a disabled reason "BAG FULL"
  in dim); default entry in accent; separators; submenus ("Put on hotbar ▸") open right on hover/Right. Width 140-260;
  opens at the pointer (right-click) or beside the cursor's slot (Shift+Enter/Menu key); flips; 4 px inside the
  canvas; hides tooltips; closes on Esc, outside press, an entry running, its owner closing or its subject changing.
  Entry table in §2.12.
- **Dialogs** (`dialog_spec.gd` + `game_dialog.gd`): `DialogPanel` 320 wide (danger variant for destructive ones),
  centred in the map area; title, body lines (tones), buttons right-aligned (secondary first, primary last, 8-px gap,
  21 tall); Esc = cancel button, Enter = focused button, Space never confirms (removed from `ui_accept`); **misinput
  guard**: Enter and mouse presses ignored for **0.25 s** after opening; **hold-to-confirm** (1.0 s, fill grows in
  danger) for destructive confirms; busy state (spinner, inline errors, stays open). Pop: fade 0.08 s + SNAP from 4
  px; scrim fades 0.10 s (void 70 %; dark 85 %).
- **Escape menu** (Esc when nothing else closes): Resume (Esc) · Help and controls (F1) · Settings (S) · Abandon run
  (A, danger). Stacked modals: Help/Settings/confirm open above it and return to it.
- **Verb prompts** (keyboard fast path): q drink/eat, r read, a apply, w wear/wield, t take off, d drop → a 260-wide
  list of matching items (letter key cap, icon, name, summary; refused rows dimmed with the reason); choose by letter,
  Up/Down+Enter or click; the verb key again = the default ("q q" drinks the first item that heals and would succeed);
  "You have nothing to drink." when nothing matches.
- **Quantity picker** (240 wide): drop/split/take/deposit of stacks; default all (half for split); digits type, Up/Down
  ±1, PgUp/PgDn ±10, Home 1, End all/max.
- **Direction prompt**: `e` with two or more interactables in reach outlines them and waits for a direction.
- **Toasts** (`toast_stack.gd`): max 3 visible, newest at the bottom, 120-360 wide, 3-px kind stripe (info, success,
  warning, danger, tip, system); identical toasts merge "×2" and restart their timer; rise 6 px BACK-out over 0.12 s,
  fade 0.30 s; durations §2.8; mouse-transparent. Every refused command except plain movement → warning toast + log
  line + shake of the control that asked.
- **Tips** (`hud/tips.gd`): one-time per device (Settings → Show tips / Reset tips), one at a time 3 s apart, only at
  idle, never over a modal (paused, resumed ≥ 1.5 s). Ten triggers (first run, first hostile in view, first targeting,
  first pickup, first window taking the arrows, first stairs, low health ≤ 25 %, ...).
- **Level-up** (UI_DESIGN §4.22), all on the replayed beat that crosses the level: XP bar fills to 100 % (0.30 s),
  flashes white twice (2 × 0.10 s), drops to the new progress; "Level 4!" (Jersey 37, xp colour) rises 24 px over the
  hero in 1.4 s; the sidebar level line flashes xp 0.4 s and hops 3 px; Stats button gets "+1"; success toast "Level 4!
  You have 1 attribute point: press C to spend it."; log "You reach level 4. (+1 attribute point)". Nothing stops the
  game (no modal); HP/MP not refilled.

### 1.11 Input model

- **One router** (`scripts/ui/play/input_router.gd`, 562) with fixed priorities; each event handled once (UI_DESIGN
  §6.7): 1 modal → 2 context menu → 3 drag → 4 targeting → 5 look mode → 6 travel/run/rest (any key stops) → 7 buffered
  command (Esc clears it) → 8 focused window (borrowed keys) → 9 world. Esc: closes the top thing; with nothing open it
  opens the escape menu. Right click: cancels drags and targeting; context menus otherwise.
- **One action gate + one-command buffer** for every source (keys, clicks, hotbar, windows, prompts, menus, drags):
  idle → submit now (refusals explain themselves and cost nothing); replay playing → buffer one command (a newer one
  replaces it; its source shows Queued) and **fast-forward the replay ×2.5**; commands are recorded **as the player
  meant them** from what the screen showed ("attack entity E", never re-interpreted). Free commands (windows, looking,
  tooltips, hotbar edits, bag moves, sorting, allocation) are never gated.
- **Keyboard and mouse are complete and equal** (DECISIONS U1): every action has both paths (Help shows both), keys
  are rebindable (Settings → Controls, 3 keys per action, per-context conflicts, key names from the current layout).
- Travel: click a distant explored cell/entity → walks one step per round along a previewed path, stops when a hostile
  comes into view, the hero is hurt, an item comes into view (setting), or any input. Hold a move key to walk; Shift/
  Ctrl + move = run; Shift+R rests (stops at full mana, 100 rounds, a hostile in view, damage).

### 1.12 Cursors, hint chip and world hover

- **Hardware cursors** (`ui_cursors.gd`, `ui/skin/cursors/*.png`): 16×16 art scaled ×f by nearest filtering; over the
  map the ARROW shape's image is swapped per hovered cell: arrow, hand, move (boot), attack (sword; alternates with a
  bright **KILL** frame every 0.4 s when the click would kill), interact (open hand), pickup, descend, exit, look (eye),
  blocked (red X), target / target_invalid (crosshair), grab, drop_ok, no_drop, busy (hourglass), text (I-beam), plus
  `arrow_pressed` (1 px down-right while a button is held). Hotspots §2.13.
- **Hint chip** (Cursor layer, pointer + (12, 12), flips near edges): what a left click does on the hovered cell:
  "TRAVEL 7", "ATTACK 12", "ATTACK · KILL", "ATTACK · 3 STEPS", "OPEN", "PICK UP · 4 STEPS", "NO PATH", "BLOCKED",
  "NO DIAGONAL", "LOOK"; while aiming "CAST -10", "KILL", "OUT OF RANGE", "NO SIGHT", "NO TARGET". Recomputed only when
  the hovered cell changes; hidden during replays, drags, modals, over windows and the sidebar.
- **World hover**: cell sprite (green = move/travel, red = attack/blocked, info-tinted = interact), path preview for
  distant cells (danger-tinted through threatened cells), 1-px silhouette outline (`text`; aim = `accent`), the enemy's
  HP bar and threat zone, the world tooltip after the delay, a hovered **item pile lifts 1 px** (HOP spring, world
  clock), and a **click ripple** (a 1-px brass ring growing 6 → 19 px over 0.25 s from the clicked cell; danger when
  refused at once).

### 1.13 UI juice (springs and motion)

- **Springs** (`scripts/ui/framework/ui_spring.gd`, 421; DECISIONS MJ6; UI_DESIGN §33.2): a damped spring per drawn
  item and channel, `x'' = −k(x − target) − c·x'`, k = (2πf)², c = 2ζ·2πf, semi-implicit Euler in fixed 1/240-s steps
  (frame-rate independent), **drawn offset rounded to whole canvas pixels**. Presets SNAP / HOP / KNOCK / BOUNCE
  (§2.9). A kick adds velocity (two quick hits knock harder) capped at 300 px/s; ≤ 64 live springs; a spring at rest
  is dropped (a hover held at −1 costs nothing). UI springs run on the screen clock; world springs on the replay clock
  (held by the hit-stop, ×1.5 at Fast speed, off at Instant).
- **Where springs go**: item icons on hover (bag, stash, paperdoll, hotbar, goods tiles) lift with HOP (0 −1 −2 −2 −1,
  held at −1) over a 1-px shadow + **one glint sweep (0.35 s)**; a slot taking a drop KNOCKs 2 px; a used hotbar slot
  knocks its icon 2 px; a cooldown's end hops the icon with the white ping; HUD command buttons' lines lift on hover;
  key caps lift on hover; the main menu pointer slides in (SNAP from 4 px left); the Bag button knocks as an item lands;
  the gold number hops as its count starts; the level line hops 3 px on level-up; the HP bar is knocked by the share
  lost; enemy bars knock 1 px (crit 2); hit numbers hop (crit stronger); the defender recoils (KNOCK 2 px, crit 3);
  windows open and dialogs pop (SNAP from 4 px); tab pages slide (SNAP from 6 px).
- **Rules** (§33.1): motion moves **only the drawing** (a visual offset via RenderingServer), never a click target, and
  never waits for input; **no scaling** (at 32-px art and integer scale a ×1.06 scale would double a texel row); only
  motions of 3 px or more visibly overshoot; every effect has an off switch.
- **Other motion** (§32.6, §8.4): buttons' content 1 px down while held; toasts rise 6 px BACK-out; floor banner
  letters reveal left to right over 0.3 s; counters count up 0.3-0.8 s (QUAD out) with pitched `ui_count_tick`s;
  **flights to the HUD**: coins (3-12 by gold: 2 + ⌈√gold⌉) to the gold row, XP orbs (3-8) to the XP bar, a picked-up
  item's 16×16 icon to the Bag button, 0.35-0.55 s on a curve, 0.03 s apart, the target counts up/bumps on landing;
  rarity **glint** (1-px diagonal sweep every 3 s on Rare/Epic icons, 1.5 s on Legendary); screen wipes (Bayer dither)
  for scene changes; low-HP vignette breathing with the heartbeat.
- **Staged openings** (`ui_opening.gd`, 695; §33.3): complex menus/windows open in stages — the frame (fade 0.08 s,
  SNAP from 4 px), then sections from 0.04 s, 0.03 s apart, rows 0.02 s apart; nothing starts after 0.20 s (menus) /
  0.10 s (dungeon windows); settled by 0.35 / 0.25 s; ≤ 40 parts; the first key/click/wheel finishes it. The map
  overlay "unrolls" from the hero with a Bayer wipe over 0.25 s.
- **Settings**: Interface motion Off / Calm (ζ = 1, half kicks, no stagger) / **Full** (default); Reduce flashing
  (static pulses, no white flashes, no glints); Particles Off/Reduced/Full; Screen shake Off/Gentle/Full.
- **UI sounds** (`ui_sounds.gd`): the Overlay dresses every button/tab/field the tree adds: `ui_hover` (−20 dB, 0.06 s
  cooldown) on hover or keyboard focus, `ui_click`, `ui_tab`, `ui_toggle_on/off`, `ui_type`; plus `ui_open`,
  `ui_close`, `ui_select`, `ui_confirm`, `ui_cancel`, `ui_error` (every rejection), `ui_drag`, `ui_drop`, `ui_equip`,
  `ui_coin`, `ui_buy`, `ui_sell`, `ui_count_tick`, `ui_stamp`, `ui_unfold`, `toast`, `level_up`, `pickup`.

### 1.14 Theme, skin and fonts

- **One Theme** (`ui/theme/game_theme.tres`, generated, 327 KB, **208 type variations**); code only sets
  `theme_type_variation` and reads theme items — no per-node colour/font/stylebox overrides, no colour literals
  outside `UiPalette` (DECISIONS U8). Data colours (rarity, element, condition) reach white-drawn parts via
  `self_modulate` or font colour.
- **Skin "Torchlit Stone"** (milestone 18, chosen by the user from three mockups): carved grey stone frames with a
  1-px bevel, brass rivets/end caps/diamonds, fine stone grain, parchment text, gold accent for focus and selection;
  296 PNG textures under `ui/skin/styles/<Variation>/<item>.png`, painted at 1× by `tools/theme/stone_painter.gd`
  (1,655 lines) from recipes, mapped to `StyleBoxTexture`s with 9-slice margins by `tools/build_theme.gd` +
  `tools/theme/theme_recipes.gd`; a pixel artist can hand-finish any texture. Three reskin routes: colours only
  (`ui_palette.gd`), textures by name, or new recipes. `tools/ui_gallery.tscn` shows every variation in every state.
- **Fonts** (OFL, `assets/fonts/`): `body` = **Pixeloid Sans 9** (FontVariation +2/+2 → 15-px line; chosen because
  the user found "5" and "8" unreadable in Pixelify Sans), `micro` = Silkscreen 8 (uppercase captions, key caps,
  footers), `micro_bold` = Silkscreen Bold 8 (titles, headers, chips), `micro_bold_2x` = Silkscreen Bold 16,
  `heading` = Jersey 10 at 19, `title` = Jersey 10 at 37, `display` = Jersey 10 at 56. Imported without antialiasing,
  hinting or oversampling; only pixel-exact sizes are used; 1-px outlines need `outline_size` 3 (Pixeloid 9, Jersey
  19/37) or 2 (Silkscreen 8/16). The fonts lack arrows, checks, stars, hearts, skulls: those come from the 8×8
  `UiGlyphs` atlas (`ui/skin/ui_glyphs.png`), tinted. A string-lint test rejects glyphs a font lacks.
- **Stat icons**: 27 PixelLab-made 14×14 icons in `assets/icons/stats/` (attack, the 5 attributes, max health/mana,
  spell power, armour, evasion, crit, crit damage, mana/HP regen, sneak, gold find, 7 elements, gold, scrap,
  resist-all), drawn inline in rich text (`[img=bottom,bottom]`).

### 1.15 Menus (scripts/ui/menu/**) relevant to BE's flow

- Menu screens use Godot focus (explicit neighbours, 1-px accent ring), side margin 48 px (≥ 960 wide) else 32,
  regular/compact y values, centred blocks on wider canvases, cross-fade 0.12 s between screens, staged openings,
  toasts above the bottom button row.
- **Character creation** (`character_create_screen.gd`, 942): a class card with a row of 36×36 class buttons, the
  class name, its blurb and a bonus line ("STR +2 · VIT +3 · ATK +6 · +2.5 HP a level"), the kit (item thumbs and
  skill rows with tooltips); a 4× preview doll with "HP 69 · MP 16" / "STR 8 DEX 6 INT 6 WIL 6 VIT 9". The closest DD
  template for BE's **Character Selection** (add a difficulty line).
- **Settings** (`settings_screen.gd`, 878 + `controls_panel.gd`, 610 + `setting_row.gd`): Video, Audio, Interface,
  Gameplay, Controls tabs; 21-px rows; applied at once; per device (`user://settings.cfg`).
- **Help** (F1 or ?): KEYS tab generated from the live InputMap, MOUSE tab of gesture sentences.
- **Run summary** (`run_summary_screen.gd`, 1,440): headline (ESCAPED/YOU DIED/RUN ABANDONED), THE RUN card (turns,
  kills, XP, level-ups), FOUND (up to 12 icons, rarest first), DEATH RECAP (killing blow + last 3 hits); lines appear
  0.12 s apart, numbers count up, records stamp in, any key skips.

### 1.16 DyingHero contrast (hover springs and tooltips)

- DH uses AllIn1SpringsToolkit `TransformSpringComponent`s (position/scale/rotation springs with force + drag):
  `DH:Scripts/Map/MapElementSprings.cs` — on mouse enter a map element's **background gets a rotation velocity kick of
  ±0.8** (sign = which side of the element the cursor entered from) and its **icon a scale velocity kick of −3**
  (squash, then spring back); springs in `DH:Prefabs/MapElements/MapElement.prefab`: icon position 800/40, scale
  150/10, rotation 600/16 (force/drag); background scale 150/10, rotation 150/10.
- `DH:Scripts/UI/Artifacts/ArtifactSlotUI.cs`: hover → target scale **1.2** + rotation kick 0.5; exit → scale 1.0
  (`ArtifactSlot.prefab`: scale spring 300/10, rotation 150/10).
- `DH:Scripts/UI/Tooltip/*`: header + body text only; shown after a **0.2 s** delay (DOTween DelayedCall), fades in/out
  0.2 s, **follows the mouse** with pivot = mouse/screen (flips toward the screen centre), pops with a scale velocity
  kick +3 on enable. Sources: map icons, the player skill, artifacts, static texts.
- Contrast: DD = anchored, structured, live, keyboard-reachable tooltips and pixel-offset springs; DH = cursor-
  following text tooltips and scale/rotation springs that read as "bouncy". BE's brief asks for DH's hover feel on
  top of DD's systems (§5.3).

---

## 2. Data & numbers

### 2.1 Canvas, factor and visible map (UI_DESIGN §2.1, §3.2; `scripts/game/display_scale.gd`)

| Physical window | f | Canvas | Map area (W−240) in 32-px cells |
|---|---|---|---|
| 1920×1080 | 2 | 960×540 | 720×540 = 22.5 × 16.9 |
| 1920×1009 (maximised, default start) | 2 | 960×504 | 22.5 × 15.75 |
| 1600×900 | 2 | 800×450 (minimum layout) | 17.5 × 14.1 |
| 1440×900 | 1 | 1440×900 | 37.5 × 28.1 |
| 1366×768, 1280×720 | 1 | same | (small text) |
| 2560×1440 | 3 | 853×480 | 19.2 × 15 |
| 3440×1440 | 3 | 1146×480 | 28.3 × 15 |
| 3840×2160 | 4 | 960×540 | 22.5 × 16.9 |

Constants: `BASE_SIZE (960, 540)`, `MIN_LOGICAL_SIZE (800, 450)`, `SETTLE_FRAMES 2`, `MAX_SETTLE_FRAMES 30`,
`Settings.MAX_UI_SCALE 8`; OS minimum window 800×450 physical.

### 2.2 Overlay and layers (`scripts/ui/framework/overlay.gd`)

`LAYER_TOOLTIPS 30`, `LAYER_MENUS 40`, `LAYER_MODAL 50`, `LAYER_TOASTS 60`, `LAYER_CURSOR 70`, `SCRIM_FADE 0.10 s`;
HUD 10, flights 11, windows 20, curtain 25 (UI_DESIGN §2.4). Overlay API: `show_tooltip/hide_tooltip/refresh_tooltip/
hide_all_tooltips/block_tooltips/is_tooltip_owner`, `context_menu(at, entries, owner, select_default)/
close_context_menu`, `push_modal(control, scrim, centered, scrim_rect)/pop_modal/dialog(spec)/quantity_picker`,
`toast(text, tone)/set_toast_region/clear_toasts`, `set_world_cursor(kind, kill)/show_hint/hide_hint`,
`begin_drag_ghost/end_drag_ghost/drags_allowed/block_drags/drag_was_cancelled`, `handle_input/owns_input/reset`,
signals `modal_changed(top)`, `context_menu_closed`. The Overlay also hooks `SceneTree.node_added` to dress every
separator (`RuleOrnament`), every button/tab/field with sounds (`UiSounds`) and every Button with the 1-px press
(`UiMotion.press`).

### 2.3 Sidebar rects (canvas; x0 = W − 240; `scripts/ui/hud/sidebar.gd`, UI_DESIGN §3.3)

| # | Element | Rect | Notes |
|---|---|---|---|
| S1 | Name | (x0+8, 8, 132, 15) | ellipsis |
| S2 | Level + badge | (x0+8, 23, 132, 15) | badge 57×13 |
| S3 | Dungeon | (x0+8, 38, 132, 15) | dropped in BE |
| S4 | Floor · biome | (x0+8, 53, 132, 15) | BE: region/biome |
| S5 | Mode badge + date/seed | (x0+8, 68, 132, 15) | dropped in BE |
| S6 | Gold · Turn | (x0+8, 83, 132, 15) | |
| S7 | Minimap | (x0+146, 8, 86, 86) | 84×84 drawing area |
| S8 | HP bar | (x0+8, 104, 224, 15) | |
| S9 | MP bar | (x0+8, 122, 224, 15) | |
| S10 | Regen strip | (x0+8, 138, 224, 2) | |
| S11 | XP bar | (x0+8, 143, 224, 13) | |
| S12 | Conditions | (x0+8, 161, 224, 13) | chips 4 px apart |
| (party) | Party block | y 178 | guild, dropped |
| S13 | Hotbar 1-5 | (x0+8+46k, 180, 40, 40), k 0-4 | `HOTBAR_Y 180`, `SLOT_PITCH 46` |
| S14 | Hotbar 6-9 + Wait | (x0+8+46k, 226, 40, 40); Wait (x0+192, 226) | `ROW_TWO_Y 46`, `WAIT_POSITION (184, 46)` |
| S15 | Caption / cast panel | (x0+8, 270, 224, 15) / (…, 224, 64) | |
| S16 | In-view list | (x0+8, Yv, 224, 13 + 16n) | Yv 289 (338 aiming) |
| S17 | Log | (x0+8, Yl, 224, H − 42 − Yl) | Yl = Yv + (n > 0 ? 13 + 16n + 4 : 0); hidden < 21 px |
| S18 | Commands | (x0+8+46k, H − 36, 40, 28) | badges at y −8 |

Log height: H 450 → 7 lines (4 with 2 In-view rows); H 540 → 13 lines (8 with 4 rows); 1280×720 → 25 lines.

### 2.4 HUD constants

| Constant | Value | File |
|---|---|---|
| `SIDEBAR_WIDTH` | 240 | `hud/hud.gd` |
| feature chip bottom / toast bottom (chip) / toast bottom (no chip) | 8 / 37 / 16 | `hud.gd` |
| `TOAST_MIN_FREE` (toast centred in free rect when ≥) | 136 px | `hud.gd` |
| In-view header / row / width | 13 / 16 / 224 | `hud/in_view_list.gd` |
| In-view caps compact/regular/tall | 2 / 4 / 6 | same |
| Log: shown lines, older-round alpha, line height, wheel lines, "+" size, wrap reserve | 150, 0.65, 15, 3, 13, 11 px (wrap 205) | `hud/sidebar_log.gd` |
| MessageLog: kept lines / merge window | 500 / 3 | `hud/message_log.gd` |
| Edge arrows: max, size, inset, chip gap | 6, 10×10, 6 px, 2 px | `hud/edge_arrows.gd` |
| Target card max width / gap | 200 / 4 | `hud/target_card.gd` |
| Heartbeat: low / critical / intervals | 25 % / 10 % / 0.9 s / 0.6 s | `hud/heartbeat_loop.gd` |
| Tips: gap / resume minimum / low-health | 3.0 s / 1.5 s / 25 % | `hud/tips.gd` |
| Command buttons: pitch / badge y | 46 / −8 | `hud/command_buttons.gd` |
| Minimap ping | 0.6 s growth (ring 3 → 9 px), 2 times | `hud/minimap.gd` |
| Floor banner | width min(480, free − 16), height 90/105, y 72, in 0.20 / hold 1.20 / out 0.40 s | `hud/floor_banner.gd` |
| HP bar heavy-hit share | 0.25 | `hud/player_vitals.gd` |
| ValueBar: ghost hold/drain, grow, XP fill, cost blink, low pulse, low fraction, text inset | 0.20/0.40, 0.20, 0.30, 0.5, 0.8, 0.25, 4 px | `framework/value_bar.gd` |

### 2.5 Window numbers

| Item | Value |
|---|---|
| Title bar / tab bar / close / footer / title line | 16 / 20 / 12×12 / 11 / 11 px (`GameWindow`) |
| Chrome | 26 top + 10 bottom with title bar (content = h − 36); 30 + 10 with tabs (h − 40); 10 per side (content = w − 20) |
| Open / close | fade 0.08 s + SNAP 4 px / picture fade 0.06 s + sink 2 px; quick reopen 1.5 s |
| Docks | `SAFE_INSET 8`, `MIN_FREE_WIDTH 80` (`window_docks.gd`); free rect x from left_w + 16 to MapW − right_w − 16 |
| Character window | 396×412 (Bag/Stats/Skills), 484×412 (Stash); rect (MapW − 404, 8, …); content 376×372 |
| Inspect | (8, 8, 200, min(H − 16, 412)); text width 172; portrait 64 (well 68); ending 1.0 s; scroll 15 px/line |
| Messages | (8, 8, 280, H − 16) |
| Bag layout (content-relative) | paperdoll x 0 and 140, rows y 25 + 38k; doll (40, 71, 96, 96); bag grid (188, 25, 188, 188) pitch 38; caption (0, 221, 376, 30); stat list (0, 257, 376, 60) rows 15 px, columns x 0 / 188; stash strip (0, 323, 376, 21); try-on alpha 0.6; dim 0.4 |
| Stats layout | attribute rows y 46 + 22k (k 0-4); DERIVED y 160, rows 175 + 14k (k 0-6); RESISTS y 278 / line 292; ACTIVE y 308, lines 322 + 13k (2 max); respec y 348; steppers 16×16 at x 116 / 134; effect from x 156; [+] pulse 0.4 s |
| Skills layout | basic row (0, 17, 376, 34); list (0, 76, 376, 280) of 34-px rows (8 visible) |
| Map overlay | pitch k = clamp(floor(min(MapW − 176, H − 64) / max(map_w, map_h)), 4, 16); panel (k·w + 176) × (k·h + 64); legend 148 px; Shift steps 5 cells; unroll 0.25 s |
| Staged opening (`ui_opening.gd`) | fade 0.08, rise 4, first section 0.04, section gap 0.03, row gap 0.02, cap 0.20 (menu) / 0.10 (window), settled 0.35 / 0.25, bounce 6 px, max 40 parts |

### 2.6 Tooltip constants and placement (`framework/tooltip_*.gd`)

| Constant | Value |
|---|---|
| `TooltipView.MIN_WIDTH / MAX_WIDTH / WRAP_WIDTH` | 96 / 248 / 232 px |
| Icon / icon gap / bar row | 32×32 / 4 px / 120×5 mini HP bar |
| `TipPanel` content margins | 8 / 6 / 8 / 6; placeholder fill inset at 96 % (`UiPalette.TIP_BG` #0F0D12F5), skinned by the Torchlit Stone texture |
| `TooltipPresenter.WARM_SECONDS` | 0.30 s |
| `TooltipPresenter.WORLD_CELL` | 32 px (anchor of a world owner without a rect) |
| Delay setting | Short 0.20 / **Normal 0.40** / Long 0.80 s (clamp 0-5) |
| Layout frames before showing | 1 (+1 settle frame after a refresh shows the comparison) |
| `TooltipPlacement.GAP / MARGIN` | 4 / 4 px |
| Narrow-canvas frame inset | 8 px when neither side of a window has 248 + 4 + 4 px |

| Placement kind (`TooltipContent.Placement`) | Sides tried, in order |
|---|---|
| SIDEBAR (name, bars, chips, minimap, In-view rows) | left of the sidebar (top-aligned) → below → above |
| HOTBAR | left of the sidebar (top-aligned with the slot) → above → below |
| RIGHT_DOCK (Character window slots/rows) | left of the window → right → below → above |
| LEFT_DOCK (Inspect, Messages) | right of the window → left → below → above |
| WORLD (entities, cells) | right of the cell → left → above → below; bounds = map area; avoid = hero's cell + hint chip reach |
| MENU (default) | right → left → below → above |

With rects to avoid and no side fitting: each fitting side also offers bottom/right-aligned spots, spots slid past
each avoided rect and spots moved away from the anchor past them; the **nearest clear spot** (whole-pixel rect
distance) wins; else clamp (first spot missing the avoid rects and the anchor). Comparison: beside the main panel away
from the anchor → below → above → main panel slides vertically (least move) so both fit; a wider comparison under a
main panel standing left of its anchor aligns to the main panel's right edge.

`TooltipContent` fields: `icon, title, title_color, title_suffix, title_suffix_color, subtitle, sections[{header,
rows}], description, footer, placement, anchor_rect, frame_rect, bounds_rect, avoid_rects, compare, compare_header,
title_level, title_level_tone, title_quality`; row kinds `text, parts, bar, chips` (+ `shift` flag, `icon` name);
builder methods `titled, with_title_suffix, section, row, styled_row, row_parts, bar_row, chips_row,
with_level_badge, with_quality_pip, described, with_footer, placed, compared_with`.

### 2.7 Motion and timing table (UI_DESIGN §8.4 as amended by §32.6, §33.2; code)

| Element | Value |
|---|---|
| Tooltip | delay 0.40 s; 0 s within 0.30 s of the last hide; keyboard instant; appears/hides instantly |
| Window | open fade 0.08 s + SNAP from 4 px; close picture fade 0.06 s + sink 2 px |
| Modal | scrim fade 0.10 s; dialog fade 0.08 s + SNAP from 4 px |
| Context menu | instant |
| Toast | in 0.12 s (6-px rise, BACK out, 1-px overshoot), hold per kind, out 0.30 s |
| Floor banner | 0.20 in / 1.20 hold / 0.40 out; letters reveal over 0.3 s |
| Rejected shake | ±2 px horizontal, 4 half-cycles × 0.04 s = 0.16 s (`UiMotion.SHAKE_PIXELS 2`, `SHAKE_STEP 0.04`) |
| Cooldown ready ping | white frame 0.20 s (`SlotView.PING_SECONDS`) + HOP kick |
| New-skill sparkle | 0.5 s blink for 3.0 s |
| Active slot pulse / aim cursor | 100 ↔ 60 % per 1.0 s / 1.0 ↔ 0.55 per 0.8 s |
| Queued marker | 4 Hz blink |
| HP/MP bars | change at the replayed beat; ghost hold 0.20 + shrink 0.40 (QUAD out); heal grows 0.20 s; XP fill 0.30 s |
| Cost / threat ghosts | blink 100/40 %, period 0.5 s |
| Low-HP pulse | ≤ 25 % HP, period 0.8 s |
| Camera framing | 0.25 s QUAD out; blink 0.20 s |
| Hold to confirm / dialog grace | 1.0 s / 0.25 s |
| Caret / spinner / countdowns | 0.6 s / one dot per 0.15 s / 1.0 s |
| Tab page | SNAP from 6 px (fade 0.08 s) |
| Screen cross-fade | 0.12 s |
| Count-up | 0.3 s + 0.05 s × √rise, max 0.8 s; tick pitch ×1.0 → ×1.4; tick cooldown 0.06 s, −6 dB |
| Flights | 0.35-0.55 s, 0.03 s apart, lift 20 px; coins 2 + ⌈√gold⌉ (3-12); XP orbs 3-8; item icon 16×16 |
| Drag ghost | 85 % alpha, 32-px icon, lift 2 px over 0.06 s, shadow 50 % |
| Glint | 1-px diagonal; every 3.0 s (Rare/Epic), 1.5 s (Legendary); sweep 0.35 s; logo shine every 8 s / 0.9 s |
| Click ripple | ring 6 → 19 px over 0.25 s (QUAD out), thins from 50 % by Bayer order |
| KILL cursor | bright frame alternates every 0.4 s |

### 2.8 Toast kinds (`framework/toast_stack.gd`)

| Tone | Stripe colour | Visible | Use |
|---|---|---|---|
| info | `info` #8FC8FF | 2.5 s | notes |
| success | `success` #7BD66A | 2.5 s | saved, auto-placed skills, level-ups |
| warning | `warning` #F0943C | 2.0 s | rejections, bag full |
| system | `info` | 3.5 s | "Seed copied.", scale changes |
| danger | `danger` #E25544 | 6.0 s | errors (save failures) |
| tip | `accent` #F2C14E | 5.0 s | one-time tips |

`MAX_VISIBLE 3`, `GAP 4`, `RISE 6`, `IN 0.12`, `OUT 0.30`, width 120-360, stripe 3 px.

### 2.9 Spring presets (`framework/ui_spring.gd`; frames as drawn at 60 fps, px)

| Preset | f (Hz) | ζ | Use | Frames |
|---|---|---|---|---|
| SNAP | 10 | 0.45 | sliding into place (windows, dialogs, tabs, menu pointer) | from 4: 4 2 0 −1 0 (0.15 s); from 6: 6 3 0 −1 −1 0 |
| HOP | 7 | 0.40 | hovers: 90 px/s kick toward a 1-px lift | 0 −1 −2 −2 −1, held −1 (0.12 s) |
| KNOCK | 9 | 0.35 | blows and drops: kicks 90 / 180 / 300 px/s = 1 / 2 / 3 px | 1: 0 1 1 0; 2: 0 2 1 0; 3: 0 3 2 1 −1 −1 0 (0.20 s) |
| BOUNCE | 7 | 0.35 | arrivals from 6-8 px | from 8: 8 6 2 −1 −2 −2 −1 0 1 1 0 (0.28 s) |

`HOP_LIFT 1`, `HOP_LIFT_KICK 90`, `HOP_KICK 150` (0 −2 −2 −1 0), `HOP_KICK_STRONG 300` (0 −3 −3 −2 −1 0 1 1 0),
`KNOCK_KICKS [0, 90, 180, 300]`, `MAX_KICK 300`, `MAX_LIVE 64`, `STEP 1/240 s`, rest when |d| + |v + ζωd|/ω_d <
0.45 px per axis, Calm: ζ = 1 and kicks × 0.5. HP-bar knock (`UiMotion.loss_knock`): share lost ≥ 0.5 → 3 px, ≥ 0.25 →
2, ≥ 0.10 → 1, else 0. Cost measured: ~3 µs per live spring (0.19 ms for 64 at once; a normal frame has 1-3).

### 2.10 Palette (`ui/theme/ui_palette.gd`, Torchlit Stone values = code)

| Token | Hex | Use |
|---|---|---|
| `void` | #0C0B10 | clear colour, scrims (70 % #0C0B10B3 / 85 % #0C0B10D9), unexplored |
| `panel` / `panel_raised` / `panel_hover` | #1B181F / #1D1A22 / #37313F | sidebar & windows / cards & tooltips / hover |
| `inset` | #0F0D12 | wells (log, slots, bar backs) |
| `border` / `border_hi` / `border_lo` / `stone_lo` | #3A3443 / #5B5363 / #07060A / #24202A | frames, lit bevel, outlines, shadowed bevel |
| `brass` / `brass_hi` / `brass_lo` | #B88A3E / #F0CF7C / #6A4719 | rivets, end caps, diamonds |
| `title_text` | #E9C97E | window titles, section headers |
| `text` / `text_muted` / `text_dim` | #EDE4D0 / #A89F92 / #6E665F | parchment text / secondary / disabled |
| `accent` / `accent_bg` / `glow` | #F2C14E / #F2C14E2E / #FF9A3C | focus, cursors, selection, points to spend |
| `success` / `warning` / `danger` / `info` | #7BD66A / #F0943C / #E25544 / #8FC8FF | |
| `hp` / `hp_back` / `hp_ghost` / `hp_threat` | #D8463C / #4A1A1A / #F08A70 / #FFD2C8 | |
| `mana` / `mana_back` / `mana_pip` / `mana_cost` | #4A86E8 / #172748 / #9CC2FF / #C2D7FF | |
| `xp` / `xp_back` | #B693FF / #241F33 | |
| `gold` / `guard` / `heal` | #FFE27A / #66B3FF / #66FF66 | |
| `tip_stat` / `tip_skill` / `tip_passive` / `tip_use` | #9CC9FF / #CDB4FF / #FFCB80 / #9CFF9C | tooltip facet lines |
| `range` / `range_edge` / `threat` | #4D99FF2E / #8FC8FFCC / #FF3B302E | world overlays |
| `fog_seen` / `corpse` | modulate (0.45, 0.43, 0.52) / (0.5, 0.5, 0.55) | |
| `mm_floor` / `mm_floor_lit` / `mm_wall` / `mm_wall_lit` | #2B2838 / #3E3A50 / #575069 / #7A7290 | minimap terrain |
| `mm_player` / `mm_enemy` / `mm_chest` / `mm_item` / `mm_encounter` | #FFFFFF / #E25544 / #FFE27A / #E9E5D9 / #B693FF | minimap markers |
| `gap_trivial` / `gap_easy` / `gap_even` / `gap_hard` / `gap_deadly` | #A89F92 / #7BD66A / #E8DC3C / #F0943C / #E25544 | level-gap colours |
| Literal fills | TIP_BG #0F0D12F5, MENU_BG #15131AFA, TOAST_BG #1B181FF2, CHIP_BG #1B181FEB, HINT_BG #0C0B10D9, KEY_CHIP #0C0B10CC, VEIL #0C0B1099, MANA_VEIL #1727488C, DROP_VALID_BG #7BD66A1F, DROP_INVALID_BG #E255441F, HOLD_FILL #E2554499, PRIMARY_BG #3A3016, DANGER_BG #3B1216 | |

Data colours (content owns them; defaults in `UiPalette`): rarity Common (0.70, 0.70, 0.70) #B2B2B2, Uncommon
(0.30, 0.80, 0.30) #4CCC4C, Rare (0.30, 0.55, 0.95) #4C8CF2, Epic (0.70, 0.35, 0.90) #B259E6, Legendary (1.00, 0.60,
0.10) #FF991A. Element number colours: Slashing #E6E6E6, Fire #FF801A, Cold #80CCFF, Poison #73D94C, Shadow #8C66CC;
element *text* colours (lines about an element): Slashing #D9D4CA, Fire #FF5B3D, Cold #80CCFF, Lightning #FFE24D,
Poison #7BDB55, Shadow #B08CF0, Holy #FFF0A8. Stat line colours: Attack #FF9466, STR #FF7A52, DEX #8EDB6A, INT
#6CC4FF, WIL #B79BFF, VIT #B8E05C, Max Health #FF6B60, Max Mana #8AA8FF, Spell Power #E08CFF, Armour #C9C4BA, Evasion
#CFE6EE, Crit #FFD45C, Crit Damage #FFAE4A, Mana Regen #9CC2FF, HP Regen #8EE08E, Gold Find #FFE27A. Conditions: Burn
#FF801A, Poisoned #73D94C, Weakened #C7A86E, Guarded #66B3FF, Enraged #FF594A, Cursed #B573D9, Stoneskin #A89E8C.
Log/toast tones: combat `text`, danger, loot `gold`, info, progress `xp`, warning, success, tip `accent`, system
`info`. Rarity never shows as a filled tile (name colour + slot frame; optional 1-5 pips setting).

### 2.11 Fonts, sizes and glyph rules (UI_DESIGN §9.4-9.7, §31.4)

| Token | Font, size | Line (asc/desc/line) | Caps | Use |
|---|---|---|---|---|
| `body` | Pixeloid Sans 9 (+2/+2 FontVariation) | 11 / 4 / 15 | 7 px | running text, labels, log, tooltip bodies, buttons (Theme default) |
| `micro` | Silkscreen 8 | 9 / 2 / 11 | 5 px | key caps, captions, footers (uppercase) |
| `micro_bold` | Silkscreen Bold 8 | 9 / 2 / 11 | 5 px | titles, headers, chips, badges |
| `micro_bold_2x` | Silkscreen Bold 16 | 17 / 4 / 21 | 10 px | banner line, IMMUNE/BLOCKED |
| `heading` | Jersey 10 at 19 | 16 / 6 / 22 | 10 px | names, dialog titles, cooldown digits, world numbers |
| `title` | Jersey 10 at 37 | 30 / 10 / 40 | 20 px | screen titles, crits, "Level 4!" |
| `display` | Jersey 10 at 56 | 45 / 15 / 60 | 30 px | logo, summary headline |

Measured: body ≈ 4.9 px/char, digits tabular 6 px (a 216-px line ≈ 44 chars); micro 6 px/char (bold 7). Standard
heights: bars 15, chips/badges/key caps 13, buttons 21, menu rows 19, list rows 34, settings rows 21, In-view rows 16,
title bar 16, tab bar 20. Grid: 4-px unit, 2-px sub-step; panel padding 8; slot gaps 2; corner radius 0; no
anti-aliased or shadowed StyleBoxFlats.

| Sizes | Value |
|---|---|
| Item / equip slots | 36×36 (32×32 icon) |
| Hotbar & Wait slots | 40×40 (icon at 4,4; key chip (1,1,w+2,9); cost/count chip bottom-right) |
| Command button | 40×28 |
| Main-menu button | 260×36 |
| Action/primary/danger/hold buttons | h 21, min w 48 |
| Stepper / close | 16×16 / 12×12 |
| Bars | HP/MP 224×15, XP 224×13, regen 224×2, mini 44×5 (In-view) / 120×5 (tooltips), enemy world bar 30×5 at (cell+1, cell+27) with a 28×3 fill |
| Minimap | 86×86 |
| Tooltip / toast / dialog | 96-248 / 120-360 / 320 (escape menu 280) wide |
| Icons | DCSS 32×32 at 1:1; portraits 2× (64); Bag doll 3× (96); creation doll 4× (128); UI glyphs 8×8; stat icons 14×14 |

### 2.12 Context-menu entries (UI_DESIGN §4.23)

| Opened on | Entries (default first) |
|---|---|
| Bag item | Drink/Eat/Read/Apply/Equip (1 TURN) · Equip in the other hand/ring (1 TURN) · Put on hotbar ▸ (FREE) · Remove from hotbar (FREE) · Split… (FREE) · Drop… (1 TURN) · Sort bag (FREE) |
| Equipped item | Unequip (1 TURN; disabled "BAG FULL") · Move to the other hand/ring (1 TURN) |
| Hotbar slot | Cast/Use (1 TURN; disabled with NONE LEFT / UNAVAILABLE / FULL HEALTH / NO MANA) · Remove from hotbar · Open skills |
| Hotbar menu (Shift+Enter in the world) | one row per slot "1 · Fireball" with its hint; Right/Enter opens the slot menu |
| Wait slot | Wait a turn (1 TURN) · Rest until mana is full (SHIFT+R) |
| Skills row | Cast (1 TURN) · Put on hotbar ▸ · Remove from hotbar |
| World: hostile | Attack (1 TURN) or Travel and attack · Look · Inspect |
| World: chest | Open (1 TURN) or Travel and open · Look |
| World: item pile | Pick up (1 TURN) or Travel here · Look |
| World: own cell | Wait a turn · Rest · Pick up · (features) |
| World: other cell | Travel here · Look here |
| In-view row | Look · Inspect · Aim ▸ (ready aimed skills) |
| Minimap | Travel here · Open map (M) |

Context menu constants (`context_menu.gd`): `ROW_HEIGHT 19`, `MIN_WIDTH 140`, `MAX_WIDTH 260`, `EDGE 4`, `HINT_GAP
16`, `ARROW_SPACE 12`. Entry dict: `{text, hint, callback, disabled, submenu, default, separator}`.

### 2.13 Input map (`project.godot` [input], physical keycodes; UI_DESIGN §6.3)

| Action | Default keys | BE |
|---|---|---|
| `move_n/ne/e/se/s/sw/w/nw` | Up/Numpad8/K, PgUp/Numpad9/U, Right/Numpad6/L, PgDn/Numpad3/N, Down/Numpad2/J, End/Numpad1/B, Left/Numpad4/H, Home/Numpad7/Y | keep |
| `wait` / `rest` | Period, Numpad5, Space / Shift+R | keep |
| `interact` / `pick_up` | E / G, Comma | keep |
| `descend` / `leave` | Shift+Period (">") / Shift+Comma ("<") | drop (floors, exit door) |
| `look` / `inspect` | X / V | keep |
| `quaff`, `read`, `apply`, `wear`, `take_off`, `drop` | Q, R, A, W, T, D | keep |
| `confirm` / `cancel` | Enter, Numpad Enter / Escape | keep |
| `cycle_target` / `cycle_target_back` | Tab / Shift+Tab | keep |
| `step_back` | Backspace | keep |
| `toggle_bag`, `toggle_character`, `toggle_skills` | I, C, S | keep |
| `toggle_map`, `toggle_messages` | M, P | keep (M = world map) |
| `toggle_help` | F1, Shift+Slash ("?") | keep |
| `toggle_danger` | F | keep |
| `next_tab` / `prev_tab` | Ctrl+Tab / Ctrl+Shift+Tab | keep |
| `item_menu` | Shift+Enter, Menu | keep |
| `slot_drop` / `slot_split` / `list_sort` | Delete / Slash / Shift+S | keep |
| `fullscreen` | F11, Alt+Enter | keep |
| `hotbar_1..9` / `assign_1..9` | 1..9 / Ctrl+1..9 | keep |
| `orders`, `member_1..3`, `prev_member`, `next_member`, `wait_party` | O, F3-F5, [, ], Z | drop (party) |
| `toggle_sneak` | Shift+S | drop (stealth) |
| `tame` | Shift+T | drop (pets) |
| `ui_accept` | Enter, Numpad Enter (**Space removed**) | keep |

Matching: `move_*` ignore modifiers (Shift/Ctrl = run in the world, carry in a window, 4-cell steps when aiming);
every other action matched exactly (Shift+R never reads as R; Ctrl+1 never casts). Key repeats ignored except cursor
keys in lists. Reserved: Esc, F1, mouse buttons, the Shift/Ctrl movement modifiers.

Cursor hotspots at 16 px (`ui_cursors.gd`): arrow (0,0), hand (5,0), move (8,14), attack (2,2), interact (6,1),
look (6,6), text (4,8), every other (8,8).

### 2.14 Threat estimates shown by the UI (UI_DESIGN §6.11; `RunQueries.threat_of`)

| Kind | Rule | Chip |
|---|---|---|
| melee | noticed the hero, adjacent, basic attack legal | "ATK 5" (non-crit prediction after the hero's resists and Guard) |
| ranged | noticed, a ready single-target damaging skill reaches the hero | "SHOT 6" |
| area | noticed, a ready blast can cover the hero | "AREA 9" |
| move | noticed, must move first | "MOVE" |
| none | noticed, can neither move nor reach | "-" |
| unaware | has not noticed the hero | "z" |
| search | noticed but lost sight | "?" |

Highest damage wins. `incoming_if_wait()` sums melee + ranged + area + the hero's own ticks → the HP bar's "-8" and
threat stripe. `threat_cells()` / `threat_cells_of(id)` feed the danger map (F) and the hovered enemy's threat zone.
Texts always say "can hit you" ("if it stays where it is"): estimates, not forecasts.

### 2.15 Enemy level badge, ranks and behaviour sentences

Level-gap tone (`scripts/core/levels/levels.gd:tone`, `data/levels/levels_rules.tres gap_tones = [-10, -4, 3, 6,
10]`): gap = enemy level − hero level; ≤ −10 TRIVIAL (grey, no XP), ≤ −4 EASY (green), ≤ 3 EVEN (yellow #E8DC3C), ≤ 6
HARD (orange), ≤ 10 DEADLY (red), > 10 UNKNOWN ("Lv ??" + skull, red, "Far beyond you."). Gap effect line in Inspect
("Its level: -40% to your hits, +40% to its own.") = `Levels.gap_percent`: `gap_percent = 10` % per level beyond
`gap_free = 3`, capped at `gap_cap = 40` % (data values; the script defaults are 4/3/40). Ranks (`Enums.Rank`): MINION, STANDARD (never shown), STRONG ("Strong"),
ELITE ("Elite"), BOSS ("Boss"); `rank_health (0.4, 1, 2, 6, 15)`, `rank_damage (0.7, 1, 1.2, 3, 3.2)`, `rank_reward
(0.3, 1, 2, 5, 20)`.

Behaviour sentences (`EntityTooltips.BEHAVIOURS`, keyed by AI behaviour class): Chaser "closes in and fights in
melee."; Skirmisher "keeps its distance and shoots; fights back when cornered."; Wanderer "wanders and bites what it
meets."; Sentry "never moves; spits at anything in sight."; Ranged caster "casts from range and holds position while
its spell recharges."; Summoner "raises the dead to fight for it; its minions give no reward."; Healer "heals its
wounded allies first."; Teleporter "blinks next to you."; Berserker "enrages below half health: +4 Attack.";
Supporter "strengthens its allies, then fights."; Lurker "waits unseen until you come close, then strikes."
Awareness words: "Hunting you" (danger), "Searching" (warning), "Unaware" (muted), "Suspicious" (stealth, dropped).

### 2.16 Settings that drive the UI (`scripts/game/settings.gd` DEFAULTS)

| Key | Default | Values |
|---|---|---|
| `interface/tooltip_delay` | 0.40 | 0.20 / 0.40 / 0.80 |
| `interface/show_tips` | true | |
| `interface/cursor_hints` | true | hint chip |
| `interface/path_preview` | true | |
| `interface/enemy_bars` | damaged | damaged / always |
| `gameplay/damage_numbers` | true | |
| `interface/threat_preview` | true | chips, HP stripe, arrow numbers |
| `interface/move_highlights` | false | |
| `gameplay/show_grid` | false | |
| `interface/screen_shake` | Full | Off / Gentle / Full |
| `interface/particles` | Full | Off / Reduced / Full |
| `interface/light` | Full | Off / Soft / Full |
| `interface/motion` | Full | Off / Calm / Full |
| `interface/reduce_flashing` | false | |
| `interface/rarity_pips` | false | |
| `interface/frame_hero` | true | keep hero visible beside windows |
| `gameplay/animation_speed` | 1.0 | Instant 0 / Normal 1 / Fast 1.5 (up to 4) |
| `gameplay/walk_stops`, `travel_item_stop` | true, true | |
| `gameplay/travel_confirm` | false | second click to travel |
| `gameplay/confirm_drop_rare` | true | |
| `gameplay/quick_cast` | true | same key again casts |
| `video/ui_scale` | 0 (auto) | 0-8 |
| audio master/effects/interface/music/ambience | 80/70/50/80/70 | |

### 2.17 Rejection texts (core-owned; UI_DESIGN §6.12)

Mana "Not enough mana: Fireball needs 5, you have 3." · cooldown "Fireball is cooling down: 1 more turn." · range/
sight/target "Out of range (8, max 6)." / "No line of sight." / "Needs a target." · "Already at full health." · "You
already know Heal." · equip "A ring goes in a ring slot." · "Your bag is full." · movement "You can't squeeze between
the walls." (log only) · buffered command changed "Stopped: the Goblin moved into your path." · "No known path." ·
rest "Mana is already full." / "You can't rest with an enemy in view.". Every refused turn command: warning log line +
2.0 s warning toast + shake of the source control; plain movement refusals log only.

---

## 3. Code map

### 3.1 Sizes by folder (`scripts/ui/**`, 156 files, 65.5 k lines)

| Folder | Files | Lines | Status in BE |
|---|---|---|---|
| `framework/` | 38 | 10,382 | keep (port nearly as-is) |
| `tooltips/` | 8 | 3,676 | keep, adapt content |
| `hud/` | 26 | 7,974 | adapt |
| `windows/` | 15 | 6,838 | adapt (drop Stash tab/encounter/champion door specifics) |
| `play/` | 12 | 6,056 | adapt (input router, targeting, look, travel; owned with the turns/movement note) |
| `menu/` | 21 | 11,534 | partial (settings, help, controls, create/select as templates; home/daily/random drop) |
| `party/`, `guild/`, `market/`, `colosseum/`, `abyss/`, `library/`, `graveyard/` | 36 | 19,050 | drop (mine building blocks, §4.3) |

### 3.2 Framework files (what a port copies first)

| File | Lines | Role |
|---|---|---|
| `framework/overlay.gd` + `scenes/ui/overlay/overlay.tscn` | 762 | Overlay autoload: layers, tooltip/menu/modal/toast/cursor APIs, drag cancel, cursors install, input contract |
| `framework/overlay_ref.gd` | 34 | reach the Overlay without naming the autoload (tools, tests) |
| `framework/tooltip_content.gd` | 226 | content builder (header, sections, rows, compare, placement hints) |
| `framework/tooltip_presenter.gd` | 359 | timing, owner tokens, warm sweep, blocks, Shift compare, refresh, follow world owners |
| `framework/tooltip_view.gd` | 412 | layout and measuring (96-248 px, wrap 232) |
| `framework/tooltip_placement.gd` | 369 | pure placement (sides, avoid rects, nearest clear spot, pair placement) |
| `framework/context_menu.gd` | 489 | custom context menu + catcher, submenus, keyboard |
| `framework/dialog_spec.gd`, `game_dialog.gd`, `quantity_picker.gd` | 168, 438, 260 | modal dialogs (grace, hold, busy), quantity picker |
| `framework/toast_stack.gd`, `toast_view.gd` | 172, 108 | toasts |
| `framework/drag_ghost.gd`, `hint_chip.gd`, `ui_cursors.gd` | 113, 66, 133 | Cursor layer |
| `framework/game_window.gd` + `scenes/ui/framework/game_window.tscn`, `window_docks.gd` | 631, 46 | window base, docking math |
| `framework/slot_view.gd`, `slot_payload.gd`, `item_grid.gd`, `drop_zone.gd` | 959, 65, 254, 89 | slots in every state, native drag/drop, bag/stash grid, world drop zone |
| `framework/value_bar.gd`, `regen_strip.gd` | 419, 71 | HP/MP/XP/mini bars with ghosts |
| `framework/pixel_button.gd`, `key_cap.gd`, `ui_chip.gd`, `list_row_view.gd`, `pixel_scroll.gd`, `level_badge.gd`, `ui_spinner.gd`, `hint_chip.gd` | 240, 77, 21, 351, 150, 157, 44, 66 | widgets (key caps read live bindings) |
| `framework/ui_format.gd`, `ui_glyphs.gd`, `stat_icons.gd`, `rule_ornament.gd` | 239, 127, 174, 39 | formatting, glyph atlas, stat icons, separator diamonds |
| `framework/ui_motion.gd`, `ui_spring.gd`, `ui_opening.gd`, `ui_sounds.gd` | 908, 421, 695, 96 | motion helpers, springs, staged openings, UI cues |
| `framework/desaturate.gdshader`, `scripts/view/fx/rarity_glint.gdshader`, `screen_wipe.gdshader` | - | unavailable slots, glints, wipes |
| `ui/theme/ui_palette.gd`, `ui/theme/game_theme.tres`, `ui/skin/**`, `assets/fonts/**`, `assets/icons/stats/**` | 493, 327 KB | tokens, theme, textures, fonts, icons |
| `tools/build_theme.gd`, `tools/theme/theme_recipes.gd`, `stone_painter.gd`, `skin_painter.gd`, `tools/ui_gallery.gd` | 183, 1,357, 1,655, 742, 1,195 | theme build pipeline and review gallery |

### 3.3 Game-facing UI files

| File | Lines | Role | Depends on (core/view) |
|---|---|---|---|
| `tooltips/item_tooltips.gd`, `item_text.gd`, `gear_preview_text.gd`, `tip_style.gd` | 729, 256, 116, 73 | item tooltips, summaries, colour/icon styles | ItemDef + facets, ItemUse, Requirements, ItemForge (SmithRules!), Grades, RunQueries.equip_preview, CombatFormulas |
| `tooltips/entity_tooltips.gd` | 725 | enemy/feature/pile tooltips, awareness, attacks, resists, behaviour | Entity, EnemyBrain, RunQueries.threat_of, DamageService.preview, MonsterLevels, Levels, Champions, Bosses, Taming, Traps, encounters |
| `tooltips/skill_tooltips.gd` | 627 | skill tooltips, state chips, summary lines, member book | SkillDef, effects, CastValidator, TargetResolver, SkillCircles, MemberSkills |
| `tooltips/condition_tooltips.gd` | 239 | condition tooltips, chip text | ConditionInstance, TickDamageConditionEffect |
| `tooltips/stat_tooltips.gd` | 911 | attribute/derived breakdowns, resists | StatsComponent, GameRules, points |
| `hud/hud.gd` + `scenes/ui/hud/hud.tscn` | 1,225 | binds the HUD to the replay and run; free-rect layout; flights | ReplayPlayer, RunSession, Targeting, LookMode, PlayerInput |
| `hud/sidebar.gd`, `sidebar_header.gd`, `player_vitals.gd`, `conditions_row.gd`, `hotbar.gd`, `hotbar_model.gd`, `cast_panel.gd`, `in_view_list.gd`, `in_view_row.gd`, `sidebar_log.gd`, `message_log.gd`, `command_buttons.gd`, `hud_command_button.gd`, `minimap.gd`, `map_painter.gd` | 210, 394, 207, 201, 640, 303, 257, 417, 302, 354, 102, 183, 101, 277, 131 | sidebar rows S1-S18 | |
| `hud/floor_banner.gd`, `feature_chip.gd`, `edge_arrows.gd`, `edge_arrow_item.gd`, `target_card.gd`, `tips.gd`, `heartbeat_loop.gd`, `hud_tooltips.gd`, `hud_hover.gd`, `hud_text.gd` | 539, 144, 241, 137, 440, 361, 87, 606, 62, 53 | map-area HUD, tips, HUD tooltips | |
| `windows/window_manager.gd` + `scenes/ui/windows/windows.tscn` | 667 | docks, toggles, free rect, targeting hide, refresh rule, stash session | |
| `windows/dungeon_window.gd`, `character_window.gd`, `character_tab.gd`, `bag_tab.gd`, `stats_tab.gd`, `skills_tab.gd`, `stash_tab.gd` | 209, 343, 83, 942, 716, 410, 466 | Character window | |
| `windows/inspect_window.gd`, `messages_window.gd`, `map_overlay.gd`, `verb_prompt.gd`, `item_commands.gd` | 612, 375, 468, 378, 647 | Inspect, Messages, map, verb prompts, item verbs and refusals | |
| `windows/encounter_window.gd`, `champion_door_window.gd` | 266, 256 | encounter modal (merchant/fountain/altar/prisoner), champion door | |
| `play/input_router.gd`, `player_input.gd`, `world_input.gd`, `targeting.gd`, `target_preview.gd`, `look_mode.gd`, `travel.gd`, `cursor_hints.gd`, `click_ripple.gd`, `dungeon_context.gd`, `run_dialogs.gd` | 562, 347, 916, 1,031, 165, 436, 712, 602, 132, 188, 599 | input, targeting, look, travel, hover hints, glue context, run dialogs | |

Autoloads used by the UI: `Overlay`, `Settings`, `DisplayScale`, `Audio`, `SaveManager` (hotbar prefs; dropped meta),
`App`, `DB`. Tests: 72 files `tests/test_ui_*`, `test_hud_*`, `test_windows_*`, `test_tooltips_*` (+ `test_ui_spring`
17 tests); the gallery and `tools/screenshot*` capture states at 960×540 and 800×450.

### 3.4 Architecture patterns worth copying

- **Content builders are pure static functions** (`ItemTooltips.build`, `EntityTooltips.build`, ...) that return a
  `TooltipContent`; views never format numbers (`UiFormat`) and never hold colours (`UiPalette`/Theme).
- **Placement is a pure function** with unit tests (`TooltipPlacement.place`, `place_pair`), as is dock math
  (`WindowDocks`) and the hint table (`CursorHints.hint_for`).
- **The UI shows the replayed picture, not the simulation**: HUD values change at replay beats
  (`ReplayPlayer.event_played`), reconcile at `caught_up`; windows refresh at idle (contract 7). World tooltips are
  blocked during replays.
- **Motion moves drawings only** (`UiMotion.set_visual_offset` via RenderingServer, re-applied each frame), so motion
  never changes hit areas or test results.
- **Dressing by `node_added`**: new screens get sounds, press motion and separator ornaments for free.
- **Owner tokens** for tooltips, **one modal stack** with per-scene ownership, **one input router** + **one gate**.

---

## 4. Coupling to dropped features (and how to cut it)

### 4.1 Coupling inside the UI that BE keeps

| Where | Coupling | How to cut |
|---|---|---|
| `windows/character_window.gd` | PartyStrip + MemberPage (guild members, `[`/`]`, F3-F5), Stash tab | delete party strip/member page code paths; remove the Stash tab (or turn it into a Trader tab, §5) |
| `windows/window_manager.gd` | stash session (`stash_changed`, tab return, "Stash closed" toast), `open_member` | delete stash session; keep docks, toggles, targeting hide, refresh rule |
| `windows/stash_tab.gd`, `item_commands.gd` (deposit/take/deposit all), `ItemTooltips.CONTEXT_STASH/BAG_IN_STASH` | shared stash | repurpose as trader buy/sell contexts or delete |
| `hud/sidebar.gd`, `sidebar_header.gd`, `hud_tooltips.gd` | party block (y 178), dungeon/practice row, DAILY/OFFLINE/RANDOM mode badge, seed copy, IRONMAN badge, floor row, multiplier texts | drop S3, S5, badges; S4 → region/biome; add corruption timer + boss tracker rows (§5) |
| `hud/hud.gd`, `feature_chip.gd`, `tips.gd` | features stairs/exit/stash/champion door; tips for exit door, stash, stairs; weekend/exit hints | keep chip mechanics; replace features (chest, fountain, trader, NPC, boss structure) and tips |
| `hud/floor_banner.gd` | "FLOOR n OF m", practice line; Colosseum victory stages (`open_victory`, `stamp_victory`, `count_purse`) | keep as region banner; reuse victory staging for "boss slain" |
| `hud/conditions_row.gd`, `in_view_list.gd`, `target_card.gd`, `hotbar.gd` (Wait menu), `EntityTooltips` | stealth: SNEAK chip, "suspicious" stripe/"z?", "Sneak ×2", Sneak/Stop sneaking entries, `THREAT_SUSPICIOUS` | delete stealth branches |
| `EntityTooltips.tame_text`, Inspect tame line, `UiPalette.ALLY` | pets/taming | delete |
| `EntityTooltips` champion door/encounter/trap/stash/hoard/exit/stairs branches, `CHAMPION_*`, `ENCOUNTER_*` | champion rooms, floors, exit door | delete champion/stairs/exit; keep encounter (fountain/merchant as BE features), keep boss lines (`Bosses.power_lines`) |
| `InspectWindow._bestiary_section`, `LibraryText.inspect_line`, `run.codex` | library/codex | delete section (or keep as an optional kill-count line) |
| `InspectWindow._reward_text` | `run.experience.multiplier` "(×10: 80)" (daily multiplier), champion/boss hoards | keep XP + gold; drop multiplier text |
| `ItemTooltips._properties/_legendary` → `ItemForge.property_lines(def, game.smith)` | **SmithRules** is passed only to reach `GearRules` and the smith's "+N" upgrade lines | pass GearRules directly; drop `mods.plus` ("+2 from the smith") and the slot's "+N" level chip |
| `ItemTooltips.build(... wearer, compare_with)` | guild members' Gear pages | remove the parameters |
| `SkillTooltips.build_member`, `CONTEXT_MEMBER`, `member_source` | guild member skill books | **keep the pattern** for BE's level-locked abilities (§4.3), drop member specifics |
| `StatTooltips` / Stats tab | Sneak Damage derived row (stealth); `hero_title` (feats/titles); race labels | drop Sneak row; keep class name; races if BE has none → class only |
| `hud/hotbar_model.gd` | `bind_profile` + `SaveManager.save_prefs` (profile prefs = save meta) | store bindings in the run (or per character in settings) |
| `play/run_dialogs.gd` | escape menu Abandon (ironman/daily wording), leave dialog, descend prompt, quit-during-run ironman deletion | keep escape menu & quit confirm; drop leave/descend; abandon = "Give up the hunt" (loss) |
| `play/world_input.gd`, `travel.gd`, `cursor_hints.gd` | party swap ("SWAP"), orders, stairs/exit travel, stash free show, champion door hint | delete branches |
| `menu/home_screen.gd` (1,761) | Daily/Random/Guild/Market/Colosseum/Abyss/Library/Graveyard buttons, cards, chips | replace with BE's Main Menu (Play, Settings, Help, Quit) |
| `menu/character_select_screen.gd`, `profile_preview.gd`, `gear_screen.gd` | profiles, shared stash, treasury, guild | drop (BE picks a character template, not a saved profile); mine layout |
| `menu/run_summary_screen.gd` | SAVED/NOTHING SAVED, daily retry, seeds, payroll, feats, Abyss records | rewrite headline/cards for victory/defeat; keep the sequence/stamp/count-up code |
| `menu/settings_screen.gd` | rows for Blood, Light, etc. are fine; Guild/Market rows none | keep |

### 4.2 Theme, palette and input map entries to delete

- **Theme variations (≈ 47 of 208)**: AllyBadge, AllyFrame, AllyLabel, ApplicantCard, BadgeAbyss, BadgeBout,
  BadgeChampion, BadgeDaily, BadgeEpic, BadgeIronman, BadgeNovice, BadgeOffline, BadgeOnline, BadgePractice,
  BadgeQuiet, BadgeRandom, BadgeSold (keep if traders show SOLD), BadgeSpouse, BadgeVeteran, BadgeWeekend, BoutStrip,
  GoodsTile/GoodsTileDashed (keep if the trader uses tiles), LadderCell/LadderCellYou, MainMenuButtonAlly, MarketRow,
  OrderChip + 5 variants, OrderWhoCell, PartyCard, PartyFrame, PartyStripChip, PayrollBox/PayrollBoxShort,
  RosterTile/RosterTileDashed, SneakChip, SpouseMicroLabel, StashModeStrip, SuspiciousLabel, ThreatChipSuspicious,
  TombstonePanel.
- **Palette tokens**: `ally`, `ally_back`, `mm_ally`, `spouse`, `spouse_back`, `sneak`, `suspicious`, `epic_back`,
  `epic_text`, `accent_tile`, `novice_back`, `veteran_back`, `arena_wall/sand/raised`, `mm_stash`, `mm_stairs`,
  `mm_exit`, `mm_champion`, badge fills DAILY/ONLINE/OFFLINE/RANDOM/IRONMAN/PRACTICE.
- **Input actions**: `descend`, `leave`, `orders`, `member_1..3`, `prev_member`, `next_member`, `wait_party`,
  `toggle_sneak`, `tame` (and their InputCatalog/Help/Controls rows).
- **Tips**: exit door, first stash, first stairs, exit hint.

### 4.3 Dropped-feature code that is a reusable building block for BE

| BE need | DD code (the DD feature it belongs to; most are dropped in BE) | What it gives |
|---|---|---|
| **Auto-distribution of attribute points per character** (default on) | `scripts/core/party/point_allocator.gd` + `focus_build_def.gd` + `data/guild/focus_*.tres` (Guild) | deterministic rule: each point to the attribute furthest below a target share ratio (deficit = share × (spent + 1) − points × total), ties → the focus's main attribute → STR, DEX, INT, WIL, VIT; `ratio_text()` "STR 2 : VIT 2 : DEX 1"; 10 shipped focuses (Avenger STR3 VIT1, Battlemage DEX1 INT2 VIT1, Bulwark STR2 DEX1 VIT2, Cutthroat STR1 DEX2 VIT1, Healer WIL2 VIT1, Hunter STR2 DEX2 VIT1, Poisoner DEX2 INT2 VIT1, Pyromancer INT3 WIL1, Sharpshooter STR1 DEX3 VIT1, Warpriest STR2 WIL1 VIT1). `next_attribute` is pure on a Dictionary; only `spend/respend` touch `CompanionRecord` |
| **Abilities with unlock levels** (4-8 per character) | `SkillUnlock` (level + skill) and `CompanionArchetypeDef.unlocks`, `MemberSkills.book/unlock_level` (`scripts/core/party/member_skills.gd`), `ui/party/member_skill_book.gd` (341), `SkillTooltips.build_member` (Guild) | a skill book listing known skills with state chips and locked ones dimmed "LEVEL 13", tooltip line "Learned at level 13 (2 levels to go)." in `text_dim`; shipped unlock levels 1, 3, 6, 10 |
| **Traders (store panel)** | `windows/encounter_window.gd` MERCHANT (Encounters), `ui/market/goods_tile.gd`, `market_screen.gd`, `market_text.gd`, `MarketOps` (Market), `windows/stash_tab.gd` (shared stash) | ware rows (24-px icon, rarity-coloured name, category/properties micro line, price in `GoldLabel` / `DangerLabel` when above the purse, digit key, "SOLD" chip at 50 %), purse header "YOU CARRY 46 GOLD", refusal inline "Not enough gold: you need 98 more.", `ui_buy`/`ui_sell` cues (+coins ≥ 100 gold); the Stash tab's two-grid click-to-move layout for buy/sell |
| **Fountains** | Encounter FOUNTAIN: "Restores your health and mana in full." + feature chip "[e] Drink from the fountain", tooltip "Heals in full, then curses.", map mark `mm_encounter` | the use dialog and world affordances (drop DD's curse) |
| **Side-quest NPCs** | (none in-run) guild **contracts** are run-end objectives shown on the summary; Encounter PRISONER dialog | dialog shell only; a quest tracker/log UI must be new |
| **Boss-slain / big moment banner** | `hud/floor_banner.gd` victory staging + `play/bout_fanfare.gd` (366, Colosseum) | BOUNCE drop, "VICTORY" stamp with dust, shine, count-up |
| **Region / biome entry banner** | `hud/floor_banner.gd` (floors) | biome name + goal line, letters reveal |
| **POI pings on the minimap** | `Minimap.ping(cell)` (guild Scout report) | a ring 3 → 9 px over 0.6 s, twice |
| **Boss tooltip/Inspect lines** | `EntityTooltips.champion_line`, `champion_power_lines`, `Bosses.power_lines`, hoard footer (champions, boss lairs) | "BOSS · VAMPIRIC · MIGHTY" + power lines + "ITS HOARD DROPS WHEN IT DIES" |
| **Difficulty colouring** | `LevelBadge` + gap tones (levels) | 5 colours trivial → deadly for character/boss difficulty labels |
| **Equip compare outside a run** | `menu/gear_screen.gd` (shared stash) | Bag layout + stat strip preview without a RunSession |

---

## 5. Recommendations for Boss Extermination

### 5.1 The scale decision first (DD's UI is built on 32-px cells)

DD's UI rect tables, fonts and juice assume a 960×540 logical canvas where a world cell is 32 px. Godot's
`canvas_items` stretch renders 2D at the window's real resolution, so a 128-px texture drawn at 64 logical px on a ×2
window shows exactly one texel per physical pixel. Options (numbers at 1920×1080 physical unless stated):

| Option | Cell on the canvas | Visible map (240-px sidebar kept) | UI | Verdict |
|---|---|---|---|---|
| A. DD canvas 960×540, 128-px art at 128 logical px | 128 logical (256 physical) | 720×540 → **5.6 × 4.2 cells** | unchanged | too few cells for an open-world roguelike |
| B. DD canvas 960×540 unchanged + world Camera2D zoom **0.5** (art drawn at 64 logical px) | 64 logical = 128 physical at ×2 | **11.25 × 8.4 cells** at every factor | DD's UI, rects, fonts and UI springs verbatim | **recommended (simplest)**; texels are exact at ×2 (1080p) and ×4 (4K), but ×3 (1440p) gives 1.5 px/texel (shimmer) and ×1 a 2:1 downsample, so DisplayScale should prefer even factors (1440p → ×2, canvas 1280×720, 16.25 × 11.25 cells) |
| C. Logical canvas 1920×1080 (integer scale), world 1:1; UI rendered at ×2 of DD's 960×540 design (e.g. a 960×540 UI SubViewport, or scaled CanvasLayers whose root controls are sized to viewport ÷ 2) | 128 | 11.25 × 8.4 at 1080p; 16.25 × 11.25 at 1440p | DD UI at ×2 | valid; more plumbing than B |
| D. Overview zoom 0.25 (32 logical px per cell = DD density) | 32 | 22.5 × 16.9 | unchanged | art downsampled 2:1 at 1080p; only as a toggle/overview |
| E. Smooth zoom like DH (Cinemachine ortho size 4; a float spring zooms in from ×2 at game start) | variable | variable | - | juicy but non-integer; reserve for transitions |

Consequences for B/C: hostiles' notice/hunt radius should fit inside ~5 cells horizontally of the hero (or rely on
DD's **edge arrows** and **In-view list**, which exist exactly for hostiles beyond the screen); the sidebar stays 240
logical px (480 physical at 1080p, a quarter of the width); world-space HUD drawn per cell (DD: 30×5 enemy bar at
(cell + 1, cell + 27), 32-px DCSS hover/aim cursors, status badges, range/blast overlays, floating text bands) must be
re-authored for the new cell size; `TooltipPresenter.WORLD_CELL = 32` (the canvas size of a world owner's anchor) and
every `CELL := 32` in `scripts/view/**` follow the new cell size.

### 5.2 Reuse / adapt / drop table

| System | Verdict | Reason / what changes |
|---|---|---|
| Overlay autoload (layers, one tooltip/menu/modal/toast/cursor) | **reuse** | rule-free; fixes every Unity tooltip bug listed in `docs/port_spec/ui_hud_framework.md` §6.1 (fixed-size boxes, follow-the-cursor jitter, no delay, leaks, stale content) |
| Tooltip framework (content/presenter/view/placement) | **reuse** | world anchors follow the new cell size (`WORLD_CELL`, `cell_canvas_rect`); keep anchoring, 0.40 s delay (or 0.25 s to approach DH's 0.2 s feel), warm sweep, Shift compare |
| Tooltip pop juice | **adapt** | DD tooltips appear instantly; add DH's pop (scale kick, ~0.1 s) only if it stays crisp on the ×2 UI, else a 2-px SNAP rise |
| Item tooltip | **reuse, trim** | keep header/quality/stat colours + icons/requirements/IF EQUIPPED/CAN'T EQUIP/PROPERTIES/LEGENDARY/description/footers/pile tooltip; drop smith "+N" lines, stash/member contexts; add a **price line** for trader contexts ("Sells for 46 · Buy 120" with the coin) |
| Enemy tooltip + Inspect | **reuse, extend** | keep level badge, rank, awareness, distance, HP, threat line, attacks vs hero, passives, resists, chips, behaviour, reward, lore; add BE lines: disposition (Hostile / Fights back if attacked / Flees when attacked / Skittish), "Illuminated" variant chip (golden), boss state ("Invulnerable: destroy 3 Phylacteries" / "Spawns undead every N turns" / "Cold presence: -X to ... within N cells"), "Drops food" hint; drop tame/suspicious/sight/bestiary |
| Skill tooltip + Skills tab | **adapt** | add locked abilities from the character's unlock table ("LEVEL 6", dim; tooltip "Unlocks at level 6 (2 levels to go)."), a PASSIVE chip for passive abilities (not castable or bindable), auto-place newly unlocked actives on the hotbar (DD's auto-place + toast + sparkle) |
| Condition / stat / HUD tooltips | **reuse** | drop Sneak Damage, dungeon/mode texts |
| Stats tab + pending allocation | **adapt** | add an **"Auto-assign points"** toggle (default ON per BE) showing the character's focus ratio; when ON, level-up spends points through `PointAllocator.next_attribute` and toasts "+1 STR · +1 VIT (auto)"; when OFF, DD's steppers/Apply/Reset unchanged; respec hint only if BE keeps respec |
| Bag tab (paperdoll 10 slots + 25-slot bag) | **reuse, adapt doll** | the DCSS layered paperdoll doll becomes the character's 128-px portrait (no layered gear) unless BE authors gear layers; keep caption, stat list with "» new", try-on frames (without the doll layer), drag matrix, keyboard grid, sort |
| Stash tab | **adapt → Trader panel** | two grids: trader stock (left, prices) and bag (right); click buys/sells a stack, Shift+click quantity, drag works; header "YOU CARRY N GOLD"; or the Encounter merchant dialog for small stocks |
| Hotbar (9 slots + Wait, states, cooldown sweep) | **reuse** | 4-8 abilities + consumables fit 9 slots; keep Blocked/No mana/Unavailable/Queued; drop profile-prefs persistence |
| Sidebar layout | **adapt** | rows: name + class + level; **Corruption timer** (bar, turns left / max, warning ≤ 25 %, danger pulse ≤ 10 %, using ValueBar + low pulse); **Boss tracker** (chosen boss icon, state: Unknown / Sighted / Vulnerable / Slain; required structures "2/3 destroyed"); gold + turn; minimap; vitals; conditions; hotbar; caption; In-view; log; commands (+ Quests) |
| Minimap / map overlay | **adapt heavily** | DD fits a whole 28-40-cell floor; BE needs a **local** minimap window around the hero and a pan/zoom **world map** with remembered POIs (traders, NPCs, fountains, chests, quest targets, boss-objective highlights), fog of war, legend icons not colour squares; keep MapPainter's "remembered once explored, entities only in view" rule and the travel cursor (Enter = travel) |
| Edge arrows | **reuse, extend** | add arrows for the tracked boss/quest target and seen POIs (distinct colour) besides hostiles |
| In-view list, target card, cast panel, hint chip, cursor set, click ripple, KILL cursor | **reuse** | re-anchor to 128-px cells |
| Feature chip | **reuse** | "[e] Trade with the merchant", "[e] Drink from the fountain", "[e] Talk to Garrick", "[e] Open the chest" |
| Context menus, dialogs, quantity picker, verb prompts, toasts, tips, level-up sequence | **reuse** | new tip list for BE (first boss reveal, corruption half-way, first trader, first quest, low HP) |
| Message log + Messages window | **reuse** | keep wording rules (second person, "the" + name, unique bosses without article) |
| Input router, gate, buffer, borrowed keys, rebinding, Help | **reuse** | delete dropped actions; add `toggle_quests` (e.g. L or J), maybe `track_boss` |
| Window docking/drag/remembered positions | **reuse** | RIGHT = Character, LEFT = Inspect/Messages/Quests |
| Theme (Torchlit Stone), fonts, palette, UiGlyphs, stat icons | **reuse** | fits a dark-fantasy boss hunt; keep DD's 960×540 UI design space (options B/C): DD measured pixel-exact rendering only at Pixeloid 9, Silkscreen 8/16 and Jersey 19/37/56 (Jersey 18, 20 and 38 are listed as *not* exact), so a UI redesigned natively at 1920×1080 would need its font sizes re-measured |
| Springs (UiSpring) for the UI | **reuse** | with the UI at DD's scale a 1-px HOP = 2 physical px at 1080p, exactly as in DD |
| Springs for world entities | **adapt** | DD's 1-3 px offsets were sized for 32-px cells and read as nothing on 128-px sprites; add DH-style **scale/rotation channels** (unrounded floats) on the same fixed-step integrator: hover = a scale-velocity kick (DH: −3 on a 150/10 scale spring, a quick squash and overshoot) + a rotation kick (DH: ±0.8 signed by the cursor's side); scale DD's world offsets (recoil 2-3 px, number hops, pile lift 1 px) by the cell ratio 128/32 = 4 in world pixels |
| Staged openings, window/dialog/tab springs, flights, count-ups, glints | **reuse** | XP flights also for quest rewards and chest XP |
| Run summary | **adapt** | Victory ("THE LICH KING FALLS") / Defeat ("THE WORLD IS CORRUPTED" / "YOU DIED") with turns used of max, kills, quests, XP/levels, found items, death recap; reuse sequence/stamps/count-ups |
| Home screen, character select/profiles, gear screen, daily/random dialogs, guild/market/colosseum/abyss/library/graveyard UIs | **drop** | mine layouts only (§4.3) |

### 5.3 Juice plan for "spring effects when hovering over anything"

1. **UI elements** (slots, hotbar, skill rows, buttons, key caps, tabs): DD's HOP lift + glint + `ui_hover` cue as-is
   (already wired by `SlotView`, `PixelButton`, `UiMotion.hover_icon`, `UiSounds.dress`). Optionally add DH's
   artifact-slot feel (target scale 1.2 + rotation kick 0.5) for big portrait-like tiles (boss/character select cards).
2. **World entities** (monsters, NPCs, traders, chests, fountains, obstacles, piles): on hover, DH's MapElement recipe
   (sprite scale velocity kick ≈ −3 → squash and overshoot; a small rotation wobble ±0.8 signed by the cursor side;
   position 800/40, scale 150/10, rotation 600/16 force/drag) + DD's 1-px silhouette outline (thicker for 128 px) +
   the enemy HP bar + threat zone + tooltip after the delay. Keep hit areas unchanged (DD's visual-offset rule).
3. **World map icons**: same as world entities (DH applies it to its map elements).
4. **Settings**: keep DD's Interface motion Off/Calm/Full and Reduce flashing so the juice can be tamed.
5. **Rule to keep from DD**: motion never moves click targets and never delays input; the first input finishes any
   opening sequence.

### 5.4 Other recommendations

- Keep DD's **anchored** tooltips (DH's cursor-following box was one cause of the "messy tooltips" diagnosis in the
  Unity port spec). Keep "no tooltips over modals" and "world tooltips wait for the replay".
- Keep DD's colour coding + stat icons and "every number has a tooltip that shows its formula" (DD principle 2).
- Make the **corruption timer** a first-class HUD element with thresholds that also drive toasts and the log ("The
  Lich King's shadow spreads: 150 turns left."), and colour it with the gap tones (green → yellow → orange → red).
- **Boss Selection / Character Selection**: build from the character-creation class card (row of 36×36 buttons, name,
  blurb, bonus line, kit with tooltips) + a difficulty line coloured with gap tones and a star row from UiGlyphs;
  Boss Selection cards from the Colosseum bout cards (3 cards bouncing in, 0.05 s apart; dropped code) with a
  "Random" card.
- **Quest log/tracker**: a new LEFT-dock window ("Quests · L") + a compact sidebar or map-area tracker; reuse
  ListRowView rows, SectionHeaders, XP/gold reward lines with icons, and the minimap ping on progress.
- Keep keyboard parity (every action has a key and a mouse path) — cheap with DD's router and verb prompts.

---

## 6. Open design questions

1. **Scale**: which option of §5.1 (B recommended)? What is the minimum supported window, and should a larger window
   show more world (DD) or bigger art? Is a zoom-out (×0.5) toggle wanted?
2. **Sidebar or bottom bar?** DD's right sidebar costs 480 physical px at 1080p with option B (25 % of the width);
   a bottom bar would keep more horizontal world view but needs every DD rect redone.
3. **How far do threats see vs. how far the screen shows?** If monsters hunt from beyond the visible area, edge arrows
   and the In-view list become essential; should they also list *passive* creatures?
4. **Hover springs everywhere**: pixel-offset springs (DD, crisp) or scale/rotation springs (DH, bouncy) for world
   sprites? Accept non-integer scaling of 128-px art during a spring?
5. **Tooltip delay and pop**: DD 0.40 s instant appearance vs DH 0.20 s + 0.2 s fade + scale pop. Which feel?
6. **Paperdoll**: BE characters are single 128-px sprites; does equipment show on the character (layers) or only in
   the Bag tab's slots?
7. **Enemy disposition display**: words and colours for hostile / fights back / flees when attacked / skittish, and
   for "illuminated" variants; should passive creatures show an awareness stripe at all?
8. **Boss tooltip/Inspect**: what does the player see of a boss before it is vulnerable (hidden stats, "Lv ??",
   required structures, corruption rate)? Is the boss inspectable from the world map?
9. **Trader panel**: two-grid panel (Stash-tab style) or merchant dialog (encounter style)? Buy-back? Sell price
   ratio shown in item tooltips?
10. **Auto-assign points**: per-character focus fixed by design or chosen at character selection? Can the toggle
    change mid-run, and does turning it off refund nothing (DD-style pending plan) or allow a respec?
11. **Ability unlocks**: auto-place on the hotbar? Show locked abilities in the Skills tab (spoilers vs planning)?
    Toast and log text on unlock? Do passive abilities get a hotbar presence (no)?
12. **Hotbar size**: 9 slots (DD) for 4-8 abilities + consumables, or fewer slots + separate potion quick slots?
13. **World map**: reveal radius, which POIs are remembered once seen, how the "important for the current boss"
    highlight works (structures, boss lair, exclusive biome), and whether map clicks travel (DD: yes).
14. **Corruption timer presentation**: bar, number, world tint, music? Thresholds and messages?
15. **Message log**: keep the full sidebar log (DD) or a shorter combat log with a Messages window?
16. **Fonts and skin**: keep Torchlit Stone + Pixeloid/Silkscreen/Jersey (all OFL) or a new skin per boss/biome
    (colours-only reskin is one file)?
17. **Keyboard-first parity**: keep DD's U1 (every action on keys and mouse, rebindable) for BE's prototype scope?
18. **Settings scope**: which DD settings ship in the prototype (tooltip delay, Interface motion, Reduce flashing,
    threat preview, enemy bars, animation speed, rarity pips)?
