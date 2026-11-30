# Boss Extermination: screen mockups (M2)

Interactive mockups of the 27 screens in GDD §15.9. They use DD's Torchlit Stone skin and DyingHero's spring motion.

> **UI theme (2026-11-28):** these mockups still wear DailyDungeon's Torchlit Stone skin, but the game will use **Kelp & Coral** (GDD §17.6). See it on Boss Selection, Character Selection and the HUD in [themes/index.html](themes/index.html), theme R.
>
> **Frozen after the review on 2026-11-24.** The review's five changes went into the GDD, not into these mockups: the boss tracker, button presses, no scale animation on information panels, static Settings and Help, and the Character Selection roster (see "Changes from the mockup review" in [docs/GDD.md](../docs/GDD.md)). Wherever the mockups and the GDD differ, the GDD wins.

## Opening them

- **Double-click `index.html`** to open it in Chrome or Edge. It runs from `file://` with no server, build or network.
- If your browser blocks local files, run `powershell -ExecutionPolicy Bypass -File tools\serve.ps1`, then open
  <http://localhost:8765/mockups/index.html>.
- The canvas is 960 × 540, scaled by a whole number to fit the window (×2 at 1920 × 1080). Press F11 for fullscreen.

## The navigator

The panel at the right lists every screen. Click a screen, then one of its states. The caption says what the state shows
and which GDD sections it follows.

| Key | What it does |
|---|---|
| `[` `]` | previous / next state |
| `PageUp` `PageDown` | previous / next screen (Shift+PgUp/PgDn when a screen uses the page keys itself) |
| `R` | replay the state's entrance motion |
| `M` | Interface motion: Full → Calm → Off |
| `N` | show or hide the navigator |

Deep link to a state: `index.html#s=<screen>&st=<state number from 0>`, for example `index.html#s=6&st=2`.

**Buttons:**

- **▶ Play the flow** plays the game from Boot: curtain, Main Menu, Boss Selection, Character Selection, Hunt start and the
  in-run HUD. In the HUD, Esc opens Pause; from there, hold Abandon or Quit to Menu. F7, F8 and F9 jump to Victory, YOU DIED and
  CORRUPTED, then the Run Summary. Pick Glacius with the Warden, Pyraxis with the Ranger or Morvath with the Pyromancer to
  play scenario A, B or C.
- **↻ Replay** does the same as `R`.
- **Motion: Full / Calm / Off** does the same as `M`. Calm uses critically damped springs and half-strength kicks. Off
  snaps everything into place.
- **×N** cycles the scale (×1 to ×4).
- **Size: per state / 800×450 (forced)** draws every state on the minimum 800 × 450 canvas, so you can check that
  layouts still fit. Screen 5's "A at 800 x 450" state always uses that size.

## The three scenarios (§15.9)

- **A:** Standard vs Glacius, Warden L7, turn 412 (most screens).
- **B:** Pyraxis raid, Ranger L10, turn 690.
- **C:** Morvath, Pyromancer L9, turn 1,090 (ends CORRUPTED).

Some states show another moment of a run, such as an earlier quest or a later fountain. In those states the sidebar shows
that moment's turn, stage and level, and the caption gives the turn.

## The 27 screens

| # | Screen | States |
|---|---|---|
| 1 | Main Menu (S2) | Idle · Play hovered · Keyboard focus (Settings) |
| 2 | Boss Selection (S3) | None selected · Glacius hovered · Glacius selected · Random focused · Expert on |
| 3 | Character Selection (S4) | Warden vs Glacius · Pyromancer vs Pyraxis · Pyromancer vs Glacius · Random boss (no chip) · Ability tooltip (Ranger) · Auto-assign off |
| 4 | Hunt start (S5) | Random card mid-flip · Arrival: zoomed-out view · Arrival: sidebar sliding, banner typing · Arrival |
| 5 | In-run HUD (S6) | A idle: Owlbear hovered · A at 800 × 450 · C aiming Fireball · Boss fight: Glacius WARDED · Low HP: heartbeat · Run start: the arrival motion |
| 6 | Character window | BAG: Keen Short Bow hovered · BAG: Shift comparison · STATS: Auto-assign on · STATS: auto off, 2 points to spend · STATS: 2 points planned · SKILLS |
| 7 | Inspect | Owlbear · Owlbear, scrolled to REWARD · Glacius (WARDED) · Frost Obelisk |
| 8 | World Map (§14) | Island zoom, Lair Intel 2 · Local zoom: path + marker tooltip · Recall mode (B, turn 812) |
| 9 | Quest Log | THE HUNT, READY, ACTIVE, DONE · READY selected + entry tooltip |
| 10 | Quest-giver dialog | Offer: a clue quest · In progress · Ready: choice of 3 (picked, Shift compare) · COLLECT refusal |
| 11 | Trader panel | TRADE tab |
| 12 | Fountain dialog | Ready · Cooling 87 · Scorched · Refused: "You are already whole." |
| 13 | Chest and pile tooltips | Closed chest · Rare pile: ALSO HERE + comparison · Pile glow in the world · First sight of Rare+ piles |
| 14 | Level-up moment | The moment, live · Strip 1/3: pillar and "Level 8!" · Strip 2/3: the XP flash · Strip 3/3: toast and log · Auto-assign off: STATS "+2" |
| 15 | Ability-unlock toast | The icon in flight · Slot 2 sparkles · The moment, live |
| 16 | Boss raid and entrance | B: raid warning · B: raid landing · A: Glacius first sight |
| 17 | Pause (S7) | Pause header · Abandon mid hold-to-confirm |
| 18 | Settings (S8) | Video · Audio · Interface · Gameplay · Controls · Controls with a conflict · Video, from Pause (over the run) |
| 19 | Victory (S10) | Glacius falls (settled) · Mid-sequence: the thaw · The killing blow (hit-stop) |
| 20 | Defeat (S11) | YOU DIED (settled) · YOU DIED: the killing blow · CORRUPTED (settled) · CORRUPTED: the tint rising |
| 21 | Run Summary (S12) | Win (A) · CORRUPTED loss (C) · Win: blocks stamping in · Win: the stamp slams, confetti · Win: the curtain sweeps in · Win: the curtain holds VICTORY · Win: a Found item hovered · DIED: death recap (Random) · ABANDONED (A) |
| 22 | Clue-site dialog (§13.8) | Uninspected · INSPECTED |
| 23 | Campfire dialog (§13.9) | Camp summary |
| 24 | Help (S9) | KEYS · MOUSE · THE HUNT · KEYS, from Pause or F1 (over the run) |
| 25 | Boot (S1) | Loading content… |
| 26 | Messages window (P) | 500-line log, newest lines · Scrolled back + NEW badge |
| 27 | Banners and confirmations | Stage banner: STAGE 3 OF 6 · Region discovered · Lair Intel toast + map ping · "Quit Boss Extermination?" · Quit dialog: Quit hovered |

The last entry in the navigator (•) is a reference page of the shared components. It is not one of the 27 screens.

## For the team

`AUTHORING.md` explains how the mockups are built. To take headless screenshots, run
`powershell -ExecutionPolicy Bypass -File tools\shot.ps1 -Screen 5 -All`; the PNGs go to `shots\`. To run the
framework smoke test, use `tools\shot.ps1 -Screen 1 -SelfTest`.
