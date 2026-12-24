extends "res://tests/support/base_test.gd"

const FIELD_SIZE: float = 13.0


func test_whole_field_is_visible_at_any_aspect() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(path)
	var viewport: SubViewport = SubViewport.new()
	tree.root.add_child(viewport)
	viewport.add_child(packed.instantiate())
	var camera: Camera3D = viewport.get_camera_3d()
	check(camera != null, "no active camera in the scene")
	if camera != null:
		# iPad, default window, regular monitor, iPhone, square, narrow tall window.
		for size: Vector2i in [
			Vector2i(1024, 768), Vector2i(1280, 800), Vector2i(1920, 1080),
			Vector2i(2556, 1179), Vector2i(1000, 1000), Vector2i(960, 1200),
		]:
			viewport.size = size
			var screen: Rect2 = Rect2(Vector2.ZERO, size)
			for corner: Vector3 in [
				Vector3.ZERO, Vector3(FIELD_SIZE, 0, 0),
				Vector3(0, 0, FIELD_SIZE), Vector3(FIELD_SIZE, 0, FIELD_SIZE),
			]:
				check(screen.has_point(camera.unproject_position(corner)), "corner %s is outside the frame %s" % [corner, size])
	viewport.queue_free()
	await tree.process_frame


func test_view_shows_diorama_at_origin() -> void:
	var packed: PackedScene = load("res://game/main.tscn")
	var main: Node = packed.instantiate()
	tree.root.add_child(main)
	var view: GameView = main.get_node("View")
	check_eq(view.theme.resource_path, "res://game/assets/themes/diorama/diorama.tres", "active theme")
	# Shaders of the terrain use world position.
	check_eq(view.global_transform, Transform3D.IDENTITY, "place of the view")
	# Light and sky come from the theme only.
	check_eq(main.find_children("*", "WorldEnvironment", true, false).size(), 1, "one sky")
	check_eq(main.find_children("*", "DirectionalLight3D", true, false).size(), 1, "one sun")
	main.queue_free()
	await tree.process_frame
