class_name ConditionDef
extends Definition
## A status condition (Burn, Poisoned, Weakened, Guarded, Enraged): its stacking and decay rules plus the effects that
## run while it is present (combat_stats spec §2.20, ARCHITECTURE §7.4). Behaviour lives in ConditionEffect
## resources, so a new condition is data, not code; [member color] tints its popup and icon (DECISIONS P6).

## Stack cap: applications add up to it.
@export var max_stacks: int = 1
## How the condition loses stacks.
@export var decay: Enums.DecayMode = Enums.DecayMode.LOSE_PER_TURN
## Effects, run in array order on apply, stack change, tick and expiry; null entries are skipped.
@export var effects: Array[ConditionEffect] = []
## Colour of its name popup and status icon.
@export var color: Color = Color.WHITE
## True for debuffs; [code]cleanse(harmful_only)[/code] removes only these.
@export var is_harmful: bool = true
## Proposed (wave 5): true when the host's first tick after the condition appears runs its effects but takes no
## stack, so N stacks last through the host's next N actions. A round ends with the player's own tick (DECISIONS G1),
## so without it one stack an enemy puts on the player during its turn would expire before the player acts again:
## Weakened (G7) sets it. A re-application to an instance already present decays normally.
@export var skip_first_decay: bool = false
## Addition (2026-11-14): the log's word for a host under it, when the name with -ing or as it is would not read
## ("You are mighting."): "mighty", "stone-skinned", "resistant to fire" (CombatText.condition_state: "You are mighty
## (Might ×3).", "You are no longer mighty."). Empty: the name's rule.
@export var state: String = ""
## Addition (DECISIONS CU22; ARCHITECTURE §35.3; UI_DESIGN 28.3): the world badge the entity view draws for the
## condition (a misc/brands overlay); null = none (EntityView keeps its old mapping as a fallback).
@export var badge: Texture2D
