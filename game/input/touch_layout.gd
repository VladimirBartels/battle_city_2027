class_name TouchLayout
extends RefCounted
## Where the touch controls are, in units of the viewport: what is drawn and, larger than that, what reacts. The controls
## stand in the free columns beside the field, at the lower edge.

const MARGIN: float = 8.0
const TEXT_GAP: float = 16.0
## Of the cross, from one end to the other. On an iPhone 250 units are 125 points and an arrow is 45 points wide.
const MIN_CROSS: float = 156.0
const MAX_CROSS: float = 250.0
## Radius of the stick and of the fire button. The smaller ones cover only the frame of the field on an iPad.
const MIN_RADIUS: float = 65.0
const MAX_RADIUS: float = 100.0
## Of the size of a control: how far around it a touch still counts. Towards the edge of the screen everything counts.
const REACH: float = 0.25

## The left half of the screen, where the stick appears under the thumb.
var stick_area: Rect2
## Without a thumb the stick is shown here.
var stick_rest: Vector2
var stick_radius: float
var cross: Rect2
var cross_area: Rect2
var fire_center: Vector2
var fire_radius: float
var fire_area: Rect2
## Where a short text begins on both sides, from the sides and the lower edge of the safe area: above the controls or, if
## they stand in front of the field, beside them.
var text_inset: Vector2


## `view`: the size of the viewport. `safe`: the part of it without a notch and rounded corners. `frame_left` and
## `frame_right`: the ends of the field with its frame, which the controls leave free as far as there is room.
func _init(view: Vector2 = Vector2.ZERO, safe: Rect2 = Rect2(), frame_left: float = 0.0, frame_right: float = 0.0) -> void:
	var room: float = minf(frame_left - safe.position.x, safe.end.x - frame_right)
	var cross_size: float = clampf(room - 2.0 * MARGIN, MIN_CROSS, MAX_CROSS)
	var radius: float = clampf(room / 2.0 - MARGIN, MIN_RADIUS, MAX_RADIUS)
	# All on one height, for thumbs of two hands.
	var height: float = safe.end.y - MARGIN - cross_size / 2.0
	var cross_center: Vector2 = Vector2(safe.position.x + maxf(room / 2.0, MARGIN + cross_size / 2.0), height)
	cross = Rect2(cross_center - Vector2.ONE * cross_size / 2.0, Vector2.ONE * cross_size)
	stick_radius = radius
	stick_rest = Vector2(safe.position.x + maxf(room / 2.0, MARGIN + radius), height)
	fire_radius = radius
	fire_center = Vector2(safe.end.x - maxf(room / 2.0, MARGIN + radius), height)
	stick_area = Rect2(0.0, 0.0, view.x / 2.0, view.y)
	var cross_reach: Rect2 = cross.grow(cross_size * REACH)
	cross_area = Rect2(0.0, cross_reach.position.y, cross_reach.end.x, view.y - cross_reach.position.y)
	var fire_corner: Vector2 = fire_center - Vector2.ONE * fire_radius * (1.0 + 2.0 * REACH)
	fire_area = Rect2(fire_corner, view - fire_corner)
	if room >= cross_size:
		text_inset = Vector2(0.0, safe.end.y - cross.position.y + TEXT_GAP)
	else:
		text_inset = Vector2(cross.end.x - safe.position.x + TEXT_GAP, TEXT_GAP)
