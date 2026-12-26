extends "res://tests/support/base_test.gd"

## The tests use their own sizes, so they do not depend on the choice of the default.
const DEFAULT: Vector2i = Vector2i(1800, 1125)
const MINIMUM: Vector2i = Vector2i(960, 720)
## A title bar at scale 1.
const TITLE: Vector2i = Vector2i(0, 32)


func test_large_screen_gets_default_size() -> void:
	var content: Rect2i = _fit(Rect2i(0, 30, 2560, 1410), 1.0)
	check_eq(content.size, Vector2i(1800, 1125), "default size")
	check_eq(content.position, Vector2i(380, 30 + 126 + 32), "centered together with the title bar")


func test_full_hd_with_menu_bar_and_dock() -> void:
	var content: Rect2i = _fit(Rect2i(0, 30, 1920, 960), 1.0)
	check_eq(content, Rect2i(217, 62, 1485, 928), "takes the whole height, 16:10")


func test_low_wide_and_narrow_screens_keep_aspect() -> void:
	for size: Vector2i in [Vector2i(3440, 900), Vector2i(1200, 1900), Vector2i(1920, 960)]:
		var content: Rect2i = _fit(Rect2i(Vector2i.ZERO, size), 1.0)
		check(absf(content.size.x / 1.6 - content.size.y) <= 1.0, "16:10 on %s: %s" % [size, content.size])


func test_retina_screen() -> void:
	# 2560 × 1664 at scale 2 with a menu bar and a Dock.
	var content: Rect2i = _fit(Rect2i(0, 66, 2560, 1450), 2.0)
	check_eq(content.size, Vector2i(2218, 1386), "takes the whole height")
	check_eq(WindowLayout.min_size(Vector2i(2560, 1386), 2.0, MINIMUM), Vector2i(1920, 1386), "the minimum has no room either")
	content = _fit(Rect2i(0, 60, 6016, 3200), 2.0)
	check_eq(content.size, Vector2i(3600, 2250), "twice the default size when there is room")
	check_eq(WindowLayout.min_size(Vector2i(6016, 3136), 2.0, MINIMUM), Vector2i(1920, 1440), "twice the minimum")


func test_full_hd_next_to_retina_screen() -> void:
	# Godot gives this 1920 × 1080 monitor as 3840 × 2160 to the right of a built-in display.
	var content: Rect2i = _fit(Rect2i(2940, 60, 3840, 1920), 2.0)
	check_eq(content, Rect2i(3375, 124, 2970, 1856), "twice the size on a Full HD monitor alone")


func test_screen_offset_moves_window() -> void:
	for offset: Vector2i in [Vector2i(2940, 100), Vector2i(-1920, -500)]:
		var origin: Rect2i = _fit(Rect2i(0, 0, 1920, 1000), 1.0)
		var moved: Rect2i = _fit(Rect2i(offset, Vector2i(1920, 1000)), 1.0)
		check_eq(moved, Rect2i(origin.position + offset, origin.size), "offset %s" % offset)


func test_real_default_is_not_shrunk_on_common_screens() -> void:
	for usable: Rect2i in [Rect2i(0, 60, 2940, 1846), Rect2i(2940, 60, 3840, 1920)]:
		var content: Rect2i = WindowLayout.fit(usable, TITLE * 2, TITLE * 2, 2.0)
		check_eq(content.size, WindowLayout.DEFAULT_SIZE * 2, "default size on %s" % usable)


func test_minimum_size_wins_over_aspect() -> void:
	# There is room for 960 × 720, but 16:10 would be only 1000 × 625.
	check_eq(_fit(Rect2i(0, 0, 1000, 800), 1.0).size, Vector2i(1000, 720), "not lower than the minimum")


func test_very_small_screen() -> void:
	var usable: Rect2i = Rect2i(0, 20, 800, 580)
	var content: Rect2i = _fit(usable, 1.0)
	check_eq(content, Rect2i(0, 52, 800, 548), "fills the screen")
	check_eq(WindowLayout.min_size(content.size, 1.0, MINIMUM), Vector2i(800, 548), "the minimum gives way")


## Also checks that the window with its frame is inside the usable area.
func _fit(usable: Rect2i, scale: float) -> Rect2i:
	var title: Vector2i = Vector2i(Vector2(TITLE) * scale)
	var content: Rect2i = WindowLayout.fit(usable, title, title, scale, DEFAULT, MINIMUM)
	var whole: Rect2i = Rect2i(content.position - title, content.size + title)
	check(usable.encloses(whole), "%s is inside %s" % [whole, usable])
	return content


## `tools/two_players.sh` puts two windows beside each other.
func test_two_halves_do_not_overlap() -> void:
	var usable: Rect2i = Rect2i(0, 66, 3024, 1800)
	var places: Array[Rect2i] = []
	for half: WindowLayout.Half in [WindowLayout.Half.LEFT, WindowLayout.Half.RIGHT]:
		var part: Rect2i = WindowLayout.half_of(usable, half)
		check(usable.encloses(part), "within the screen")
		places.append(WindowLayout.fit(part, TITLE, TITLE, 2.0))
		check(part.encloses(places[-1]), "the window is in its half")
	check(places[0].end.x <= places[1].position.x, "side by side")
	check_eq(WindowLayout.half_of(usable, WindowLayout.Half.NONE), usable, "the whole screen as usual")
