class_name IntegrationUiLint
extends RefCounted
## M17's checks of what the screen shows (UI_DESIGN 9.5 and Appendix B 2 and 10), shared by the string-lint and the
## worst-case layout tests: the string literals of a GDScript source (comments skipped, escapes decoded), the glyphs a
## font cannot draw, every visible text control of a tree checked against the font that draws it, and the layout rules
## of a window (every control inside it, no two absolutely placed buttons or a button and a label overlapping). Never
## instantiated.

## The four UI fonts (UI_DESIGN 9.4). A string literal of a script or a scene may be drawn by any of them, so each of
## its characters must be in all four.
const FONT_PATHS: Array[String] = [
	"res://assets/fonts/pixeloid_sans.ttf", "res://assets/fonts/silkscreen_regular.ttf",
	"res://assets/fonts/silkscreen_bold.ttf", "res://assets/fonts/jersey10_regular.ttf",
]
## The pixels a control may stand past its window's edge (sub-pixel rounding of the 2-px frame).
const EDGE_SLACK := 0.5


## The four UI fonts, loaded.
static func fonts() -> Array[Font]:
	var out: Array[Font] = []
	for path: String in FONT_PATHS:
		var font := load(path) as Font
		if font != null:
			out.append(font)
	return out


## The string literals of the GDScript [param source], as {"text": decoded text, "line": 1-based line}: double, single
## and triple quotes, with the &, ^ and r prefixes (a raw string keeps its backslashes); comments are skipped.
static func literals(source: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := source.length()
	var i := 0
	var line := 1
	while i < n:
		var c := source.unicode_at(i)
		if c == 10:
			line += 1
			i += 1
		elif c == 35:
			while i < n and source.unicode_at(i) != 10:
				i += 1
		elif c == 34 or c == 39:
			var raw := i > 0 and source.unicode_at(i - 1) == 114 and (i < 2 or not _is_word(source.unicode_at(i - 2)))
			var triple := i + 2 < n and source.unicode_at(i + 1) == c and source.unicode_at(i + 2) == c
			var width := 3 if triple else 1
			var start_line := line
			var text := PackedStringArray()
			i += width
			while i < n:
				var ch := source.unicode_at(i)
				if ch == c and (not triple or (i + 2 < n and source.unicode_at(i + 1) == c
						and source.unicode_at(i + 2) == c)):
					i += width
					break
				if ch == 92 and i + 1 < n:
					var escaped := source.unicode_at(i + 1)
					if raw:
						text.append(char(ch))
						text.append(char(escaped))
						i += 2
						continue
					var decoded := _escape(source, i)
					text.append(decoded[0])
					i += int(decoded[1])
					continue
				if ch == 10:
					line += 1
					if not triple:
						# An unterminated string (never in a parsed script): stop at the line's end.
						break
				text.append(char(ch))
				i += 1
			out.append({"text": "".join(text), "line": start_line})
		else:
			i += 1
	return out


## The characters of [param text] that one of [param font_list] cannot draw, each listed once in order (control
## characters below U+0020, the line breaks and tabs of the source, are not drawn and not checked).
static func missing_glyphs(text: String, font_list: Array[Font]) -> String:
	var out := ""
	for i in text.length():
		var code := text.unicode_at(i)
		if code < 0x20 or code == 0x7F:
			continue
		var glyph := char(code)
		if out.contains(glyph):
			continue
		for font: Font in font_list:
			if not font.has_char(code):
				out += glyph
				break
	return out


## The code points of [param glyphs] as "U+2192 (→), U+2193 (↓)".
static func code_points(glyphs: String) -> String:
	var parts := PackedStringArray()
	for i in glyphs.length():
		parts.append("U+%04X (%s)" % [glyphs.unicode_at(i), glyphs[i]])
	return ", ".join(parts)


## Every visible text control under [param root] (Labels, Buttons, LineEdits, RichTextLabels, TabBars and the tab
## titles of TabContainers) whose shown text has a character its own font cannot draw (UI_DESIGN 9.5: a Label's
## uppercase applied; a RichTextLabel's parsed text against its normal font, and its bold font when it uses [b]), as
## "<where>: <path> '<text>' lacks U+.. in <font>" lines.
static func glyph_problems(root: Node, where: String) -> PackedStringArray:
	var out := PackedStringArray()
	for control: Control in visible_controls(root):
		for entry: Array in shown_texts(control):
			var text: String = entry[0]
			var font: Font = entry[1]
			if text.is_empty() or font == null:
				continue
			var drawing: Array[Font] = [font]
			var lacking := missing_glyphs(text, drawing)
			if not lacking.is_empty():
				out.append("%s: %s '%s' lacks %s in %s" % [where, root.get_path_to(control), text.left(60),
					code_points(lacking), _font_name(font)])
	return out


## Every visible Control under [param root], internal children included (a GameWindow holds its content as an
## internal child, so Node.find_children would miss every window's contents).
static func visible_controls(root: Node) -> Array[Control]:
	var out: Array[Control] = []
	var pending: Array[Node] = [root]
	while not pending.is_empty():
		var node: Node = pending.pop_back()
		for child: Node in node.get_children(true):
			var control := child as Control
			if control != null and not control.visible:
				continue
			if control != null and control.is_visible_in_tree():
				out.append(control)
			pending.append(child)
	return out


## The texts [param control] draws with the font that draws each, as [text, Font] pairs.
static func shown_texts(control: Control) -> Array[Array]:
	var out: Array[Array] = []
	if control is Label:
		var label := control as Label
		out.append([label.text.to_upper() if label.uppercase else label.text, label.get_theme_font(&"font")])
	elif control is Button:
		out.append([(control as Button).text, control.get_theme_font(&"font")])
	elif control is LineEdit:
		var field := control as LineEdit
		out.append([field.text, field.get_theme_font(&"font")])
		out.append([field.placeholder_text, field.get_theme_font(&"font")])
	elif control is RichTextLabel:
		var rich := control as RichTextLabel
		var parsed := rich.get_parsed_text()
		out.append([parsed, rich.get_theme_font(&"normal_font")])
		if rich.text.contains("[b]"):
			out.append([parsed, rich.get_theme_font(&"bold_font")])
	elif control is TabBar:
		var bar := control as TabBar
		for i in bar.tab_count:
			out.append([bar.get_tab_title(i), bar.get_theme_font(&"font")])
	return out


## The layout problems of the open window [param window] (UI_DESIGN Appendix B 2): a visible control standing outside
## the window's rect (controls inside a scroll view are checked through the scroll view: they scroll), and two
## absolutely placed siblings that collide (a button partly over a button or a label: the 4.10 rects never do; a
## control wholly inside another, such as a stepper on its row's selection button, is a layer, not a collision;
## children of containers are laid out apart by the container). Internal children are walked too.
static func window_problems(window: Control, where: String) -> PackedStringArray:
	var out := PackedStringArray()
	var frame := window.get_global_rect().grow(EDGE_SLACK)
	_check_inside(window, window, frame, where, out)
	return out


## Whether the rects [param a] and [param b] overlap with an area (touching edges do not).
static func overlap(a: Rect2, b: Rect2) -> bool:
	return a.intersection(b).get_area() > 0.0


## Whether the rects [param a] and [param b] collide: they overlap and neither holds the other whole.
static func collide(a: Rect2, b: Rect2) -> bool:
	return overlap(a, b) and not a.encloses(b) and not b.encloses(a)


# Walks [param node]'s visible controls: each inside [param frame], absolutely placed siblings apart.
static func _check_inside(node: Node, window: Control, frame: Rect2, where: String, out: PackedStringArray) -> void:
	var placed: Array[Control] = []
	for child: Node in node.get_children(true):
		var control := child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		var rect := control.get_global_rect()
		if rect.has_area() and not frame.encloses(rect):
			out.append("%s: %s %s stands outside its window %s" % [where, window.get_path_to(control), rect,
				frame.grow(-EDGE_SLACK)])
		if not (node is Container) and (control is Button or control is Label):
			placed.append(control)
		if control is ScrollContainer:
			continue
		_check_inside(control, window, frame, where, out)
	for a in placed.size():
		for b in range(a + 1, placed.size()):
			var first := placed[a]
			var second := placed[b]
			if first is Label and second is Label:
				continue
			if collide(first.get_global_rect(), second.get_global_rect()):
				out.append("%s: %s %s overlaps %s %s" % [where, window.get_path_to(first), first.get_global_rect(),
					window.get_path_to(second), second.get_global_rect()])


static func _font_name(font: Font) -> String:
	if font == null:
		return "no font"
	var path := font.resource_path
	if not path.is_empty():
		return path.get_file()
	var variation := font as FontVariation
	if variation != null and variation.base_font != null:
		return "%s (variation)" % variation.base_font.resource_path.get_file()
	return font.get_font_name()


static func _is_word(code: int) -> bool:
	return code == 95 or (code >= 48 and code <= 57) or (code >= 65 and code <= 90) or (code >= 97 and code <= 122)


# The escape sequence at [param at] (a backslash) of [param source]: [decoded text, characters consumed].
static func _escape(source: String, at: int) -> Array:
	var kind := source.unicode_at(at + 1)
	match kind:
		110:
			return ["\n", 2]
		116:
			return ["\t", 2]
		114:
			return ["\r", 2]
		97, 98, 102, 118:
			return [char(0x07), 2]
		10:
			return ["", 2]
		117, 85:
			var digits := 4 if kind == 117 else 6
			var hex := source.substr(at + 2, digits)
			if hex.is_valid_hex_number():
				return [char(hex.hex_to_int()), 2 + digits]
			return [char(kind), 2]
	return [char(kind), 2]
