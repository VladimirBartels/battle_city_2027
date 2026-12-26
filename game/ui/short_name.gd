class_name ShortName
extends RefCounted
## The name of a tank within a text. Some alphabets have letters several times as wide as ours, and a sign or a window
## must not grow over the edges of the screen.

## Twelve of our widest letters fit in the usual size of the text.
const MAX_WIDTH: float = 360.0


## `label`: where the name is shown. The rest of a name that is too wide is left out.
static func fit(name: String, label: Label) -> String:
	var font: Font = label.get_theme_font(&"font")
	var size: int = label.get_theme_font_size(&"font_size")
	var result: String = name
	while result.length() > 1 and font.get_string_size(result, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > MAX_WIDTH:
		result = result.trim_suffix("…").left(-1) + "…"
	return result
