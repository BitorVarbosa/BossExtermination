# DyingHero UI, screens, map panel and spring hover juice: research note

Reader topic: every screen and panel of DyingHero (DH), its map panel, its tooltips, and above all its **spring
effects on hover** (which the user wants in Boss Extermination, BE), plus the rest of DH's juice (tweens, Feel
feedbacks, damage numbers, camera, transitions, cursor, sound, fonts, palette). Read on 2026-11-23 from the DH tree on
disk. Code, prefabs and scenes win over intent; every number below comes from a `.cs` file or a serialized YAML value.

Path conventions: a path with no prefix is relative to the DH root
(`C:\Users\vitor\OneDrive\Documentos\Unity\DyingHero`). `DD:` = DailyDungeonGodot root, `BE:` = BossExtermination
root. "u" = Unity world unit. In DH one board cell is about 1 u, and DH art is 128 px per unit
(`Assets/Sprites/frames_black_simplified.aseprite` and `Characters/bosses.aseprite` import at 128 PPU), so **DH world
values × 128 ≈ BE pixels on a 128-px grid**. Times are seconds.

Related notes in `BE:docs/research/`: `dh_gameplay.md` (DH rules), `dd_arch_juice.md` (DD juice spine, DD springs §2.10),
`dd_ui_tooltips.md` (DD tooltips, minimap, map overlay). This note does not repeat them; it goes deeper on DH's UI and
gives the exact spring math needed to rebuild DH's feel in GDScript.

**In one paragraph.** DH's whole "juice" comes from four Unity plugins: **AllIn1 Springs Toolkit** (damped springs on
transforms: the hover wobble of every board card, the icon that lags its frame, slot and button pops, the tooltip pop,
panel slides, the camera zoom-in), **Feel / MMFeedbacks** (hit flicker, shakes, camera impulse, 0.02-s freeze frame,
label punches, popup open/close, the scene wipe), **DOTween** (0.2-s OutQuint moves, the attack bump, tooltip fades)
and **Damage Numbers Pro** (floating numbers). The hover feel is: when the cursor enters a board cell holding something
(not the hero), the card's **frame gets a rotational kick of ±120 °/s toward the cursor's side** (≈5° peak, rest in
≈0.65 s) and its **sprite gets a scale kick of −3/s** (squash to 0.874, rebound to 1.03), while the sprite also follows
the frame through stiffer springs (rotation k 600 / c 16, position k 800 / c 40), so it trails the frame by up to
≈0.4 u (≈51 px) when the card moves. Nothing happens on hover exit or click. DH's UI itself is thin: Main menu,
Level (boss) + Character selection, a HUD with two spring-driven side panels, a placeholder map panel (hero and boss
icons only, no fog), a pause panel, artifact popups, Victory/Game Over panels, and a cursor-following tooltip. DD
already has a GDScript spring (`DD:scripts/ui/framework/ui_spring.gd`) but it rounds to whole pixels and treats 0.45 as
"at rest", so it **cannot** play DH's scale/rotation springs without adding unrounded channels (§5.2).

---

## 1. How it works in play (player-facing rules)

### 1.1 Scene flow and transitions

Build order (`ProjectSettings/EditorBuildSettings.asset`): `MainMenu` → `LevelSelection` → `Game`. Product name
"VeryCoolGame", default 1920×1080, fullscreen (`ProjectSettings/ProjectSettings.asset`).

| From | Action | To | Code |
|---|---|---|---|
| Main menu | PLAY | `LevelSelection` scene | `Assets/Scripts/UI/MainMenu/MainMenuUI.cs` `LoadLevelSelection` |
| Main menu | QUIT | quits | `MainMenuUI.Quit` |
| Level panel | click an unlocked level (boss) tile | Character panel (same scene, panels swap) | `UI/LevelSelection/LevelSelectionUI.cs` `SelectLevel` |
| Level panel | BACK | `MainMenu` scene | `LevelSelectionUI.Back` |
| Character panel | Start (green) | `Game` scene | `CharacterSelectionUI.Confirm` |
| Character panel | BACK | Level panel | `CharacterSelectionUI.Back` |
| Game, pause panel | MAIN MENU / QUIT TO DESKTOP | `MainMenu` / quits | `UI/Pause/PausePanelUI.cs` |
| Victory / Game over | red button (`RestartGame`) | reloads `Game` with the same boss and hero | `UI/EndGame/EndGamePanelsUI.cs` |

Every scene change goes through `Assets/Scripts/Scene/SceneTransitionManager.cs` (a `DontDestroyOnLoad` singleton
inside `Assets/Prefabs/SceneTransition.prefab`, present in all three scenes). It starts `LoadSceneAsync` with
activation held, plays the transition's "in", waits until load progress ≥ 0.9, activates the scene, then plays "out".
A second request while transitioning is ignored. The only transition used is the first child,
`MMFeedbackSceneTransition` ("FeedbackTransition"): a **three-layer slide wipe** (§2.5.5). `ShapeWipeSceneTransition.cs`
declares a class named `CircleWipe` (file/class mismatch, unusable, unused).

### 1.2 Main menu (`Assets/Scenes/MainMenu.unity`)

- A centered logo `LogoLabel` ("Very Cool Game Name", font size 53) typed in by **Febucci Text Animator**:
  typewriter 0.06 s per character, 0.2 s / 0.6 s pauses on punctuation, appearance tag `rdir a=5` (letters fly in
  from random directions), disappearance `fade`.
- Two buttons PLAY and QUIT (`BackgroundButton.prefab`, tinted #1E6F50) in a horizontal layout.
- Intro (`MainMenuUI.Start`): the whole `MenuContainer` is snapped 2× its own height below its place and the button row
  half the screen height below; after 0.15 s the container springs up (k 100, c 8.21), after another 0.10 s the button
  row springs to its place (k 70, c 6). Both overshoot about 23-29 % and settle in about 0.8-1.2 s.
- Also present in every scene: `DynamicCursorManager` (custom cursor), `MicroAudio` (UI sounds), `IngameDebugConsole`
  (dev console; one command `giveItem`, `Assets/Scripts/CustomConsoleCommands.cs`).

### 1.3 Level (boss) selection (`Assets/Scenes/LevelSelection.unity`, `LevelSelection` panel)

- A scrollable grid of 10 `LevelButton` tiles (150×120 px each). Three carry a `MapPresetData`: "Lair of the Dragon"
  (`DragonPreset`), "The Wall of Scales" (`ArmoredLizardPreset`), "Return of the Lich" (`LichPreset`); the other seven
  have none and read **"Locked"** (`LevelButtonUI.ToggleLocked`; it would also paint the tile's background images black,
  but the `BackgroundObjects` container holds no image, so only the text changes).
- Hover a tile: the tile **springs to scale 1.2** (AllIn1 `AllIn1SpringsToolkitSimpleButton`, §2.3), a **boss
  description panel** ("BossDescription", font up to 22) appears with a tiny scale pop, the cursor becomes the
  "Select" cursor. Hover out: back to scale 1, description hidden.
- Click (or keyboard Submit/Select): a scale kick of −10/s (the tile dips from 1.2 to ≈0.78 and rebounds to ≈1.30),
  then `SelectLevel` stores the preset in `GameController.SelectedMap` and swaps to the character panel.
- Panel swap: each panel's `AnchoredPositionSpringComponent` (k 150, c 10) follows an invisible target rect
  (`LevelSelectionPosition`, `CharacterSelectionPosition`) that MMF feedbacks move: the level panel leaves upward
  (target to +609 px above the top in 0.1 s), the character panel arrives from below (snapped to −346 px, target eases
  to rest in 0.2 s with an "overhead" back-ease, the panel springs after it with ≈23 % overshoot). BACK reverses it
  (character panel sinks to −193 px in 0.4 s; level panel drops back in from +615 px).

### 1.4 Character selection (`CharacterSelection` panel, `UI/LevelSelection/CharacterSelectionUI.cs`)

- One `CharacterButton` per entry of `PlayerCharacterDatabase` (2 heroes: `Player_Entity` "Cool Guy",
  `SecondPlayer_Entity`), each a 50×63-px framed portrait with sprite-swap selection and the "Select" cursor.
- The right side shows the selected hero's portrait, name, **Health / Armor / Damage** numbers with icons, and the
  description. Selection is remembered in a static (`PlayerController.PlayerPrefab`) for the next visit.
- Buttons: Start (green #72C068, `Confirm`) and BACK. No difficulty, no abilities preview, no stats beyond the three.

### 1.5 The game screen (`Assets/Scenes/Game.unity`)

UI canvases use a **640×360 reference**, Scale With Screen Size, match width (`CanvasScaler` on HUDCanvas,
PopupsCanvas, TooltipCanvas). Layout (sorting: HUD 0, Popups 10, Tooltip 10):

```
+--------+-----------------------------------------------+--------+
| X  Y   |                                               | [Map][O]|  <- Options row (Map, Settings/pause)
|--------|                                               |--------|
| Goals: |                                               | Lv badge over face
| -Kill  |              the board (cards)                | XP bar  (icon + cur/req)
|  the   |      camera ortho size 4 (8 u tall),          | Armor/Damage numbers + icons
|  Lich  |      ≈10 cells wide × 6 cells tall visible    | Life bar (icon + max/cur)
|  0/1   |                                               |--------|
|--------|                                               | [SKILL] (cooldown count)
|Timeline|                                               |--------|
|  ||    |                                               | Artifacts: 4 rows × 2 slots
| Turn:N |                                               |        |
|Doomsday|                                               |        |
|  300   |                                               |        |
+--------+-----------------------------------------------+--------+
 LeftPanel 82 px                                          RightPanel 80 px
```

- **Left panel** (`HUDCanvas/LeftPanel`): Coordinates (hero cell X and Y, `UI/HUD/CoordinatesUI.cs`), Goals
  (`"Goals:\n-{Description} {Progress}/{Total}"`, e.g. "-Kill the Lich 0/1", `UI/HUD/GoalListUI.cs`), Timer
  (`UI/HUD/TurnTimerUI.cs`): a vertical timeline with one section per round (6), a pointer that moves down by
  `TurnNumber / MaxTurns`, "Turn: N" and "Doomsday\n300".
- **Right panel**: Options row (Map button, Settings button that opens the pause panel), portrait panel (level number
  badge over a static face image, XP bar with "current / required", armor and damage numbers with icons, life bar with
  numbers), Skill panel (one SKILL button with a turn countdown; ready state at the hero's STANDBY phase,
  `UI/HUD/PlayerSkillUI.cs`), Artifact panel (8 slots, 4 rows × 2, "Artifacts" label).
- Bars and numbers update instantly (no tween, no ghost bar). Every HUD element has a header-only tooltip
  ("Life", "Level", "Experience", "Armor", "Damage", "Map", "Options"; `DefaultTooltipTrigger`).
- **HUD intro**: at game start both side panels slide in from off-screen (their target rects tween from ∓200 px to
  rest in 1.2 s, EaseOutQuintic; the panels follow on a very bouncy x-spring that is clamped at the rest position, so
  they "slam" into place and stop).
- **HUD knock**: when the hero takes damage (`Assets/Scripts/Player/PlayerEvents.cs` UnityEvent), the right panel gets
  x velocity +100 px/s and the left −100 px/s: both jolt ≈5.5 px outward and slam back (§2.3).

### 1.6 The board's cards (`Assets/Prefabs/MapElements/MapElement.prefab` and variants)

Every board element is a **card**: a `Background` frame sprite (128×160 px, 1 × 1.25 u) with a different frame per
category (Weak, Average, Strong, Boss, Item, Obstacle; `frames_black_simplified.aseprite`) and an `ElementSprite`
child (the character/item art, 1 u; heroes and monsters are 32-px art shown at 4×, bosses 128-px art). Cells are
**1.05 u × 1.3 u** apart (`ScriptableObjects/Resources/MapData.asset` `_worldPositionMultiplier`), so cards have small
gaps. Living things (`MapElementEntity.prefab`) add four always-visible corner badges (`Map/MapElementEntityLabels.cs`):

| Corner (local pos) | Badge | Text colour | Shown when |
|---|---|---|---|
| top-left (−0.39, 0.51) | heart icon + current HP | #F5555D | HP > 0 |
| top-right (0.39, 0.51) | shield icon + Armor | #8FD3FF | Armor > 0 |
| bottom-right (0.39, −0.51) | sword icon + Damage | #FFC825 | Damage > 0 |
| bottom-left (−0.39, −0.51) | status icons, 0.25 u apart | — | per status |

These badges are DH's only "enemy info": **world entities have no tooltip in DH**.

### 1.7 Hover on the board: the spring wobble (exact behaviour)

- Detection (`Assets/Scripts/Map/MapElementSelector.cs`, polled every frame): cursor → world point → divided by the
  cell pitch (1.05, 1.3) → rounded to a cell → the element in that cell. Hover is **per cell**, not per pixel, and it
  **ignores UI** (cards under an open panel still react).
- When the hovered cell's element changes: the old one gets `ToggleHighlighted(false)` (does nothing visible), the new
  one (if it is not the hero) gets `ToggleHighlighted(true)` → `MapElement.OnMouseEnter` →
  `Map/MapElementSprings.HandleMouseEnter`:
  - **frame wobble**: if the cursor is left of the card centre, angular velocity +0.8 × 150 = **+120 °/s** (counter-
    clockwise on screen: the top leans toward the cursor), else −120 °/s; spring k 150, c 10. Per frame at 60 fps:
    1.7 3.0 4.0 4.6 5.0 5.0 4.9 4.6 4.1 3.6 3.0 2.3 1.7 1.1 0.6 0.1 −0.3 … −1.1 (≈0.35 s) … 0 (≈0.6 s) degrees.
  - **sprite squash**: scale velocity (−3, −3, 0)/s on the sprite's spring (k 150, c 10): 0.958 0.925 0.901 0.885
    0.876 **0.874** 0.878 … 1.0 (0.27 s) … **1.029** (0.37 s) … 1.0 (≈0.6 s).
  - the sprite's rotation **follows the frame** with its own spring (k 600, c 16), so it overshoots the frame: peaks
    **6.2°** at 0.13 s, then −1.6°, rest ≈0.65 s.
- Nothing on hover exit (`HandleMouseExit` is empty), nothing on click. Hovering the same card again re-kicks it
  (kicks add to a running spring). Sweeping the cursor across a crowd makes a wave of wobbles.
- Quirk: moving from card A onto the hero's cell and back onto A does not re-kick A (`_lastElementHighlighted` keeps A).

### 1.8 Hover and press in the UI

| UI element | Hover enter | Hover exit | Press | Source |
|---|---|---|---|---|
| Artifact slot icon (HUD, popups) | target scale **1.2** (k 300, c 10: peaks 1.275) + rotation kick +0.5 → **+75 °/s** CCW (≈3.1°) | target scale 1.0 (dips to 0.925) | — | `UI/Artifacts/ArtifactSlotUI.cs`, `Prefabs/UI/Artifact/ArtifactSlot.prefab` |
| Level (boss) tile | target scale (1.2, 1.2, 1) (k 150, c 10: peaks 1.246) + description pop | target scale 1 | scale kick (−10, −10, 0)/s: 1.2 → 0.78 → 1.30 → 1.2 | `Plugins/AllIn1SpringsToolkit/Scripts/Utils/AllIn1SpringsToolkitSimpleButton.cs`, `Prefabs/UI/LevelSelection/LevelButton.prefab` |
| Text buttons (`BackgroundButton`) | colour tint 0.96 (fade 0.1 s), "Select" cursor | normal tint | tint 0.78; click sound `Audio/UI/SimpleButton.wav` | `Prefabs/UI/BackgroundButton.prefab`, `Scripts/Audio/ButtonOnClickSound.cs` |
| Icon buttons (Map, Settings) | tint #5AC54F | #858585 | #134C4C | `Prefabs/UI/BackgroundIconButton.prefab` |
| Character portrait button | sprite swap, "Select" cursor | — | — | `Prefabs/UI/LevelSelection/CharacterButton.prefab` |
| Tooltip (any) | appears after 0.2 s with a scale pop (+3/s: peaks 1.126) and a 0.2-s fade | fades out 0.2 s | — | `UI/Tooltip/*.cs` |

There is no hover sound anywhere, and plain text buttons have no spring (only tint + cursor + click sound).

### 1.9 Tooltips (DH)

- `TooltipTrigger` (abstract, `IPointerEnterHandler/ExitHandler`): on enter, if `CanShow`, a DOTween delayed call
  shows the tooltip **after 0.2 s**; on exit the call is killed and the tooltip hides.
- `TooltipSystem.Show(header, body)`: activates the single `Tooltip`, sets texts, CanvasGroup alpha 0 → 1 in **0.2 s**
  (`DOFade`). `Hide`: alpha → 0 in 0.2 s, then deactivated.
- `Tooltip.OnEnable`: refreshes layout and position and **kicks the scale spring by +3/s** (the pop). Layout: a
  `LayoutElement` caps the width at **150 px** (enabled only when the header or body is wider). Header font 12, body
  10, sliced panel sprite from `Sprites/UI/panels.aseprite`.
- Position: every frame (builds only; in the Editor only on enable) `pivot = mouse / screen size` and
  `position = mouse`: near the left edge it opens to the right of the cursor, near the right edge to the left, and in
  the middle of the screen it is **centred on the cursor** (it covers what you point at).
- Triggers: `DefaultTooltipTrigger` (serialized header/body), `PlayerSkillTooltipTrigger` (skill name/description),
  `ArtifactSlotTooltipTrigger` (artifact name/description, only when the slot holds one), `MapIconTooltipTrigger`
  (icon name, empty body).

### 1.10 Map panel (`Prefabs/UI/MapPanel.prefab`, `UI/Map/MapPanelUI.cs`, `MapIconUI.cs`)

- Opened by the HUD **Map** button (`GameObject.SetActive(true)` on the panel), closed by its **Close** button
  (`PanelUI.Hide`). No key binding.
- It is a `PopupPanel` variant: a 231×205-px content box over a full-screen dimmer, rising in and sinking out
  (§2.5.1).
- Contents: a flat slate rectangle (#424C6E) and **10×10-px icons placed linearly by grid position** (§2.11). Only
  elements carrying a `MapElementIcon` component get an icon: **the hero** (heart icon, tooltip "Player") and **the
  boss** (green skull icon, tooltip **"Dragon" for every boss**, because the base `Enemy_Boss.prefab` value is never
  overridden). No terrain, no monsters, chests, obstacles; **no fog of war, no exploration memory, no reveal**.
- Icons are created on first open (and for elements inserted later), positioned on every open, never moved while open
  and **never removed** (a destroyed element leaves an icon whose `Source` is null: NullReferenceException on the next
  open). The comment in the code says it all: "Currently the Map UI should display: Boss/Goals, Player".

### 1.11 Pause / options panel (`Prefabs/UI/PausePanel.prefab`)

- Opened by the HUD Settings icon (`PausePanelUI.Show`). Buttons: RESUME (`PanelUI.Hide`), SETTINGS (no handler, a
  stub), MAIN MENU, QUIT TO DESKTOP. No Esc key, no settings exist.
- It does not pause anything (the game is turn-based) and **keyboard movement still works under it**: only mouse
  clicks are blocked over UI (`Player/PlayerInput.cs` checks `IsPointerOverGameObject` for clicks only).

### 1.12 Artifact popups (a dropped feature, but a reusable pattern)

- Chest (`Map/Actions/ChestOpenAction.cs`) → **choose 1 of 3** artifacts (`ArtifactSelectionPopup`, 3
  `ArtifactButton`s with icon, name, description; plus Discard).
- Any artifact gained → `ArtifactAddedPopup` (icon, name, description; "Equip" or "Replace" when 8 are worn; Discard).
- Equipping with 8 worn → `ArtifactReplacePopup` (8 slot buttons; hovering a slot previews its text, clicking selects
  it; Replace / Discard).
- All are `PopupPanel` variants with the same rise/sink animation; panels form a focus stack (`UI/PanelUI.cs`).

### 1.13 End of game

`GameController.EndGame(win)` → `EndGamePanelsUI` activates `VictoryPanel` ("VICTORY", 52 pt) or `GameOverPanel`
("GAME OVER"), both `PopupPanel` variants with one red button wired to `RestartGame` (its label inherits the red
prefab's **"Discard"**, a placeholder bug). `UI/EndGame/GameOverPanelUI.cs` (defeat reason "Too late! The world is
already lost" vs "You Died") exists but is **attached to nothing**: the reason is never shown.

### 1.14 Hit, block, death and number feedback (board entities)

| Event (`Map/MapElementHealth.cs`) | What the player sees |
|---|---|
| Takes damage (`_onTakeDamage` → `DamageFeedback` MMF_Player) | sprite **flickers red** (#EA323C) for 0.2 s (2 blinks), card **shakes** 0.1 s, **camera impulse** (0.2 s), **0.02-s freeze frame**, HP badge **punches** (font +2.5 over 0.3 s, colour tween 0.4 s), card **squashes horizontally** (Feel spring bump, x scale ≈0.63 at 0.03 s, back by 0.13 s), **1 blood decal** on the ground within ±0.6 u, small blood particle splatter, a **"−N" number** pops (orange→red and bigger with the value) |
| Fully blocked by armor (`_onResistDamage` → `BlockFeedback`) | sprite flickers **cyan** (#94FDFF), camera impulse, freeze 0.02 s, Armor badge punch, a **shine sweep** across the sprite (shader `_ShineLocation` 0→1 in 0.8 s), card scale shake 0.4 s. (A "BLOCK" pop prefab exists but is not assigned.) |
| Dies (`_onDeath` → `DeathFeedback`) | as damage but with **3 decals** and the **big** splatter; the GameObject is destroyed after `_destroyDelay` (0 → next frame) |
| Healed | "+N" green (#99E65F) number |
| Gains XP | "+N xp" yellow (#FFEB57) number, 1.0 s |
| Levels up | "LEVEL UP" pink (#F389F5) text, 1.5 s, follows the entity |

Blood decals persist for the whole run (pooled, never expire), each new one drawn above the previous ones.

### 1.15 Movement, attack and the hero's input buttons

- Moves: `transform.DOMove(target, 0.2 s).SetEase(Ease.OutQuint)` (`Map/MapElement.cs`, `MOVE_DURATION` 0.2).
- Attack / interact "bump": a sequence: 0.1 s OutQuint to 75 % of the way to the target (the hit resolves at that
  moment), then 0.2 s OutQuint back.
- Because the sprite follows the frame on a spring (k 800, c 40, effectively ζ ≈ 0.89 at 60 fps), the sprite **trails
  the frame by up to 0.40 u (≈51 px) 2 frames into a move** and catches up in ≈0.2 s without overshoot: a jelly drag.
- Four `InputButton`s (Up/Down/Left/Right, `Assets/Prefabs/Player/InputButton.prefab`) sit on the 4 neighbour cells
  of the hero: translucent squares (alpha 0.75) with a hologram/flicker shader, **green #99E65F** when the cell is empty
  or interactable, **red #EA323C** when it holds something with health. Clicking one moves/attacks that way; WASD,
  arrows and gamepad do the same. They hide while the hero moves and come back at the hero's next ACTION phase.
- Enemy turn: all enemy actions of the same `ActionOrder` run in the same frame; the turn waits for the longest
  `ActionTime` (mostly 0, one 0.8) → monsters all step at once with the same 0.2-s tween.

### 1.16 Camera (`Assets/Scripts/Camera/CameraController.cs`)

Cinemachine 3: `CinemachineCamera` (ortho size 4) with `PositionComposer` damping (0.5, 0.5), `Confiner2D` (box =
map bounds + margins, damping 0.5, slowing distance 5), `ImpulseListener` (gain 1, for hit shakes). It follows a
`CameraTarget` moved to the hero's cell when a move starts and at the hero's END phase. At game start the ortho size
springs from **8 to 4** (k 150, c 10): it overshoots to **3.09** at 0.27 s and settles ≈0.8 s, a punchy zoom-in.
Background colour #1E6F50 (dark green).

### 1.17 Cursor, sound, fonts, palette, shaders

- Cursor (Easy Dynamic Cursor): default `Sprites/Icons/Cursor/Cursor Pointer.png`; `Cursor Select.png` over anything
  with a `DynamicCursorTrigger` (text buttons, level tiles, character buttons, the hero's input buttons).
- Sound: a single clip, `Audio/UI/SimpleButton.wav`, on text-button clicks (`MicroAudio.PlayUISound`, volume 1,
  pitch 1). No music, no hover, hit or ambience sounds.
- Font: **CelticTime SDF** (`Fonts/NbPixelFontBundle_v1_0/`, 22 pixel fonts in the bundle) on 44 of 45 TMP texts,
  including world badges and damage numbers. `karmatic-arcade` is imported but unused.
- Palette: mostly **ENDESGA 64** (table §2.13).
- Shaders: **AllIn1SpriteShader** on the card sprite (`Materials/Material_ElementSprite.mat`, keyword `SHINE_ON`, used
  by the block shine) and on the input buttons (`Materials/Player/Material_InputButtonVisual.mat`: `FLICKER_ON`,
  `GRADIENT2COL_ON`, `HOLOGRAM_ON`).

---

## 2. Data & numbers

### 2.1 AllIn1 Springs Toolkit: the exact math (`Assets/Plugins/AllIn1SpringsToolkit/Scripts/`)

**Per scalar value** (`BaseSprings/SpringLogic.cs:20-33`), semi-implicit Euler:

```
a = k · (target − x) − c · v          k = "force" (stiffness), c = "drag" (damping)
v = v + a · h
x = x + v · h
```

| Item | Rule | Source |
|---|---|---|
| Defaults | k 150, c 10 (`Spring` unified and `SpringValues` per axis) | `BaseSprings/Spring.cs:38-40`, `SpringValues.cs:34-39` |
| Unified vs per-axis | `unifiedForceAndDrag` true → one k/c for all axes; false → each `SpringValues` has its own `force`/`drag` | `SpringLogic.cs:11-12` |
| When | `SpringComponent.LateUpdate` integrates; `TransformSpringComponent.Update` / `AnchoredPositionSpringComponent.Update` write the transform (so the drawn value is one frame behind the integration) | `SpringsComponents/SpringComponent.cs:133-195`, `TransformSpringComponent.cs:173-183` |
| Time step | `dt = Time.deltaTime` (scaled; `useScaledTime` 1 everywhere). With `doFixedUpdateRate` (on) and `springFixedTimeStep` **0.0166**: if dt > 0.0166, `n = round(dt / 0.0166)` and the frame is split into steps of 0.0166 (the last one the remainder); else one step of dt. At 60 fps (dt 0.01667) that is **one step of 1/60 s** | `Scripts/Resources/SpringsToolkitSettings.asset`, `SpringComponent.cs:239-247` |
| Kick | `AddVelocity(dv)`: v += dv, ignored on a disabled axis (`update` 0) | `SpringValues.cs:64-70` |
| Set velocity | `SetVelocity(v)`: replaces v (works even on a disabled axis, which then never moves) | `SpringValues.cs:129-132` |
| Target | `SetTarget(t)`; with `useTransformAsTarget` the target is read from `targetTransform` every frame | `TransformSpringComponent.cs:179-199` |
| Equilibrium | `ReachEquilibrium()`: x = target, v = 0 | `SpringValues.cs:41-45` |
| Clamp | only when the spring's `clampingEnabled` is on: `clampTarget` clamps the target to [min, max]; `clampCurrentValue` clamps x; `stopSpringOnCurrentValueClamp` then sets v = 0 | `SpringLogic.cs:35-57` |
| Rest thresholds (events only) | velocity ≤ 0.01, distance ≤ 0.005, change ≥ 0.01 | `Other/SpringsToolkitConstants.cs` |
| **Quirk** | the axis loop `return`s (not `continue`s) at the first disabled axis: axes after a disabled one are never integrated. Every DH spring disables only its **last** axis (z), so it is harmless | `SpringLogic.cs:9` |
| Rotation spring | 9 values: forward (3), local euler axis in **degrees** (3), up (3). `AddVelocityRotation(e)` adds **e × 150 °/s** to the euler axis (`velocityFactor` 150). A step may change the euler axis by at most 80° and the orientation by at most 80° when it jumps more than 15° | `BaseSprings/SpringRotation.cs:394-398`, `485-505` |
| Scale/position springs | 3 values (x, y, z); `SetTargetScale(float f)` = target (f, f, f) | `BaseSprings/SpringVector3.cs`, `SpringsAPI/TransformSpringComponentAPI.cs:58-67` |

**Continuous equivalent:** ω0 = √k, ζ = c / (2√k), f = √k / 2π. **Discrete reality at 60 fps:** one step multiplies
the energy by (1 − c·h), so the effective damping is c_eff = −ln(1 − c·h)/h: c 10 → 10.9, c 16 → 18.6, **c 40 → 65.7**.
Stiff, well-damped springs are noticeably more damped in DH than their nominal values (table §2.4).

### 2.2 Every spring component in DH (serialized values)

`k/c` = unified force/drag; "axes" = enabled `update` flags (x, y, z); target "own" = the follower's start value.

| Object (file) | Component | Channel | k / c | Axes | Target | Clamp | Driven by |
|---|---|---|---|---|---|---|---|
| `MapElement/Background` (`Prefabs/MapElements/MapElement.prefab`) | TransformSpring (world) | rotation | 150 / 10 | all | own (0°) | — | hover kick ±0.8 (×150) |
| same | | scale | 150 / 10 | x, y | own (1) | — | (nothing; also written by Feel squash, §2.6) |
| same | | position | disabled | | | | |
| `MapElement/Background/ElementSprite` | TransformSpring (world, `useTransformAsTarget`, target = Background) | position | **800 / 40** | x, y | Background world position, every frame | — | follows the card's DOTween moves |
| same | | rotation | **600 / 16** | all | Background world rotation | — | follows the frame wobble |
| same | | scale | 150 / 10 | all | Background localScale | — | hover kick (−3, −3, 0) |
| `ArtifactSlot/ArtifactIcon` (`Prefabs/UI/Artifact/ArtifactSlot.prefab`) | TransformSpring | scale | **300 / 10** | all | own (1) | — | hover target 1.2 / exit 1.0 |
| same | | rotation | 150 / 10 | all | own | — | hover kick +0.5 (×150 = 75 °/s) |
| `LevelButton` (`Prefabs/UI/LevelSelection/LevelButton.prefab`) | TransformSpring + `AllIn1SpringsToolkitSimpleButton` | scale | 150 / 10 | x, y | (1,1,1) / highlighted (1.2,1.2,1) | — | hover/select target, press kick (−10,−10,0) |
| same | | rotation | 150 / 10 | all | identity (highlightedRotation 0, press add 0) | — | (no visible effect) |
| `LevelButton/BackgroundObjects` | TransformSpring | scale | 150 / 10 | all | own | on: x, y in [0, 2] | `LevelButtonUI._onMouseEnter` `SetVelocityScale(10)` (empty container: invisible) |
| `BossDescription` (`Scenes/LevelSelection.unity`, in-scene addition) | TransformSpring | scale | 150 / 10 | all | own | — | `_onLevelDescriptionShow` `SetVelocityScale(0.5)` (+0.02: barely visible) |
| `TooltipCanvas/Tooltip` (`Scenes/Game.unity`) | TransformSpring | scale | 150 / 10 | all | own | — | `Tooltip.OnEnable` `AddVelocityScale(3,3,3)` |
| `MainMenuCanvas/MenuContainer` (`Scenes/MainMenu.unity`) | AnchoredPositionSpring | anchored pos | **100 / 8.21** | x, y | set by code | — | `MainMenuUI.Start` |
| `MenuContainer/MenuButtonsLayout` | AnchoredPositionSpring | anchored pos | **70 / 6** | x, y | set by code | flags set, master off | `MainMenuUI.Start` |
| `Canvas/LevelSelection`, `Canvas/CharacterSelection` (`Scenes/LevelSelection.unity`) | AnchoredPositionSpring (`useTransformAsTarget`) | anchored pos | 150 / 10 | x, y | `LevelSelectionPosition` / `CharacterSelectionPosition` rects, moved by MMF | — | panel show/hide feedbacks |
| `HUDCanvas/LeftPanel` (`Scenes/Game.unity`) | AnchoredPositionSpring (`useTransformAsTarget` → `LeftPanelPosition`) | anchored x | per axis **300 / 1** | x only | rest x = 39 | **x in [−200, 39], stop on clamp** | HUD open MMF; `PlayerEvents` hit `SetVelocity(−100)` |
| `HUDCanvas/RightPanel` | same (→ `RightPanelPosition`) | anchored x | **300 / 1** | x only | rest x = −40 | **x in [−40, 200], stop on clamp** | HUD open MMF; hit `SetVelocity(+100)` |
| `Cameras` (`Scenes/Game.unity`) | FloatSpring | ortho size | 150 / 10 | — | 4 (current set to 8) | — | `CameraController.Start`, read in `LateUpdate` |

Unused: `SetStateTransformSpringComponent`, Color/Rotation/UiSlider/CamFov/ShaderFloat/Vector springs. A leftover
serialized field `_transformSpring` on `InputButton.prefab` shows the input buttons once had a spring too.

### 2.3 Event → impulse table (DH as built)

| Event | Spring(s) | Operation | Value (units) | Visible result (60 fps) |
|---|---|---|---|---|
| Cursor enters a board cell holding a non-hero element | Background rotation (150/10) | `AddVelocityRotation(forward or back × 0.8)` | **±120 °/s** (cursor left of centre → +z = CCW) | tilt 5.0° at 0.08-0.10 s, counter-swing −1.1° at ≈0.35 s, rest ≈0.6 s |
| same | ElementSprite scale (150/10) | `AddVelocityScale(Vector2.one × −3)` | **(−3, −3, 0)/s** | 0.874 at 0.10 s, 1.029 at 0.37 s, rest ≈0.6 s |
| same (secondary) | ElementSprite rotation (600/16) follows Background | target = frame angle | — | peak 6.2° at 0.13 s, −1.6° at 0.35 s |
| Cursor leaves the cell | — | nothing | — | — |
| Card moves (DOMove 0.2 s OutQuint) | ElementSprite position (800/40) follows Background | target = frame position | — | sprite lags ≤0.40 u (≈51 px) at 0.03 s, caught up by ≈0.2 s |
| Attack bump (0.1 s to 75 %, 0.2 s back) | same | — | — | lag ≤0.42 u at 0.03 s |
| Artifact slot pointer enter | icon scale (300/10) + rotation (150/10) | `SetTargetScale(1.2)` + `AddVelocityRotation(forward × 0.5)` | target 1.2, **+75 °/s** (always CCW) | scale 1.017 1.046 1.083 1.124 1.164 1.201 1.231 1.254 1.268 **1.275** … 1.172 … 1.2; tilt ≤3.1° |
| Artifact slot pointer exit | icon scale | `SetTargetScale(1)` | 1.0 | 1.183 … **0.925** (0.17 s) … 1.028 … 1.0 |
| Tooltip becomes active | tooltip scale (150/10) | `AddVelocityScale(Vector3.one × 3)` | **+3/s** | 1.042 1.075 1.099 1.115 1.124 **1.126** … 0.971 (0.37 s) … 1.0 |
| Level tile pointer enter / select | tile scale (150/10) | `SetTargetScale(1.2, 1.2, 1)` | 1.2 | **1.246** at 0.27 s, 1.190 at 0.52 s, 1.2 |
| Level tile pointer exit / deselect / disabled | tile scale | `SetTargetScale(1, 1, 1)` | 1.0 | dips ≈0.954 |
| Level tile click / Select / Submit | tile scale | `AddVelocityScale(−10, −10, 0)` | **−10/s** | from 1.2: 1.061 0.951 0.870 0.816 0.787 **0.780** … 1.296 (0.37 s) … 1.2 |
| Level tile Submit (keyboard) | | Pressed, Selected, then Normal after **0.07 s** | | |
| Level tile pointer enter (UnityEvent) | BackgroundObjects scale | `SetVelocityScale(10)` + `SetVelocityPosition(2)` on a missing target | | invisible (empty container) |
| Boss description shown | BossDescription scale | `SetVelocityScale(0.5)` | +0.5/s | +0.02 |
| Hero takes damage (`PlayerEvents._onPlayerTakeDamage`) | RightPanel x / LeftPanel x (300/1, clamped) | `SetVelocity(+100)` / `SetVelocity(−100)` | ±100 px/s | ≈5.5 px outward at 0.08 s, slams back into the clamp at rest and stops dead |
| Game starts (HUD `OpenFeedback`, AutoPlayOnStart) | panel targets | MMF_Position from x ∓200 px to rest, **1.2 s EaseOutQuintic** | | panels slide in and slam to rest |
| Game starts (`CameraController.Start`) | FloatSpring ortho | current 8, target 4 | | 7.83 7.53 7.14 … **3.09** (0.27 s) … 4.21 (0.53 s) … 4 |
| Main menu starts (`MainMenuUI.Start`) | MenuContainer / MenuButtonsLayout | snap to y = −2 × height / y = −Screen.height/2 (screen pixels), then after 0.15 s / +0.10 s target 0 / original | | 23 % / 29 % overshoot; settle ≈0.8 s / ≈1.2 s |

### 2.4 Response numbers (simulated with DH's integrator at 60 fps)

`f_eff`, `ζ_eff` = the continuous spring that matches DH's discrete 1/60-s steps (use these to reproduce DH with a
smaller step, e.g. DD's 1/240 s). Overshoot = for a step of the target; settle = last time outside ±2 % of the step;
kick peak = displacement per 1 unit/s of velocity kick (multiply by the kick).

| Spring (k / c) | f_nom (Hz) | ζ_nom | f_eff (Hz) | ζ_eff | Overshoot | Settle 2 % (s) | Kick peak (×kick) | at (s) | Kick fades <5 % (s) |
|---|---|---|---|---|---|---|---|---|---|
| 150 / 10 (default: frame wobble, sprite squash, tooltip, level tile, camera, LS panels) | 1.95 | 0.408 | 2.04 | 0.426 | 22.9 % | 0.63 | 0.0420 | 0.100 | 0.65 |
| 300 / 10 (artifact slot scale) | 2.76 | 0.289 | 2.89 | 0.301 | 37.3 % | 0.60 | 0.0339 | 0.067 | 0.62 |
| 800 / 40 (sprite follows frame position) | 4.50 | 0.707 | 5.87 | 0.894 | 0.2 % | 0.12 | 0.0062 | 0.033 | 0.13 |
| 600 / 16 (sprite follows frame rotation) | 3.90 | 0.327 | 4.24 | 0.349 | 31.8 % | 0.40 | 0.0210 | 0.050 | 0.33 |
| 100 / 8.21 (menu container) | 1.59 | 0.411 | 1.65 | 0.425 | 22.9 % | 0.80 | 0.0528 | 0.117 | 0.82 |
| 70 / 6 (menu buttons) | 1.33 | 0.359 | 1.37 | 0.368 | 28.9 % | 1.23 | 0.0690 | 0.150 | 1.05 |
| 300 / 1 (HUD side panels; clamp + stop makes it a single bump) | 2.76 | 0.029 | 2.78 | 0.029 | 91.9 % | 7.7 (unclamped) | 0.0549 | 0.083 | 6.0 (unclamped) |

Frame-rate note: DH's springs are frame-rate dependent above 60 fps (at 144 fps each frame is one smaller step, so the
same spring is a little springier, closer to the nominal values); below 60 fps they are sub-stepped at 0.0166 s.

### 2.5 Feel (MMFeedbacks) timelines

MMTweenCurve indices (`Plugins/Feel/MMTools/Core/MMTween/MMTween.cs`): 4 EaseInCubic, 10 EaseInQuintic, 11
EaseOutQuintic, 19 EaseInOverhead, 20 EaseOutOverhead. "Overhead" is a back ease with back = 1.6:
`EaseIn_Overhead(t) = t²·(2.6t − 1.6)`, `EaseOut_Overhead(t) = 1 − EaseIn_Overhead(1 − t)` (overshoots ≈10 %)
(`MMTweenDefinitions.cs:175-184`). A zero-slope `AnimationCurve` (0,0)→(1,1) = smoothstep 3t² − 2t³.

#### 2.5.1 Popup panels (`Prefabs/UI/PopupPanel.prefab`, `PanelOpenFeedback.prefab`, `PanelCloseFeedback.prefab`)

PopupPanel = `PanelUI` + CanvasGroup; children `Content` (254.6×151.2 px by default, sliced panel sprite),
`BlackBackground` (#1A1932 at α 0.6, filling the popup's root rect: full screen for MapPanel and GameOverPanel,
330×192 px for VictoryPanel, 255×151 px for PausePanel, 275×190-257 px for the artifact popups), `PanelOpenFeedback`,
`PanelCloseFeedback`. `PanelUI._onShow` = `SetActive(true)`;
`_onHideCall` = `PanelCloseFeedback.PlayFeedbacks()`. Variants: MapPanel, PausePanel, VictoryPanel, GameOverPanel,
ArtifactAddedPopup, ArtifactSelectionPopup, ArtifactReplacePopup.

| Feedback | Trigger | Steps |
|---|---|---|
| Open | `AutoPlayOnEnable` (the panel activating) | `Content` moves from **−159 px** (the `InitialPosition` child) to its place in **0.45 s EaseOutOverhead**; `BlackBackground` alpha 0 → **0.6** in **0.35 s EaseInCubic** |
| Close | `PanelUI.Hide()` | OnPlay: CanvasGroup not interactable; `Content` to **−193 px** (`TargetPosition`) in **0.45 s EaseInOverhead**; BlackBackground 0.6 → 0 in **0.45 s EaseInQuintic**; OnComplete: interactable, `SetActive(false)` |

#### 2.5.2 Level selection panels (`Scenes/LevelSelection.unity`)

| Feedback | Steps |
|---|---|
| LevelSelection open (`PanelUI._onShowCall`: SetActive, stop close, play open) | target rect from +615 px (top anchor) to rest in 0.01 s EaseOutOverhead; the panel springs after it (150/10) |
| LevelSelection close | target to +609 px in 0.1 s EaseOutOverhead; then SetActive(false) |
| CharacterSelection open | panel snapped to −346 px (bottom anchor); target to rest in 0.2 s EaseOutOverhead; panel springs after it |
| CharacterSelection close | target to −193 px in 0.4 s EaseOutOverhead; then SetActive(false) |

#### 2.5.3 HUD (`Scenes/Game.unity`, `HUDCanvas/Feedbacks`)

| Feedback | Steps |
|---|---|
| `OpenFeedback` (AutoPlayOnStart) | `LeftPanelPosition` from x −200 → rest, `RightPanelPosition` from +200 → rest, **1.2 s EaseOutQuintic** each (RectTransform space) |
| `DamageFeedback` (**unused**: nothing plays it) | panels ±10 px in 0.1 s, holding pause, back in 0.1 s, freeze frame 0.02 s |

#### 2.5.4 Board entity feedbacks (`Prefabs/MapElements/MapElementEntity.prefab`)

All shake/squash targets are the card's `Background` transform; flickers target the `ElementSprite` renderer.

| Step | DamageFeedback | BlockFeedback | DeathFeedback |
|---|---|---|---|
| Position shake (`MMF_PositionShake` → `MMPositionShaker`) | 0.1 s, speed 20, range 0.3 u, random direction, noise 0.25, attenuation 0→1→0 | — | same as damage |
| Flicker (`MMF_Flicker`, mode Color) | 0.2 s, period 0.1, **#EA323C** | 0.2 s, period 0.1, **#94FDFF** | as damage |
| Camera impulse (`MMF_CinemachineImpulse`) | velocity (5, 5, 0); definition: 0.2 s, amplitude gain 0.2, frequency gain 0.2, envelope attack 0 / sustain 0.15 / decay 0.1, randomized | velocity (5, 5, 5) | (5, 5, 0) |
| Freeze frame (`MMF_FreezeFrame`) | **0.02 s** (timescale threshold 0.1) | 0.02 s | 0.02 s |
| Label colour (`MMF_TMPColor`, Interpolate) | HP badge toward white over 0.4 s | Armor badge | HP badge |
| Label size (`MMF_TMPFontSize`, relative) | HP badge font +0 → **+2.5** → +0 over **0.3 s** (curve peak at t 0.227) | Armor badge | HP badge |
| Squash (`MMF_SpringVector3` Bump → `MMSpringScale`) | bump **(−40, +20, +20)** (§2.6) | — | same |
| Shine (`MMF_ShaderController` OneTime) | — | `_ShineLocation` 0 → 1 over **0.8 s**, reverts | — |
| Scale shake (`MMF_ScaleShake`) | — | 0.4 s, speed 40, range 0.06, main direction (−0.35, 0, 0), noise (0.25, 0.06–0.07, 0) | — |
| Blood decals (`MMF_Events` → `DecalSpawner.SpawnDecals`) | **1** | — | **3** |
| Particles (`MMF_ParticlesInstantiation`, pool 3) | `Prefabs/VFX/VFX_BloodSplatter_Small.prefab` | — | `VFX_BloodSplatter_Big.prefab` |

Decals (`Assets/Scripts/Misc/DecalSpawner.cs`): random offset x, y in [−0.6, 0.6] u, `sortingOrder` = a global
counter (each decal above the previous), 7 sprites (`Prefabs/Decals/BloodDecal1-7.prefab`, pool 10 each, expandable),
no lifetime.

#### 2.5.5 Scene transition (`Prefabs/SceneTransition.prefab`, `Scripts/Scene/MMFeedbackSceneTransition.cs`)

Three full-screen layers on their own canvas (reference 640 px wide): `Texture (2)` #3D3D3D, `Texture (1)` #131313,
`Texture` #000000 (all the same sprite), a transparent `Blocker`, and rect markers Left (x −640), Inside (0),
Right (+640). The coroutine waits `TotalDuration` of each player.

| Phase | Steps (all positions smoothstep) |
|---|---|
| In | Canvas on; the black and dark layers snapped to Left; grey slides Left → Inside in **0.25 s**; dark starts at **+0.10 s**, 0.25 s; black starts at **+0.15 s**, **0.45 s**; Blocker on; **pause 0.6 s**; Blocker off |
| Load | async load until progress ≥ 0.9, then activation |
| Out | black slides Inside → Right in **0.25 s**; grey and dark snapped back to Left; Blocker on; pause 0.25 s; Blocker off |

### 2.6 Feel spring math (MMSpringScale; `Plugins/Feel/MMTools/Core/MMHelpers/MMMaths.cs:8-55`)

```
ω = 2π · frequency
a = −ω² · (x − target) − 2 · damping · ω · v
v += a · h ; x += v · h          (fixed h = 1/60 sub-steps)
Bump(b): v += b                  (MMSpringFloat.cs:189-192)
```

`MMSpringScale` on Death/Damage feedbacks (target = Background), `SeparateAxis` 1: X damping 0.4, frequency 6 Hz;
Y damping 1, 5 Hz; Z damping 0.4, frequency 0 (no restoring force). Simulated bump (−40, +20, +20):

| Axis | Peak | At | Rest (<5 %) | Note |
|---|---|---|---|---|
| X | **−0.366** (scale x ≈0.63) | 0.033 s | 0.13 s | then +0.07 rebound: a sharp horizontal squash |
| Y | −0.016 | 0.017 s | 0.17 s | **no visible stretch**: with h = 1/60, 2ζω·h = 1.05 > 1, the first step reverses the velocity |
| Z | grows forever | — | — | invisible in 2D |

Conflict: the AllIn1 `TransformSpringComponent` on the same `Background` also writes `localScale` every frame (its
scale spring is enabled with target 1). Whichever script updates last wins; there is no execution order set. In a port,
**sum the channels** (hover squash + hit squash) into one scale.

### 2.7 DOTween timings (`Assets/Resources/DOTweenSettings.asset`: default ease OutQuad, autoKill on, safe mode)

| Use | Tween | Source |
|---|---|---|
| Card move | `DOMove(cell, 0.2 s)`, `Ease.OutQuint`, then the next phase | `Map/MapElement.cs:79-91` |
| Bump/attack | Sequence: `DOMove(lerp(from, to, 0.75), 0.1 s, OutQuint)` → resolve → `DOMove(from, 0.2 s, OutQuint)` | `MapElement.cs:93-121` |
| Tooltip show/hide | delayed call 0.2 s; `CanvasGroup.DOFade(1 or 0, 0.2 s)` | `UI/Tooltip/TooltipTrigger.cs`, `TooltipSystem.cs` |
| Destroy after death | `DOVirtual.DelayedCall(_destroyDelay or 0.001 s)` | `Map/MapElementHealth.cs:125-140` |
| Input buttons | hidden 0.001 s after a move starts; shown at the hero's ACTION phase | `Player/PlayerInput.cs` |
| Phase pacing | 0.02 s between non-ACTION phases | `GameController.cs:66-84` |
| Unused | `CircleWipe.DOAnchorPosX(…, 1 s)` | `Scene/ShapeWipeSceneTransition.cs` |

### 2.8 Damage Numbers Pro settings (`Prefabs/NumberPops/*.prefab`, `DamageNumberMesh`)

Common: font CelticTime SDF, size 5 (world), bold, `<mark=#00000053>` (33 % black plate behind each glyph),
fade-in 0.2 s (offset from (0, 0.2), scale from (0.5, 2), cross-scale (1, 0.88), shake (0, 2.5) at 4 Hz), fade-out
0.2 s (scale to 1.75, cross-scale 1.1), "lerp" movement toward a random offset at speed 5, no velocity/gravity,
spawned by `Map/MapElementEntityNumberPop.cs`.

| Prefab | Text | Colour | Lifetime | Lerp offset x / y (u) | Extra | Assigned |
|---|---|---|---|---|---|---|
| Damage Number | `-N` | gradient by value: #ED7614 at 1 → #EA323C at 100 | 0.8 | ±0.2 / 0.7–0.8 | **size × (1 + 9·N/1000)** (1 at 0, 10 at 1000); push stacking (spam group "damage" + the followed entity's id, so numbers stack per entity); follows the entity (`Spawn(pos, n, transform)` turns following on) | yes |
| Healing Number | `+N` | #99E65F | 0.8 | ±0.3 / 0.7–0.8 | size by value; follows | yes |
| Experience Number | `+N xp` | #FFEB57 | 1.0 | ±0.3 / 0.4–0.5 | size by value; does not follow | yes |
| LevelUp Number | `LEVEL UP` | #F389F5 | 1.5 | 0 / 0.5–0.6 | cross-scale fade-in 3; shake on fade-out; follows | yes |
| Block Number | `BLOCK` (size −3) | #94FDFF | 0.8 | 0 / 0.5–0.6 | push | **no** (`_blocked` empty) |

### 2.9 Tooltip numbers

| Item | Value | Source |
|---|---|---|
| Show delay | 0.2 s | `TooltipTrigger.cs:17` |
| Fade in / out | 0.2 s / 0.2 s (CanvasGroup) | `TooltipSystem.cs:20-28` |
| Pop | scale velocity +3 on a 150/10 spring (peak 1.126 at 0.1 s) | `Tooltip.cs:25`, `Game.unity` |
| Max width | 150 px (LayoutElement preferred width; wraps beyond) | `Game.unity` |
| Fonts | header 12, body 10, white | `Game.unity` |
| Placement | pivot = (mouse.x / screen.w, mouse.y / screen.h), position = mouse; no offset, no edge rules | `Tooltip.cs:56-65` |

### 2.10 UI layout numbers (canvas 640×360)

| Element | Rect | Source |
|---|---|---|
| LeftPanel | left edge, full height, 82 px wide, rest x 39 | `Game.unity` |
| Coordinates / Goals / Timer | 92.5–98.3 % / 71.7–92.5 % / 0–71.7 % of the height (7 px side margins); timeline 66×120 px | `Game.unity` |
| RightPanel | right edge, full height, 80 px wide, rest x −40 | `Game.unity` |
| Options / Portrait / Skill / Artifacts | 90.3–100 % / 60–90.3 % / 45.3–60 % / 0–45.3 % of the height | `Game.unity` |
| Portrait sub-blocks | ≈65 px wide | `Game.unity` |
| Popup content | default 254.6 × 151.2 px; Map 231.1 × 205.1; artifact popups 254.6-280 × 259-265 | `PopupPanel.prefab` and variants |
| Popup root (dimmer) | Map, GameOver: full canvas; Victory 330 × 192; Pause 255 × 151; artifact popups 275 × 190-257 | variants' `m_SizeDelta` overrides |
| Level tile | 150 × 120 px | `LevelButton.prefab` |
| Character button | 50 × 62.6 px | `CharacterButton.prefab` |
| Text button | 277.7 × 71.7 px, label 22 pt | `BackgroundButton.prefab` |
| Map icon | 10 × 10 px | `Prefabs/UI/Map/MapIcon.prefab` |
| Board view | ortho 4 → 8 u tall ≈ 6.15 rows of 1.3 u; ≈10 columns between the panels at 16:9 | computed |

### 2.11 Map panel math (`UI/Map/MapPanelUI.cs:68-90`)

```
n.x = lerp(−1, 1, (cell.x − MapLimitsX.min) / (MapLimitsX.max − MapLimitsX.min))
n.y = lerp(−1, 1, (cell.y − MapLimitsY.min) / (MapLimitsY.max − MapLimitsY.min))
icon.anchoredPosition = (MapContainer.rect.size / 2) · n          (icon anchored at the container centre)
```

DH maps are −10..10 on both axes (21 × 21 cells, `ScriptableObjects/MapGenerators/*.asset`), so a cell is ≈1/20 of the
container. `MapContainer` fills the popup content minus 9.25 px; colour #424C6E. Icons: hero = heart
(`AllIcons16x16Outline_3`), bosses = green skull (`AllIcons16x16Outline_15`), name from `MapElementIcon._iconName`.

### 2.12 Camera numbers (`Scenes/Game.unity`, `Camera/CameraController.cs`)

| Item | Value |
|---|---|
| Ortho size | 4 (target); intro from 8 on FloatSpring 150/10 |
| Position composer | damping (0.5, 0.5, 0), dead zone off, hard limits off, centre on activate |
| Confiner 2D | box (|xmin| + |xmax| + 5) × 1.05 by (|ymin| + |ymax| + 1) × 1.3 = 26.25 × 27.3 u on a 21 × 21 map; damping 0.5; slowing distance 5 |
| Impulse listener | gain 1, 2D distance, camera space; reaction amplitude/frequency gain 1, duration 1 |
| Brain | default blend ease 2 s |
| Background | #1E6F50 |

### 2.13 Palette (ENDESGA 64 unless marked)

| Hex | Uses |
|---|---|
| #99E65F | heal numbers; input buttons (empty / interact) |
| #EA323C | hit flicker; input buttons (attack); damage-number gradient end |
| #ED7614 | damage-number gradient start |
| #FFEB57 | XP numbers |
| #FFC825 | damage ("power") badge |
| #F5555D | HP badge |
| #8FD3FF (not ENDESGA) | armor badge |
| #94FDFF | block flicker, BLOCK text |
| #F389F5 | LEVEL UP |
| #1E6F50 | camera background; main-menu buttons |
| #424C6E | map panel background |
| #1A1932 @ 60 % | popup dimmer |
| #657392 | SKILL button normal tint |
| #858585 / #5AC54F / #134C4C | icon button normal / highlighted / pressed |
| #72C068, #E26363 (not ENDESGA) | green (Replace/Start) and red (Discard/Restart) buttons |
| #3D3D3D / #131313 / #000000 | scene wipe layers |
| #00000053 | number "mark" plate |

### 2.14 Fonts and text sizes

| Text | Font, size |
|---|---|
| All UI and world text (44/45 TMP components) | CelticTime SDF (NbPixelFontBundle v1.0) |
| Logo | 53 |
| Victory / Game over | 52.09 |
| Text buttons | 22 (QUIT TO DESKTOP 19.6 auto-size) |
| HUD labels | mostly 14 (12–22) |
| Tooltip | header 12, body 10 |
| World badges | fontSize 2 at scale 3.63 (≈7.3 u-points) |
| Numbers | 5 (world) |

### 2.15 Sprites and import

| Sheet | Size | PPU | Use |
|---|---|---|---|
| `Sprites/Characters/players.aseprite`, `monsters.ase`, `items.aseprite` | 32 px | 32 (1 u, shown at 4×) | heroes, monsters, items |
| `Sprites/Characters/bosses.aseprite` | 128 px | 128 (1 u) | bosses |
| `Sprites/frames_black_simplified.aseprite` | 128 × 160 px, 7 frames | 128 (1 × 1.25 u) | card frames by category |
| `Sprites/Icons/AllIcons16x16*.png` | 96 × 96 sheet of 16-px icons | 32 | badges, map icons, buttons |
| `Sprites/UI/panels.aseprite` | 32 px | 32 | sliced UI panels |
| All | point filtering | | |

### 2.16 Known bugs and quirks in DH's UI (do not port)

1. Map icons are never removed; a destroyed element's icon throws on the next open. Icons move only on open.
2. Every boss's map icon is named "Dragon".
3. Defeat reason text (`GameOverPanelUI`) is not wired; end-panel buttons read "Discard".
4. Pause SETTINGS does nothing; no Esc binding; `PanelUI.HideCurrent()` has no caller.
5. Tooltip centred on the cursor in mid-screen; position frozen in the Editor (`Application.isEditor` branch).
6. Board hover ignores UI; hover is per cell; A → hero → A does not re-kick A.
7. Level tiles' "locked" tint and hover pop target an empty container; a second UnityEvent call has no target.
8. Hit squash Y axis is discretely overdamped (no stretch); two components write the same `localScale`.
9. `DamageFeedback` in the HUD and the "BLOCK" number are unused; `GameOverPanelUI`, `ButtonExtensionColor`,
   `ButtonExtensionSetActive`, `ButtonGroupUI`, `GroupableButtonUI`, `GraphicButtonListener`, `MaintainSiblingIndex`,
   `WorldSpaceCameraSetup`, `ColliderMouseEvents`, `PlayerDistanceSetActive`, `CircleWipe` are attached to nothing.
10. `MainMenuUI` offsets the buttons by `Screen.height / 2` physical pixels inside a 640×360-scaled canvas
    (resolution-dependent distance).
11. AllIn1 `SpringLogic` returns at the first disabled axis.
12. Springs integrate one frame ahead of what is drawn (integration in LateUpdate, write in Update).

---

## 3. Code map

### 3.1 DH UI scripts (`Assets/Scripts/UI/`, 3,171 lines with the juice scripts below)

| File | Lines | Role | Used |
|---|---|---|---|
| `UI/PanelUI.cs` | 193 | Panel focus stack: static active list, `Current`, show/hide/focus/unfocus UnityEvents, 30-Hz `OnUpdatePanel` on the focused panel, `HideCurrent` | yes (all popups, LS panels) |
| `UI/IPanelUIHandler.cs` | 10 | Panel callbacks interface (default methods) | yes |
| `UI/MainMenu/MainMenuUI.cs` | 39 | Spring intro, PLAY, QUIT | yes |
| `UI/LevelSelection/LevelSelectionUI.cs` | 62 | Level grid, description, select, back | yes |
| `UI/LevelSelection/LevelButtonUI.cs` | 69 | Tile: preset, locked label, hover description | yes |
| `UI/LevelSelection/CharacterSelectionUI.cs` | 92 | Hero list, preview, confirm, back | yes |
| `UI/LevelSelection/CharacterButtonUI.cs` | 24 | Hero button | yes |
| `UI/HUD/PlayerHealthBarUI.cs`, `PlayerExperienceBarUI.cs`, `PlayerLevelLabelUI.cs`, `PlayerAmorLabelUI.cs`, `PlayerDamageLabelUI.cs` | 37, 38, 32, 32, 32 | HUD bindings (instant updates) | yes |
| `UI/HUD/PlayerSkillUI.cs` | 67 | Single skill button + cooldown | yes |
| `UI/HUD/TurnTimerUI.cs` | 55 | Doomsday timeline | yes |
| `UI/HUD/GoalListUI.cs` | 34 | Goals text | yes |
| `UI/HUD/CoordinatesUI.cs` | 31 | Hero X/Y | yes |
| `UI/Map/MapPanelUI.cs`, `MapIconUI.cs` | 98, 22 | Placeholder map | yes |
| `UI/Pause/PausePanelUI.cs` | 40 | Pause buttons | yes |
| `UI/EndGame/EndGamePanelsUI.cs` | 32 | Win/lose panels, restart | yes |
| `UI/EndGame/GameOverPanelUI.cs` | 25 | Defeat reason | **no** |
| `UI/Tooltip/TooltipSystem.cs`, `Tooltip.cs`, `TooltipTrigger.cs` | 30, 66, 27 | Tooltip | yes |
| `UI/Tooltip/DefaultTooltipTrigger.cs`, `PlayerSkillTooltipTrigger.cs`, `ArtifactSlotTooltipTrigger.cs`, `MapIconTooltipTrigger.cs` | 13, 33, 22, 12 | Triggers | yes |
| `UI/Artifacts/*.cs` (8 files) | 378 | Artifact popups and slots | yes (dropped feature) |
| `UI/Utils/ButtonExtension.cs` | 91 | Button with state events | yes (no events wired) |
| `UI/Utils/*` (others, incl. `Editor/ButtonExtensionEditor.cs`) | 421 | Colour/active-by-state, groups, sibling index, button replacer | **no** (the editor script only draws `ButtonExtension`'s inspector) |

### 3.2 DH juice scripts, prefabs and scenes

| File | Lines | Role |
|---|---|---|
| `Scripts/Map/MapElementSelector.cs` | 49 | Per-frame hover by cell |
| `Scripts/Map/MapElementSprings.cs` | 34 | Hover kicks (frame rotation, sprite squash) |
| `Scripts/Map/MapElement.cs` | 127 | Hover events, DOTween move and bump |
| `Scripts/Map/MapElementEntityLabels.cs` | 131 | Corner badges, status icons (pooled) |
| `Scripts/Map/MapElementEntityNumberPop.cs` | 55 | Number pops on events |
| `Scripts/Map/MapElementIcon.cs` | 10 | Map icon sprite + name |
| `Scripts/Player/PlayerInput.cs`, `PlayerInputButton.cs`, `PlayerButtonVisual.cs` | 168, 49, 45 | Input, neighbour buttons and their colours |
| `Scripts/Player/PlayerEvents.cs` | 44 | Hero damage/attack/heal UnityEvents (HUD knock) |
| `Scripts/Camera/CameraController.cs` | 65 | Follow target, confiner size, zoom spring |
| `Scripts/Scene/SceneTransitionManager.cs`, `SceneTransition.cs`, `MMFeedbackSceneTransition.cs` | 76, 7, 21 | Async scene loads with transitions |
| `Scripts/Misc/DecalSpawner.cs` | 32 | Blood decals |
| `Scripts/Audio/ButtonOnClickSound.cs` | 19 | Click sound |
| `Prefabs/MapElements/MapElement.prefab` (20 KB), `MapElementEntity.prefab` (154 KB) | | Card hierarchy, springs, feedbacks, badges |
| `Prefabs/UI/PopupPanel.prefab`, `PanelOpenFeedback.prefab`, `PanelCloseFeedback.prefab` | | Popup base and animation |
| `Prefabs/SceneTransition.prefab` (130 KB) | | Wipe |
| `Prefabs/NumberPops/*.prefab` (5 × 21 KB) | | Damage Numbers Pro presets |
| `Scenes/MainMenu.unity` (62 KB), `LevelSelection.unity` (303 KB), `Game.unity` (1.6 MB) | | Screens |

### 3.3 Third-party dependencies (all Unity-only) and their Godot/DD replacements

| DH plugin | What DH uses it for | Godot / DD replacement |
|---|---|---|
| AllIn1 Springs Toolkit (`Assets/Plugins/AllIn1SpringsToolkit`, 102 .cs) | every spring in §2.2 | `DD:scripts/ui/framework/ui_spring.gd` extended (§5.2) or the small `DhSpring` below |
| Feel / MMFeedbacks | popups, HUD intro, hit/block/death, wipe, shakers, Feel springs | DD's replay effects (`DD:scripts/view/entity_view.gd` flash/recoil, `DD:scripts/view/camera_rig.gd` trauma, `DD:scripts/ui/framework/ui_motion.gd` windows) |
| DOTween | moves, bump, fades | Godot `Tween` (DD's one-tween-per-channel rule) |
| Damage Numbers Pro | number pops | `DD:scripts/view/floating_text.gd` |
| Cinemachine 3 | follow, confiner, impulse | `DD:scripts/view/camera_rig.gd` |
| Febucci Text Animator | logo typewriter | Godot `RichTextLabel` effects / `visible_ratio` tween |
| AllIn1SpriteShader | shine, hologram, flicker | DD shaders (`DD:scripts/view/fx/`) |
| Easy Dynamic Cursor | pointer/select cursor | `DD:scripts/ui/framework/ui_cursors.gd` |
| MicroAudio | UI click | `DD:scripts/game/audio.gd`, `DD:scripts/ui/framework/ui_sounds.gd` |
| TextMesh Pro + NbPixelFontBundle | text | Godot fonts (DD's pixel fonts; the NbPixelFontBundle .ttf files could be reused if licensed) |
| In-game Debug Console | `giveItem` | DD debug tools |

### 3.4 What a port takes from DH (concepts and numbers, not code)

1. The spring formula and every tuning in §2.2-§2.4 (the hover feel).
2. The two-layer card: a frame that wobbles and a sprite that follows the frame on stiffer springs.
3. The event → impulse table §2.3.
4. The hit/block/death recipes §2.5.4 and number recipes §2.8 as reference values for DD's own effects.
5. The HUD side-panel "slam" (bouncy spring clamped at rest) and the intro camera zoom.
6. Screen flow: boss grid with hover description → character panel → game; popups that rise and sink.

### 3.5 DD counterparts already in GDScript

| DD file | Lines | Relevance |
|---|---|---|
| `DD:scripts/ui/framework/ui_spring.gd` | 421 | Damped spring (k = (2πf)², c = 2ζ·2πf), fixed 1/240-s steps via cached matrices, presets SNAP/HOP/KNOCK/BOUNCE, UI/world clocks, Interface motion (Calm/Off), `MAX_LIVE` 64, `MAX_KICK` 300, `REST` 0.45, rounds to whole pixels |
| `DD:scripts/ui/framework/ui_motion.gd` | 908 | Visual offsets via RenderingServer (never moves click targets), `spring_in`, `knock`, `hop`, `hover_icon` (1-px lift + shadow + glint), window open/close, counters |
| `DD:scripts/ui/framework/ui_opening.gd` | 695 | Staged openings of menus |
| `DD:scripts/ui/framework/pixel_button.gd`, `slot_view.gd` | 240, 959 | Button and slot hover lifts (HOP), drop knocks |
| `DD:scripts/ui/framework/tooltip_presenter.gd`, `tooltip_placement.gd`, `tooltip_view.gd` | 359, 369, 412 | Owner-anchored tooltips, delay setting (Normal 0.40 s, Short 0.20, Long 0.80), warm sweep 0.30 s |
| `DD:scripts/ui/hud/minimap.gd`, `map_painter.gd`, `DD:scripts/ui/windows/map_overlay.gd` | 277, 131, 468 | Minimap and full map with explored/remembered/in-view rules, legend, travel cursor, unroll animation |
| `DD:scripts/view/entity_view.gd` | 1,698 | Entity views: hover outline, pile lift, recoil and bar knocks on world springs |
| `DD:scripts/view/floating_text.gd`, `camera_rig.gd`, `blood_view.gd`, `fx/screen_wipe.gdshader` | 426, 317, 560, — | Numbers, trauma shake, blood, Bayer wipe |

---

## 4. Coupling to dropped features (and how to cut it)

DH-side features BE drops or replaces:

| DH feature | UI/juice coupled to it | How to cut / what to keep |
|---|---|---|
| **Artifacts** (replaced by DD's Diablo-like inventory) | HUD artifact panel (8 `ArtifactTooltipSlot`s, 45 % of the right panel), 3 popups, `ArtifactPanelsUI` listening to `PlayerMapElementInventory`, chest → choose 1 of 3, `ArtifactSlotTooltipTrigger` | Drop all `UI/Artifacts/*`. **Keep** the slot hover spring (scale target 1.2 on 300/10 + 75 °/s tilt) for BE's inventory, equipment and ability slots; keep "choose 1 of N" as a pattern for quest rewards if wanted |
| **Single skill** (replaced by DD skills, 4-8 per character) | `PlayerSkillUI`, `PlayerSkillTooltipTrigger`, SKILL button | Drop; use DD's hotbar/cast panel. Keep the idea "button wakes up at the hero's STANDBY when the cooldown ends" (DD already hops the slot on cooldown end) |
| **Always-on corner badges** (DD shows enemy info through tooltips/inspect and bars) | `MapElementEntityLabels`, label punches in feedbacks | Design decision (§6): drop or reduce to an HP bar; DD's enemy tooltips replace them |
| **Neighbour input buttons** (DD has its own movement/targeting input) | `PlayerInputButton`, `PlayerButtonVisual`, hologram material | Drop; DD's cursor hints / hint chip replace them. Keep the colour rule (green move/interact, red attack) as a cursor-hint idea |
| **Level presets as "levels"** | Level grid, "Locked" tiles | Becomes **Boss Selection** (presets = bosses); add Random; locking is optional |
| **Goals list** | `GoalListUI` text | Becomes the boss tracker / quest log (DD UI) |
| **DH's panel stack** (`PanelUI`) | all popups | Drop; DD's Overlay/window stack replaces it |
| Unity plugins | everything in §3.3 | Rebuild on DD's GDScript equivalents |

DD-side dropped features (guilds, colosseum, library, market, party, pets, …) and the DD juice code: `UiSpring` and
`UiMotion` have no dependency on them; only their **callers** live in dropped screens (`DD:scripts/ui/guild/*`,
`colosseum/*`, `library/*`, `party/*`). Those callers are useful **examples** of hover/knock/hop usage (e.g.
`party_select_screen.gd` card cascades with BOUNCE, `library_screen.gd` tile `hover_icon`) and can be deleted with
their screens. `UiSpring` depends on `Settings.MOTION` and on the replay clock (`world_held`, `world_rate`) — both kept.

---

## 5. Recommendations for Boss Extermination

### 5.1 Verdicts

| Item | Verdict | Reason |
|---|---|---|
| AllIn1 spring formula + DH tunings | **Reuse (as numbers)** | It is the feel the user asked for; 30 lines of math |
| Board hover: frame wobble + sprite squash + sprite follow | **Adapt** | Core of "juicy hover"; apply to every world entity (monsters, bosses, creatures, NPCs, traders, chests, fountains, obstacles, structures) |
| Slot hover (scale 1.2 + tilt) | **Adapt** | Inventory, equipment, ability bar, trader goods, quest rewards |
| Level-tile button (hover 1.2, press −10) | **Adapt** | Boss and character select cards, main-menu buttons, end-screen buttons |
| Tooltip pop (+3/s) | **Adapt** (on DD's presenter) | Keep DD's owner-anchored placement and delay setting; add the pop as the appearance |
| DH tooltip system | **Drop** | DD's presenter is better (anchoring, warm sweep, compare, world owners) |
| DH map panel | **Drop** | Placeholder; use DD's minimap + map overlay with fog memory, adapted for an open world |
| Popup rise/sink (0.45 s overhead, dimmer 0.6) | **Adapt (optional)** | DD windows open with a 0.08 s fade + SNAP spring from 4 px; DH's bigger pop suits modal screens (map, end screen) |
| Doomsday timeline | **Adapt** | It is BE's corruption timer |
| HUD side-panel slam + hit knock | **Adapt** | Cheap, readable "you got hit" HUD feedback |
| Camera zoom-in intro (8 → 4 on 150/10) | **Adapt** | Nice "arrival at the map centre" beat |
| Hit/block/death recipes | **Adapt as reference** | DD already has flash, recoil, numbers, blood, hit-stop; borrow DH's squash and label punch |
| Damage-scaled numbers (size and colour by value) | **Adapt (optional)** | DD numbers hop on springs; add DH's colour/size scaling if it reads well at 128 px |
| Scene wipe (3 layers) | **Drop or adapt** | DD has a Bayer wipe shader; either is fine |
| Corner badges | **Design decision** | See §6 |
| `PanelUI`, `ButtonExtension*`, artifact UI, input buttons | **Drop** | Replaced by DD |

### 5.2 Godot-ready spring spec (reproduces DH)

**Formula (DH-exact):** per channel and per axis, at a fixed step h = 1/60 s (DH's 0.0166-s setting gives one 1/60 step
per 60-fps frame), with an accumulator so every frame rate draws DH's 60-fps curve:

```
a = k (target − x) − c v ;  v += a h ;  x += v h
optional clamp: if x outside [lo, hi]: x = clamp(x); if stop_on_clamp: v = 0   (per axis)
kick:  v += dv        set velocity: v = v'        settle: x = target, v = 0
```

**Option A, a minimal DH-exact channel (GDScript 4):**

```gdscript
class_name DhSpring
extends RefCounted
## One DH-style damped spring channel (AllIn1 SpringLogic.cs): a = k(target - x) - c v, semi-implicit Euler at a
## fixed 1/60-s step (DH's 60-fps curve at any frame rate). Vector2: scale (x, y) or rotation (degrees, 0).

const STEP := 1.0 / 60.0

var k: float = 150.0           # AllIn1 "force"
var c: float = 10.0            # AllIn1 "drag"
var value: Vector2
var velocity: Vector2 = Vector2.ZERO
var target: Vector2
var lo := Vector2(-INF, -INF)  # clamp (HUD panels: lo.x = rest - 200 or rest, hi.x = rest or rest + 200)
var hi := Vector2(INF, INF)
var stop_on_clamp := false
var _acc := 0.0

func _init(force: float, drag: float, rest: Vector2) -> void:
	k = force
	c = drag
	value = rest
	target = rest

func kick(dv: Vector2) -> void:          # AllIn1 AddVelocity*
	velocity += dv

func set_velocity(v: Vector2) -> void:   # AllIn1 SetVelocity*
	velocity = v

func settle() -> void:                   # AllIn1 ReachEquilibrium
	value = target
	velocity = Vector2.ZERO

func is_at_rest() -> bool:               # AllIn1 thresholds: |v| <= 0.01, |x - target| <= 0.005
	return absf(velocity.x) <= 0.01 and absf(velocity.y) <= 0.01 \
			and absf(value.x - target.x) <= 0.005 and absf(value.y - target.y) <= 0.005

func advance(delta: float) -> void:
	_acc += delta
	while _acc >= STEP:
		_acc -= STEP
		velocity += (k * (target - value) - c * velocity) * STEP
		value += velocity * STEP
		if value.x < lo.x or value.x > hi.x:
			value.x = clampf(value.x, lo.x, hi.x)
			if stop_on_clamp:
				velocity.x = 0.0
		if value.y < lo.y or value.y > hi.y:
			value.y = clampf(value.y, lo.y, hi.y)
			if stop_on_clamp:
				velocity.y = 0.0
```

Hover rig for a world entity (a view node with a `Plate` (DH's frame; BE may use a shadow/plate or the sprite itself)
and a `Sprite` drawn on top; only drawings move, never the cell or the hit area):

```gdscript
const HOVER_TILT_KICK := 120.0     # deg/s = DH 0.8 x AllIn1 rotation factor 150
const HOVER_SQUASH_KICK := -3.0    # scale units/s on x and y
var plate_rot := DhSpring.new(150.0, 10.0, Vector2.ZERO)      # degrees in .x
var sprite_scale := DhSpring.new(150.0, 10.0, Vector2.ONE)
var sprite_rot := DhSpring.new(600.0, 16.0, Vector2.ZERO)     # follows plate_rot
var sprite_lag := DhSpring.new(800.0, 40.0, Vector2.ZERO)     # follows the view's drawn position (moves)

func on_hover_enter(cursor_world: Vector2) -> void:
	# Unity +z (counter-clockwise) when the cursor is on the left; in Godot counter-clockwise is a negative rotation.
	var side := -1.0 if cursor_world.x < global_position.x else 1.0
	plate_rot.kick(Vector2(side * HOVER_TILT_KICK, 0.0))
	sprite_scale.kick(Vector2(HOVER_SQUASH_KICK, HOVER_SQUASH_KICK))

func _process(delta: float) -> void:
	plate_rot.advance(delta)
	sprite_rot.target = plate_rot.value
	sprite_rot.advance(delta)
	sprite_scale.advance(delta)
	$Plate.rotation_degrees = plate_rot.value.x
	$Sprite.rotation_degrees = sprite_rot.value.x - (plate_rot.value.x if $Sprite.get_parent() == $Plate else 0.0)
	$Sprite.scale = sprite_scale.value
```

(The sprite's angle must equal the follower spring's value in global terms; if the sprite is a child of the plate,
subtract the plate's angle. For movement lag, drive `sprite_lag.target` with the view's tweened position and draw the
sprite at `sprite_lag.value − view position`.)

**Option B, extend DD's `UiSpring` (recommended for one spring driver, one budget, Calm/Off settings):**

- Parameter conversion: f = √k / 2π, ζ = c / (2√k). To look like DH at 60 fps while integrating at DD's 1/240 s, use
  the effective values of §2.4: 150/10 → **2.04 Hz, ζ 0.43**; 300/10 → 2.89 Hz, ζ 0.30; 600/16 → 4.24 Hz, ζ 0.35;
  800/40 → 5.87 Hz, ζ 0.89; 100/8.21 → 1.65 Hz, ζ 0.43; 70/6 → 1.37 Hz, ζ 0.37; 300/1 → 2.78 Hz, ζ 0.03.
- **Required changes** (otherwise DH's channels silently do nothing):
  1. `_draw()` hands `value.round()` to `apply` → add an unrounded mode (scale 0.874 would round to 1; degrees to
     whole degrees).
  2. `REST` 0.45 is in pixels → per-channel rest bound (≈0.002 for scale, ≈0.05° for rotation); with 0.45 a −3/s
     scale kick is judged "at rest" in `_wake()` and dropped at once (swing ≈ 3 / ω_d ≈ 0.26 < 0.45).
  3. `MAX_KICK` 300 is fine for degrees (120) and scale (3-10) but must not clamp a combined Vector2 of different
     units (keep one channel per quantity).
  4. Add channels `scale` (rest `Vector2.ONE`) and `rotation` (degrees in x) whose `apply` sets the drawing's
     transform; for Controls inside containers, apply through the RenderingServer canvas-item transform as
     `UiMotion.set_visual_offset` already does (containers own their children's rects), about a centred pivot.
  5. Keep Calm (ζ = 1, half kicks) and Off (nothing) for these channels; keep the world clock (hit-stop holds board
     springs) for entity hovers.
- Pixel art: rotating/scaling 128-px nearest-filtered sprites shimmers (texel rows duplicate). It is 4× less visible
  than at DD's 32 px; if it still shows, use a pixel-art AA sampling shader on springing sprites (as `dd_arch_juice.md`
  §5.5 suggests).

### 5.3 Event → impulse plan for BE ("spring effects when hovering over anything")

Marked **DH** = DH's exact values; **proposal** = suggested extension in DH's spirit.

| Target | Hover enter | Hover exit | Press / select | Other events |
|---|---|---|---|---|
| World entity (monster, boss, creature, NPC, trader, chest, fountain, obstacle, structure, tentacle) | **DH**: plate tilt ±120 °/s toward the cursor (150/10), sprite squash −3/s (150/10), sprite rotation follows (600/16); plus DD's hover outline and, after the tooltip delay, DD's entity tooltip | **DH**: nothing (proposal: none, the spring settles) | proposal: squash −6/s when targeted/clicked | **DH**: hit squash bump (−40 x on a 6-Hz ζ 0.4 spring), red flicker 0.2 s, shake 0.1 s; block: cyan flicker + shine sweep 0.8 s |
| Boss (proposal) | DH entity hover ×1.5 (tilt 180 °/s) and a low "presence" cue | — | — | entrance: DD boss banner + trauma |
| Map icons (world map) | proposal: icon squash −3/s + tooltip | — | click = travel (DD map overlay) | objective highlight pulse |
| Inventory / equipment / trader / ability slot | **DH**: icon target scale 1.2 (300/10) + tilt +75 °/s | **DH**: target 1.0 | proposal: kick −10/s (as DH tiles) | DD: drop knock, cooldown-end hop |
| Buttons (menus, HUD, dialogs) | **DH** tile: target scale 1.2 (150/10) (proposal: 1.1 for small buttons) | target 1.0 | **DH**: kick −10/s; keyboard submit: pressed, then normal after 0.07 s | click sound (DH `SimpleButton.wav`; DD `ui_sounds`) |
| Boss / character select cards | **DH** tile values + description panel pop (+0.5/s; proposal +3/s to be visible) | target 1.0 | kick −10/s, then slide to the next panel | locked/random card states |
| Tooltip | **DH**: scale pop +3/s on appearance (150/10), 0.2 s fade | 0.2 s fade | — | — |
| HUD side panels / frames | — | — | — | **DH**: hero hit → velocity ±100 px/s outward on a 300/1 spring clamped at rest (stop on clamp); game start: slide in from ∓200 px over 1.2 s EaseOutQuintic |
| Camera | — | — | — | **DH**: start zoom from 2× to 1× (150/10, dips to 0.77× at 0.27 s) |

Rules carried over from DD: one spring per item and channel; kicks add up; motion moves only drawings (never the cell,
hit area or layout); the hit-stop holds world springs; Interface motion Calm/Off applies.

### 5.4 Screens for BE's flow (using DH's structure, DD's framework)

| BE screen | DH base | Changes for BE |
|---|---|---|
| Main menu | logo typewriter + PLAY/QUIT springing in | add Settings; spring intro values 100/8.21 and 70/6 with 0.15 s / 0.10 s delays |
| Boss selection | Level grid (10 tiles, 3 bosses, 7 "Locked") + hover description + tile springs | 4 bosses (dragon, armored lizard, lich king, eldritch creature) + **Random** card; portrait = 128-px boss sprite; description lists the boss's map rules (exclusive biome, required structures, spawns) |
| Character selection | portrait list + name/HP/Armor/Damage + description | DD attributes and stats, **difficulty** rating, ability list with unlock levels, auto-allocation default |
| HUD | left: coords/goals/timer; right: options/portrait/skill/artifacts | DD sidebar adapted: corruption timer (DH timeline concept), boss tracker (DH goals), minimap, vitals, hotbar; keep DH's hit knock on the panels |
| World map | placeholder popup | DD map overlay + fog memory, POI icons (traders, NPCs, fountains, chests, quest targets), boss objective highlights; DH's popup rise/sink is an option for its opening |
| Pause | RESUME/SETTINGS/MAIN MENU/QUIT, no Esc | DD escape menu (Esc), real settings |
| End | VICTORY / GAME OVER + restart | show the reason (time-out "Too late! The world is already lost" vs death "You Died", DH's unused strings), run summary, restart same boss/hero, back to menu |

### 5.5 Numbers worth carrying over (converted to 128-px cells: 1 DH unit ≈ 128 px)

| DH value | In BE pixels / use |
|---|---|
| Card shake range 0.3 u for 0.1 s | ≈38 px (likely too big for BE; DD's recoil 2-3 px ×4 = 8-12 px is a better start) |
| Decal scatter ±0.6 u | ±77 px |
| Number rise 0.7–0.8 u (XP 0.4–0.5) | 90–102 px (XP 51–64 px) |
| Corner badge offsets ±0.39 / ±0.51 u | ±50 / ±65 px from the cell centre |
| Sprite squash 0.874 | −16 px on a 128-px sprite |
| Frame tilt 5° | ≈±5.6 px at the corners of a 128-px plate |
| Sprite lag on move ≤0.40 u | ≤51 px (proposal: halve it; DD moves are 1 cell per round too) |
| Freeze frame 0.02 s on every hit | DD's hit-stop rule (2/4/6/18 frames) supersedes it |

---

## 6. Open design questions

1. **What wobbles on hover?** DH rotates a card frame and squashes the sprite inside it. BE has 128×128 sprites with no
   frame: wobble the sprite itself, add a ground plate/shadow under each entity as the "frame", or use DH-style frames
   whose colour encodes the threat tier (DH has 6 frame styles)?
2. **Scale and rotation on pixel art:** accept the shimmer of rotating/scaling 128-px nearest-filtered art, use an AA
   sampling shader, or restrict to integer-pixel lifts in some places? DD's rule "no scaling, no squash" (UI) vs DH's
   scale/rotation everywhere: which one governs BE's UI (inventory grid, buttons, tooltips)?
3. **Hover info on the board:** DH shows always-on corner badges (HP, armor, damage, statuses) and no tooltips; DD shows
   tooltips and bars. Keep any always-on numbers in BE (HP only? only while hovering? only for bosses)?
4. **Exit and click reactions:** DH does nothing on hover exit or click on the board. Should targeting/clicking an entity
   kick harder, and should leaving settle with a small counter-kick?
5. **Crowd sweeps:** sweeping the cursor over many monsters wobbles each one; add a per-entity cooldown (e.g. 0.15 s) or
   a kick cap (DD's `MAX_KICK`) to keep it from looking noisy in dense biomes (Lich spawns)?
6. **Tooltip behaviour:** DD's owner-anchored panel with a 0.40-s default delay, or DH's cursor-following one with 0.2 s
   and a scale pop? (Recommendation: DD placement + DH pop.)
7. **World map:** reveal radius and memory rules (WoW-like: explored terrain persists; which entities are remembered?),
   icon set and legend, how boss objectives are highlighted (structures to destroy, boss lair), whether it is a modal
   popup (DH) or a pan/zoom window, and whether a minimap stays on the HUD.
8. **Corruption timer UI:** DH's vertical "Doomsday" timeline with one section per 50-turn round. In BE, should sections
   mark boss events (Lich spawn waves, tentacle growth) and show warnings at thresholds (DD's 25 % / 10 % idea)?
9. **Boss selection:** is Random revealed before the run or only on discovery? Are some bosses locked until another is
   beaten (DH's "Locked" tiles)? What does the boss description show?
10. **Character selection:** how is difficulty shown (stars, skulls, a word)? Show the ability list with unlock levels
    and the auto-allocation toggle here or in the character window?
11. **Intro beats:** keep DH's camera zoom-in (2× → 1×) and HUD slide-in at game start, followed by DD's region/boss
    banners?
12. **Motion settings:** should DH-style springs obey DD's Interface motion (Calm = ζ 1 and half kicks, Off = none) and
    Reduce flashing (hit flickers)?
13. **Spring integration:** DH-exact 1/60-s steps (Option A) or DD's 1/240-s matrix stepping with effective parameters
    (Option B)? One driver and budget (DD `MAX_LIVE` 64) may be too small for an open world with many hovered/hit
    entities on screen.
14. **Numbers:** adopt DH's size-by-damage (×1 → ×10 over 0 → 1000) and colour-by-damage (orange → red over 1 → 100)
    on top of DD's spring hop, or keep DD's crit-only emphasis?
15. **Transitions:** DH's three-layer slide wipe (≈1.2 s total) or DD's Bayer wipe; any transition between the world and
    the map/store/quest screens?
16. **Pause/escape:** Esc binding, what the menu contains (settings, abandon run, controls), and whether the world is
    frozen visually (DD's replay may still be animating).
17. **End screen content:** defeat reason (time-out vs death), a "the boss takes over the world" sequence for the
    time-out loss, and a run summary.
