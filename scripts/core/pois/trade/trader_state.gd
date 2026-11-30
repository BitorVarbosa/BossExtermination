class_name TraderState
extends PoiSite
## A trader's run state (GDD §13.6, §18.6): its drawn name and possessive, its stock (wares, supply counts, the
## rumor) and its trader index i, which names its `trade:<i>:<stage>` streams (the camp's trader is 0). The name is
## the first draw of `trade:<i>:0` among the TraderDef names traders 0 to i − 1 did not take; the stock follows on the
## same stream (Pois.build). Run state, never saved. The POIs module (B5) owns it.

## The trader's rules (the run's TraderDef, else its PoiDef.trader).
var trader: TraderDef
## Its name ("Marta").
var trader_name: String = ""
## Its possessive ("her", "his").
var possessive: String = "their"
## Its stock.
var stock: TraderStock


## The stream name of its stage [param stage]: "trade:<i>:<stage>".
func stream_name(stage: int) -> String:
	return "trade:%d:%d" % [index, stage]


## The tokens of its lines: {name}, {possessive}.
func tokens() -> Dictionary:
	return {"name": trader_name, "possessive": possessive}


## Its window title ("MARTA'S STALL") from PoiDef.window_title.
func window_title() -> String:
	var title := def.window_title if def != null and not def.window_title.is_empty() else "{name}'s stall"
	return HuntText.format(title, tokens()).to_upper()
