extends "res://tests/support/base_test.gd"
## The filter of the macOS build leaves files out by name. Everything the rest of the game refers to has to stay in.

const PRESETS_PATH: String = "res://export_presets.cfg"


func test_excluded_files_are_not_needed() -> void:
	var patterns: PackedStringArray = _exclude_patterns()
	var main_scene: String = ProjectSettings.get_setting("application/run/main_scene")
	check(not _is_excluded(main_scene, patterns), "the main scene is in the build")
	var shipped: int = 0
	for path: String in _resources("res://game"):
		if _is_excluded(path, patterns):
			continue
		shipped += 1
		for dependency: String in ResourceLoader.get_dependencies(path):
			# "uid::type::path" or only a path.
			var needed: String = dependency.get_slice("::", 2) if dependency.contains("::") else dependency
			check(not _is_excluded(needed, patterns), "%s needs %s, which is not in the build" % [path, needed])
	check(shipped > 0, "resources found")


## Nothing refers to these as a resource: the stages are loaded by their paths, the icon is a project setting.
func test_files_loaded_by_path_are_in_the_build() -> void:
	var patterns: PackedStringArray = _exclude_patterns()
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	var campaign: Campaign = main.get("campaign")
	var paths: Array[String] = [campaign.resource_path, ProjectSettings.get_setting("application/config/icon")]
	paths.append_array(campaign.stage_paths)
	check(not campaign.stage_paths.is_empty(), "there are stages")
	main.free()
	for path: String in paths:
		check(ResourceLoader.exists(path), "%s exists" % path)
		check(not _is_excluded(path, patterns), "%s is in the build" % path)


## Scripts are used by class name, and the engine loads the audio buses itself. No resource shows that they are needed.
func test_scripts_and_audio_buses_are_in_the_build() -> void:
	var patterns: PackedStringArray = _exclude_patterns()
	var paths: PackedStringArray = ["res://default_bus_layout.tres"]
	for path: String in _resources("res://game"):
		if path.get_extension() == "gd":
			paths.append(path)
	check(paths.size() > 1, "scripts found")
	for path: String in paths:
		check(ResourceLoader.exists(path), "%s exists" % path)
		check(not _is_excluded(path, patterns), "%s is in the build" % path)


func test_development_files_are_not_in_the_build() -> void:
	var patterns: PackedStringArray = _exclude_patterns()
	for path: String in ["res://tests/run_tests.gd", "res://tools/relay/relay_server.gd", "res://tools/relay/relay.gd", "res://tools/measure/measure_stages.gd", "res://game/assets/themes/placeholder/placeholder.tres"]:
		check(ResourceLoader.exists(path), "%s exists" % path)
		check(_is_excluded(path, patterns), "%s is left out" % path)
	for path: String in _resources("res://game/assets/themes/placeholder"):
		check_eq(_is_excluded(path, patterns), not path.ends_with("points_popup.tscn"), "%s is left out, unless the diorama uses it" % path)


## The relay for the internet is no part of the game. Without `.gdignore` Godot would import what lies there.
func test_server_is_not_in_the_build() -> void:
	check(FileAccess.file_exists("res://server/.gdignore"), "Godot does not look into the folder")
	check(FileAccess.file_exists("res://server/relay/src/index.js"), "the relay is there")
	check(_is_excluded("res://server/relay/src/index.js", _exclude_patterns()), "it is left out")


func _exclude_patterns() -> PackedStringArray:
	var presets: ConfigFile = ConfigFile.new()
	check_eq(presets.load(PRESETS_PATH), OK, "presets can be read")
	check_eq(presets.get_value("preset.0", "export_filter", ""), "all_resources", "everything else is in the build")
	var result: PackedStringArray = []
	for pattern: String in (presets.get_value("preset.0", "exclude_filter", "") as String).split(",", false):
		result.append(pattern.strip_edges())
	return result


## The way Godot compares: the path from the project root or the file name, ignoring case.
func _is_excluded(path: String, patterns: PackedStringArray) -> bool:
	for pattern: String in patterns:
		if path.trim_prefix("res://").matchn(pattern) or path.get_file().matchn(pattern):
			return true
	return false


func _resources(folder: String) -> PackedStringArray:
	var result: PackedStringArray = []
	for file: String in DirAccess.get_files_at(folder):
		if ResourceLoader.exists(folder.path_join(file)):
			result.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		result.append_array(_resources(folder.path_join(child)))
	return result
