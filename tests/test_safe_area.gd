extends "res://tests/support/base_test.gd"


## From pixels of the screen to units of the viewport.
func test_in_view() -> void:
	var view: Vector2 = Vector2(1739, 800)
	var whole: Rect2 = Rect2(Vector2.ZERO, view)
	for case: Array in [
		# Safe area, window, expected.
		[Rect2(186, 0, 2250, 1143), Rect2(0, 0, 2622, 1206), Rect2(186, 0, 2250, 1143), "iPhone"],
		[Rect2(0, 0, 2436, 1206), Rect2(0, 0, 2622, 1206), Rect2(0, 0, 2436, 1206), "only one side"],
		[Rect2(186, 0, 2436, 1206), Rect2(0, 0, 2622, 1206), Rect2(186, 0, 2436, 1206), "turned over"],
	]:
		var scale: float = 800.0 / 1206.0
		var expected: Rect2 = Rect2((case[2] as Rect2).position * scale, (case[2] as Rect2).size * scale)
		var result: Rect2 = SafeArea.in_view(case[0], case[1], view)
		# The viewport has whole units.
		check((result.position - expected.position).length() < 1.0 and (result.size - expected.size).length() < 1.0, "%s: %s, expected %s" % [case[3], result, expected])
	check_eq(SafeArea.in_view(Rect2(0, 60, 3000, 1800), Rect2(500, 300, 1748, 804), view), whole, "a window inside the usable screen")
	check_eq(SafeArea.in_view(Rect2(), Rect2(0, 0, 1748, 804), view), whole, "nothing known")
	check_eq(SafeArea.in_view(Rect2(5000, 0, 10, 10), Rect2(0, 0, 1748, 804), view), whole, "another screen")
	check_eq(SafeArea.in_view(Rect2(0, 0, 10, 10), Rect2(), view), whole, "no window yet")


func test_fit() -> void:
	var parent: Control = Control.new()
	parent.size = Vector2(1000, 500)
	var control: Control = Control.new()
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(control)
	tree.root.add_child(parent)
	for area: Rect2 in [Rect2(100, 0, 850, 480), Rect2(0, 0, 1000, 500)]:
		SafeArea.fit(control, area, parent.size)
		check_eq(control.get_rect(), area, "as large as the area")
	parent.free()
