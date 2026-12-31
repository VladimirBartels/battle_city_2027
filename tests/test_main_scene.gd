extends "res://tests/support/main_test.gd"

## The field with its frame.
const STAND: AABB = AABB(Vector3(-0.8, -0.6, -0.8), Vector3(14.6, 0.6, 14.6))

## iPad and the smallest window, default window, regular monitor, iPhone, very wide, square, narrow tall window.
const SIZES: Array[Vector2i] = [
	Vector2i(1024, 768), Vector2i(1280, 800), Vector2i(1920, 1080),
	Vector2i(2556, 1179), Vector2i(3200, 900), Vector2i(1000, 1000), Vector2i(960, 1200),
]


func test_field_and_its_sides_are_visible_at_any_aspect() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	var packed: PackedScene = load(path)
	var viewport: SubViewport = SubViewport.new()
	tree.root.add_child(viewport)
	var scene: Main = packed.instantiate()
	scene.settings_path = settings_path
	viewport.add_child(scene)
	var camera: Camera3D = viewport.get_camera_3d()
	check(camera != null, "no active camera in the scene")
	if camera != null:
		for theme: String in ["diorama", "placeholder"]:
			_check_visible(scene, theme, viewport)
	viewport.queue_free()
	await tree.process_frame


## Everything on the table with the boards of two players.
func _check_visible(scene: Main, theme: String, viewport: SubViewport) -> void:
	var camera: Camera3D = viewport.get_camera_3d()
	var points: Array[Vector3] = []
	for corner: int in 8:
		points.append(STAND.get_endpoint(corner))
	var view: GameView = scene.get_node("View")
	view.theme = load("res://game/assets/themes/%s/%s.tres" % [theme, theme])
	view.show_simulation(Simulation.new(load(scene.campaign.stage_paths[0]) as Stage, scene.balance, RandomNumberGenerator.new(), 2))
	var reserve: Node = (view.get("_reserve") as Node).get_child(0)
	var boards: Array[Node3D] = (view.get("_player_boards") as Node).get("_boards")
	check_eq(boards.size(), 2, "player boards")
	for side: Node in [reserve] + boards:
		for mesh: MeshInstance3D in side.find_children("*", "MeshInstance3D", true, false):
			for corner: int in 8:
				points.append(mesh.global_transform * mesh.get_aabb().get_endpoint(corner))
	var slots: Array[Node] = scene.find_children("Slot??", "Marker3D", true, false)
	check_eq(slots.size(), Stage.ENEMY_COUNT, "slots of the reserve")
	for slot: Marker3D in slots:
		# A tank is as large as a tile at most.
		for corner: int in 8:
			points.append(slot.global_transform * AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE).get_endpoint(corner))
	for size: Vector2i in SIZES:
		viewport.size = size
		var screen: Rect2 = Rect2(Vector2.ZERO, size)
		var left: float = camera.unproject_position(Vector3(0, 0, 6.5)).x
		var right: float = camera.unproject_position(Vector3(13, 0, 6.5)).x
		check(absf(left + right - size.x) < 0.1, "the field is in the center at %s" % size)
		for point: Vector3 in points:
			check(screen.has_point(camera.unproject_position(point)), "%s is outside the frame %s, theme %s" % [point, size, theme])


## The touch controls keep clear of it.
func test_camera_knows_the_sides_of_the_frame() -> void:
	var viewport: SubViewport = SubViewport.new()
	tree.root.add_child(viewport)
	var scene: Main = (load("res://game/main.tscn") as PackedScene).instantiate()
	scene.settings_path = settings_path
	viewport.add_child(scene)
	var camera: FieldCamera = scene.get_node("Camera")
	for size: Vector2i in SIZES:
		viewport.size = size
		var expected: Vector2 = Vector2(INF, -INF)
		for corner: int in 8:
			var x: float = camera.unproject_position(STAND.get_endpoint(corner)).x
			expected = Vector2(minf(expected.x, x), maxf(expected.y, x))
		check((camera.frame_sides() - expected).length() < 1.0, "%s at %s, expected %s" % [camera.frame_sides(), size, expected])
	viewport.queue_free()
	await tree.process_frame


## In every window shape the interface is laid out on a canvas of its own size, see `display/window/stretch`.
func test_scores_stay_above_the_field() -> void:
	var viewport: SubViewport = SubViewport.new()
	tree.root.add_child(viewport)
	var scene: Main = (load("res://game/main.tscn") as PackedScene).instantiate()
	scene.settings_path = settings_path
	viewport.add_child(scene)
	var base: Vector2 = Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"), ProjectSettings.get_setting("display/window/size/viewport_height")
	)
	var hud: Hud = scene.get_node("Hud")
	var stand: Array[Node] = scene.get_node("View").find_child("Stand", true, false).find_children("*", "MeshInstance3D", true, false)
	check(not stand.is_empty(), "the stand is found")
	hud.show()
	for size: Vector2 in SIZES:
		viewport.size = (size / minf(size.x / base.x, size.y / base.y)).round()
		var far_edge: float = INF
		for mesh: MeshInstance3D in stand:
			for corner: int in 8:
				var point: Vector3 = mesh.global_transform * mesh.get_aabb().get_endpoint(corner)
				far_edge = minf(far_edge, viewport.get_camera_3d().unproject_position(point).y)
		var longest: Array[String] = ["W".repeat(12), "Щ".repeat(12)]
		for names: Array[String] in [[] as Array[String], longest]:
			for count: int in [1, 2]:
				hud.names = names
				hud.refresh(Simulation.new(load(scene.campaign.stage_paths[0]) as Stage, scene.balance, RandomNumberGenerator.new(), count))
				for frame: int in 2:
					await tree.process_frame
				var tags: Rect2 = (hud.get_node("Scores") as Control).get_global_rect()
				var title: String = "%d players at %s with names %s" % [count, size, names]
				check(tags.size.y <= 59.0, "%s: the tags are %s high" % [title, tags.size.y])
				check(tags.end.y <= far_edge, "%s: the tags end at %s, the stand begins at %s" % [title, tags.end.y, far_edge])
				var pause: Rect2 = (hud.get_node("Pause") as Control).get_global_rect()
				check(tags.end.x + 8.0 <= pause.position.x, "%s: the tags end at %s, the button begins at %s" % [title, tags.end.x, pause.position.x])
	viewport.queue_free()
	await tree.process_frame


func test_view_shows_diorama_at_origin() -> void:
	await _open()
	var view: GameView = main.get_node("View")
	check_eq(view.theme.resource_path, "res://game/assets/themes/diorama/diorama.tres", "active theme")
	# Shaders of the terrain use world position.
	check_eq(view.global_transform, Transform3D.IDENTITY, "place of the view")
	# Light and sky come from the theme only.
	check_eq(main.find_children("*", "WorldEnvironment", true, false).size(), 1, "one sky")
	var suns: Array = main.find_children("*", "DirectionalLight3D", true, false)
	check_eq(suns.filter(func(sun: Node3D) -> bool: return sun.is_visible_in_tree()).size(), 1, "one sun, that of the ceremony is off")
	await _close()
