class_name ControlsWindow
extends MenuWindow
## The keys, opened from the settings. Whoever is alone at this computer may use those of both players.

signal back_chosen

@onready var _back: Button = $Center/Plate/Items/Back


func _ready() -> void:
	super()
	for index: int in KeyLayout.SHARED.size():
		var layout: KeyLayout = KeyLayout.SHARED[index]
		var row: String = "Center/Plate/Items/Keys/Player%d" % (index + 1)
		(get_node(row + "Drive") as Label).text = layout.drive_name
		(get_node(row + "Fire") as Label).text = layout.fire_name
	_back.pressed.connect(back_chosen.emit)


func open() -> void:
	_show_with(_back)
