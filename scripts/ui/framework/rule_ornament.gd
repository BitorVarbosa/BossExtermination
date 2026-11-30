class_name RuleOrnament
extends RefCounted
## The brass diamond in the middle of every separator (milestone 18 step 3; UI_DESIGN 31.3: "the groove with a brass
## diamond in the middle"; docs/status/ui_touches.md). A separator's look is a 9-slice stylebox, which can close its
## groove at the ends but cannot keep an ornament at the middle of any width, so the skin gives the diamond as the
## theme icon [constant ICON] of the separator's variation (TipSeparator, MenuSeparator, HSeparator:
## [code]ui/skin/icons/<Variation>/ornament.png[/code], drawn by tools/theme/stone_painter.gd) and this draws it,
## centred on the separator's groove, on every HSeparator: the Overlay autoload calls [method dress] for each node the
## tree adds, so no screen has to. A separator whose variation has no [constant ICON] (the placeholder theme) draws as
## before. Presentation only; the icon is a theme item like any other, so a reskin replaces the file.

## The theme icon a separator variation carries in its middle.
const ICON := &"ornament"
# Set on a separator once its draw is hooked, so a node added twice (reparented) is dressed once.
const _DRESSED := &"_rule_ornament"


## Hooks [param node]'s drawing when it is a separator (any other node is left alone).
static func dress(node: Node) -> void:
	var rule := node as HSeparator
	if rule == null or rule.has_meta(_DRESSED):
		return
	rule.set_meta(_DRESSED, true)
	rule.draw.connect(func() -> void: draw_on(rule))


## Draws [param rule]'s [constant ICON] in its middle, on the groove the separator's stylebox draws (that box is centred
## vertically in the separator, as Godot does it); nothing without the icon.
static func draw_on(rule: HSeparator) -> void:
	if not is_instance_valid(rule) or not rule.has_theme_icon(ICON):
		return
	var icon := rule.get_theme_icon(ICON)
	rule.draw_texture(icon, spot(rule.size, icon.get_size()))


## Where an ornament of [param icon_size] goes on a separator of [param rule_size]: its centre, floored to whole
## pixels (a 3×3 diamond on a 7-px separator covers rows 2 to 4, the 3-px groove's rows).
static func spot(rule_size: Vector2, icon_size: Vector2) -> Vector2:
	return ((rule_size - icon_size) / 2.0).floor()
