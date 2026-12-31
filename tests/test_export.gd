extends "res://tests/support/base_test.gd"
## The filters of the builds leave files out by name. Everything the rest of the game refers to has to stay in.

const PRESETS_PATH: String = "res://export_presets.cfg"
const PLATFORMS: Array[String] = ["macOS", "iOS"]
const IOS_ICON: String = "res://game/assets/ui/app_icon_full.png"
## Stands for the ID of a developer team. The real one is private, the repository is public.
const TEAM_PLACEHOLDER: String = "0000000000"


func test_excluded_files_are_not_needed() -> void:
	for platform: String in PLATFORMS:
		var patterns: PackedStringArray = _exclude_patterns(platform)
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
	for platform: String in PLATFORMS:
		var patterns: PackedStringArray = _exclude_patterns(platform)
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
	for platform: String in PLATFORMS:
		var patterns: PackedStringArray = _exclude_patterns(platform)
		var paths: PackedStringArray = ["res://default_bus_layout.tres"]
		for path: String in _resources("res://game"):
			if path.get_extension() == "gd":
				paths.append(path)
		check(paths.size() > 1, "scripts found")
		for path: String in paths:
			check(ResourceLoader.exists(path), "%s exists" % path)
			check(not _is_excluded(path, patterns), "%s is in the build" % path)


func test_development_files_are_not_in_the_build() -> void:
	for platform: String in PLATFORMS:
		var patterns: PackedStringArray = _exclude_patterns(platform)
		for path: String in ["res://tests/run_tests.gd", "res://tools/relay/relay_server.gd", "res://tools/relay/relay.gd", "res://tools/measure/measure_stages.gd", "res://game/assets/themes/placeholder/placeholder.tres"]:
			check(ResourceLoader.exists(path), "%s exists" % path)
			check(_is_excluded(path, patterns), "%s is left out" % path)
		for path: String in _resources("res://game/assets/themes/placeholder"):
			check_eq(_is_excluded(path, patterns), not path.ends_with("points_popup.tscn"), "%s is left out, unless the diorama uses it" % path)


## The relay for the internet is no part of the game. Without `.gdignore` Godot would import what lies there.
func test_server_is_not_in_the_build() -> void:
	check(FileAccess.file_exists("res://server/.gdignore"), "Godot does not look into the folder")
	check(FileAccess.file_exists("res://server/relay/src/index.js"), "the relay is there")
	for platform: String in PLATFORMS:
		check(_is_excluded("res://server/relay/src/index.js", _exclude_patterns(platform)), "it is left out on %s" % platform)


## Godot reads the icon and the launch image itself when it exports. They do not have to be in the game data.
func test_ios_pictures_can_be_exported() -> void:
	check_eq(_option("iOS", "icons/icon_1024x1024", ""), IOS_ICON, "all sizes of the icon come from the full square")
	var icon: Image = _png(IOS_ICON)
	check_eq(icon.get_size(), Vector2i(1024, 1024), "size of the icon")
	check_eq(icon.detect_alpha(), Image.ALPHA_NONE, "iOS wants an opaque icon")
	var background: Color = _option("iOS", "storyboard/custom_bg_color", Color.BLACK)
	check_eq(_option("iOS", "storyboard/use_custom_bg_color", false), true, "the launch screen has a color of its own")
	for scale: String in ["2x", "3x"]:
		var path: String = _option("iOS", "storyboard/custom_image@%s" % scale, "")
		check(FileAccess.file_exists(path), "without the launch image %s there would be the logo of Godot" % scale)
		var image: Image = _png(path)
		check_eq(image.get_pixel(0, 0).to_html(), background.to_html(), "the launch image %s cannot be seen" % scale)


## The launch screen of iOS goes over into the first picture of Godot without a flash or a logo.
func test_start_has_the_color_of_the_launch_screen() -> void:
	check_eq(ProjectSettings.get_setting("application/boot_splash/show_image"), false, "no logo")
	var color: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	check_eq(color, _option("iOS", "storyboard/custom_bg_color", Color.BLACK), "one color")


func test_ios_settings() -> void:
	check_eq(_option("iOS", "application/bundle_identifier", ""), _option("macOS", "application/bundle_identifier", "-"), "same identifier as on macOS")
	for option: String in ["application/short_version", "application/version"]:
		check_eq(_option("iOS", option, ""), "", "%s comes from project.godot" % option)
	check_eq(_option("iOS", "application/targeted_device_family", -1), 2, "iPhone and iPad")
	check_eq(_option("iOS", "application/export_project_only", false), true, "tools/build_ios.sh calls Xcode itself")
	check_eq(ProjectSettings.get_setting("display/window/handheld/orientation"), DisplayServer.SCREEN_SENSOR_LANDSCAPE, "landscape both ways")
	for option: String in ["display/window/ios/hide_home_indicator", "display/window/ios/hide_status_bar", "display/window/ios/suppress_ui_gesture"]:
		check_eq(ProjectSettings.get_setting(option), true, option)


## Nothing the game does needs a permission or a capability.
func test_ios_asks_for_nothing() -> void:
	var presets: ConfigFile = _presets()
	for option: String in presets.get_section_keys(_section(presets, "iOS") + ".options"):
		for part: String in ["usage_description", "capabilities/", "entitlements/", "additional_plist_content", "user_data/"]:
			check(not option.contains(part), "%s is not set" % option)


func test_no_private_data_in_the_presets() -> void:
	check_eq(_option("iOS", "application/app_store_team_id", ""), TEAM_PLACEHOLDER, "only a placeholder for the team")
	var presets: ConfigFile = _presets()
	for option: String in presets.get_section_keys(_section(presets, "iOS") + ".options"):
		check(not option.contains("provisioning_profile"), "%s is not set" % option)
	check(FileAccess.get_file_as_string("res://.gitignore").split("\n").has("/tools/ios/team_id"), "Git ignores the file with the real ID")


## The file as it is, not what Godot has imported.
func _png(path: String) -> Image:
	var image: Image = Image.new()
	check_eq(image.load_png_from_buffer(FileAccess.get_file_as_bytes(path)), OK, "%s can be read" % path)
	return image


func _presets() -> ConfigFile:
	var presets: ConfigFile = ConfigFile.new()
	check_eq(presets.load(PRESETS_PATH), OK, "presets can be read")
	return presets


## The name of the section, for example "preset.0".
func _section(presets: ConfigFile, platform: String) -> String:
	for section: String in presets.get_sections():
		if presets.get_value(section, "platform", "") == platform:
			return section
	check(false, "there is a preset for %s" % platform)
	return ""


func _option(platform: String, option: String, default: Variant) -> Variant:
	var presets: ConfigFile = _presets()
	return presets.get_value(_section(presets, platform) + ".options", option, default)


func _exclude_patterns(platform: String) -> PackedStringArray:
	var presets: ConfigFile = _presets()
	var section: String = _section(presets, platform)
	check_eq(presets.get_value(section, "export_filter", ""), "all_resources", "everything else is in the build")
	var result: PackedStringArray = []
	for pattern: String in (presets.get_value(section, "exclude_filter", "") as String).split(",", false):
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
