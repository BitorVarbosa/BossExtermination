# The UI skin: Kelp & Coral

Every look of the game's UI comes from one Godot Theme, `ui/theme/game_theme.tres`, through named type variations
(DD DECISIONS U8). Scripts never hold colours, fonts or styleboxes: they set `theme_type_variation` and read theme
items, so a skin replaces files in this folder and rebuilds the theme; no script changes.

The skin is **Kelp & Coral** (GDD §17.6, the user's theme R; phase C1): green deep-water panels with a 64-px speckled
texture, 1-px rounded hairlines with a pixel bevel and a faint inner glow, coral highlights (focus, selection, section
heads, primary buttons) and mint titles, in Doto (titles) and Handjet (text). Every variation, token, font and the
spring API are listed in `docs/build/status/c1_theme.md`.

## What is here

| Path | What it is |
|---|---|
| `ui/theme/game_theme.tres` | The project theme (`gui/theme/custom`). **Generated**: a rebuild overwrites it |
| `ui/theme/ui_palette.gd` | `UiPalette`: the colour tokens (GDD §17.6 and DD's names) |
| `ui/skin/styles/<Variation>/<item>.png` | The Kelp & Coral textures, drawn by `tools/theme/kelp_painter.gd` and committed |
| `ui/skin/icons/<Variation>/<item>.png` | Icons by name (the check boxes) |
| `ui/skin/textures/` | The panel's and the stage's 64-px speckled textures |
| `ui/skin/ui_glyphs.png` | The UiGlyphs atlas: white 1-px symbols the fonts lack, tinted at runtime |
| `ui/skin/cursors/<kind>.png` | DD's cursor set (16 × 16), drawn by `tools/theme/cursor_painter.gd` |
| `ui/skin/stripes.png`, `ui/skin/cooldown_sweep.png` | The HP bar's threat stripes and the hotbar's cooldown sweep (white, tinted) |
| `tools/build_theme.gd` | Builds the theme from `tools/theme/theme_recipes.gd` (the recipes and the 9-slice, stretch-mode and expand-margin tables) and the files above |
| `tools/ui_gallery.tscn` | Every variation in every state on seven pages: the review sheet for a skin |

## Rules for the art

- Draw at 1×: the canvas is scaled by an integer factor with nearest filtering. Corners are stepped on canvas pixels.
- Each state is its own PNG; the build keeps the recipe's content margins, so text and icons never move.
- Parts in a hunt's colour (ChipHunt, HuntLabel, TrackerRowHunt, IntelPip, ConditionChip) are drawn white and tinted
  at runtime.
- Fonts render at the physical resolution (`use_oversampling` on): never draw text into a texture.

## Rebuilding

Run Godot only in a mirror of the project (CLAUDE.md), then copy the results back:

```bash
$GL --headless --path "$M" --script res://tools/build_theme.gd -- --paint=kelp 2>&1 | cat   # redraw the skin
$GL --headless --path "$M" --import 2>&1 | cat                                            # import new PNGs
$GL --headless --path "$M" --script res://tools/build_theme.gd 2>&1 | cat                 # THEME OK ...
$GL --path "$M" --position -10000,-10000 res://tools/ui_gallery.tscn -- --capture=<dir> --window=1920x1080
```

A plain build never redraws the skin: the files under `ui/skin/` are its source. A hand-finished texture is listed in
`KEEP` of `tools/theme/kelp_painter.gd` so `--paint=kelp` never draws over it; `tests/test_ui_framework_kelp.gd` fails
while a committed file is not the painter's drawing. A file whose folder names no variation, or whose name is no item of
that variation, fails the build.
