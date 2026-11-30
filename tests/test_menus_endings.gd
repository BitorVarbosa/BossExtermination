extends TestCase
## The hunt's ending sequences (BE phase C5; GDD §2 S10-S11, §3 "End sequences", §16.10; scenes/ui/endings/endings.tscn,
## the seam with phase C3): Victory's banner, stamp and turns to spare; YOU DIED's darkening and cause line; CORRUPTED's
## tint in the boss's colour, its portrait and §3's three lines; the abandon's fade; each one's skip time and length,
## a key before the skip time swallowed and one after it finishing the sequence; [signal Endings.finished] once; the
## map area of a context object (duck-typed) used for the sequence's rect.

const SCENE := "res://scenes/ui/endings/endings.tscn"

var _hosts: Array[Node] = []


## A stand-in for the world scene's context: only the map area (no world view).
class _Context:
	extends RefCounted
	var area: Rect2 = Rect2(0, 0, 720, 540)

	func map_area_rect() -> Rect2:
		return area


func after_each() -> void:
	for host: Node in _hosts:
		if is_instance_valid(host):
			host.queue_free()
	_hosts.clear()
	await wait_frames(1)


func _endings() -> Endings:
	var layer := CanvasLayer.new()
	layer.layer = 25
	tree.root.add_child(layer)
	_hosts.append(layer)
	var node := (load(SCENE) as PackedScene).instantiate() as Endings
	layer.add_child(node)
	node.size = Vector2(960, 540)
	return node


func _result(end: Enums.RunEnd) -> RunResult:
	return MenusTestCase.hunt_result(end)


func _press(key_code: Key = KEY_SPACE) -> void:
	var key := InputEventKey.new()
	key.keycode = key_code
	key.pressed = true
	tree.root.push_input(key)
	await wait_frames(1)


func test_the_scene_has_the_seam_s_api() -> void:
	var node := _endings()
	assert_true(node is Endings, "scenes/ui/endings/endings.tscn is class Endings")
	assert_true(node.has_signal(&"finished"))
	assert_true(node.has_method(&"play_ending"))
	assert_false(node.visible, "hidden until an ending plays")


func test_victory_shows_the_banner_the_stamp_and_the_turns_to_spare() -> void:
	var node := _endings()
	var done: Array[int] = [0]
	node.finished.connect(func() -> void: done[0] += 1)
	node.play_ending(_result(Enums.RunEnd.BOSS_SLAIN), _Context.new())
	assert_true(node.is_playing())
	assert_near(node.skip_time(), 0.6, 0.001, "skippable after 0.6 s")
	assert_near(node.length(), 3.0, 0.001, "about 3 s")
	await wait_seconds(1.5)
	var lines := node.shown_lines()
	assert_true(lines.has("MORVATH FALLS"), "the BossDef's victory banner: %s" % lines)
	assert_true(lines.has("The dead lie down again."))
	assert_true(lines.has("VICTORY"), "the stamp")
	assert_true(await wait_until(func() -> bool: return done[0] == 1, 3.0), "it finishes by itself")
	assert_true(node.shown_lines().has("237 turns to spare"), "the turns to spare counted up")
	assert_false(node.is_playing())


func test_death_darkens_to_half_and_names_the_cause() -> void:
	var node := _endings()
	node.play_ending(_result(Enums.RunEnd.DIED), _Context.new())
	assert_near(node.skip_time(), 0.4, 0.001, "skippable after 0.4 s")
	assert_near(node.length(), 2.5, 0.001)
	await wait_seconds(1.3)
	assert_true(node.shade_alpha() > 0.3, "the map area darkens toward 50 %")
	var lines := node.shown_lines()
	assert_true(lines.has("YOU DIED") and lines.has("Slain by a Skeleton Spearman's Thrust on turn 612."), "%s" % lines)
	node.finish()
	assert_near(node.shade_alpha(), 0.5, 0.01, "50 % at the end")


func test_corruption_tints_to_the_boss_and_shows_the_three_lines() -> void:
	var node := _endings()
	node.play_ending(_result(Enums.RunEnd.CORRUPTED), _Context.new())
	assert_near(node.length(), 4.0, 0.001, "about 4 s")
	assert_near(node.skip_time(), 0.6, 0.001)
	await wait_seconds(0.9)
	var tint := node.tint_color()
	assert_true(tint != Color.WHITE and tint.r < 0.99, "the tint rises toward the boss's colour")
	node.finish()
	assert_eq(node.tint_color(), DB.hunt_boss(&"boss.morvath").color, "100 % of the boss's colour")
	assert_eq(node.shown_lines(), PackedStringArray(["THE WORLD IS CORRUPTED",
			"The dead outnumber the living. Morvath rules a silent island.", "Too late! The world is already lost."]))


func test_a_key_is_swallowed_before_the_skip_time_and_finishes_after_it() -> void:
	var node := _endings()
	var done: Array[int] = [0]
	node.finished.connect(func() -> void: done[0] += 1)
	node.play_ending(_result(Enums.RunEnd.BOSS_SLAIN), _Context.new())
	await _press()
	assert_true(node.is_playing(), "too early: the key is swallowed")
	await wait_seconds(0.7)
	await _press()
	assert_false(node.is_playing(), "after 0.6 s a key ends it")
	assert_eq(done[0], 1, "finished once")
	node.finish()
	assert_eq(done[0], 1, "never twice")


func test_an_abandon_fades_in_0_4_s() -> void:
	var node := _endings()
	node.play_ending(_result(Enums.RunEnd.ABANDONED))
	assert_near(node.length(), 0.4, 0.001)
	assert_true(await wait_until(func() -> bool: return not node.is_playing(), 2.0))
	assert_near(node.shade_alpha(), 1.0, 0.01, "faded to stage")


func test_the_sequence_plays_over_the_map_area() -> void:
	var node := _endings()
	var context := _Context.new()
	context.area = Rect2(0, 0, 720, 540)
	node.play_ending(_result(Enums.RunEnd.DIED), context)
	await wait_frames(1)
	var area := node.get_child(0) as Control
	assert_eq(area.get_rect(), Rect2(0, 0, 720, 540), "the sidebar stays readable")
	node.finish()
