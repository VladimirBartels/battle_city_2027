class_name TankMotion
extends RefCounted
## Turning, driving and sliding of tanks.


## Turning on command, starting and interrupting a slide.
static func steer(tank: Tank, direction: int, field: Field, tanks: Array[Tank], slide_distance: int) -> void:
	if direction == Direction.NONE:
		if tank.is_driving and field.is_ice(tank.center()):
			tank.slide_left = slide_distance
		tank.is_driving = false
		return
	tank.is_driving = true
	tank.slide_left = 0
	if direction != tank.direction:
		_align(tank, direction, field, tanks)
		tank.direction = direction


static func move(tank: Tank, field: Field, tanks: Array[Tank]) -> void:
	var wanted: int = tank.speed if tank.is_driving else mini(tank.speed, tank.slide_left)
	if wanted == 0:
		return
	var distance: int = field.free_distance(tank.position, tank.direction, wanted)
	for other: Tank in tanks:
		if other != tank:
			distance = mini(distance, _distance_to(tank, other, distance))
	tank.position += Direction.VECTORS[tank.direction] * distance
	if not tank.is_driving:
		tank.slide_left -= distance
		if distance < wanted or not field.is_ice(tank.center()):
			tank.slide_left = 0


# Snaps the coordinate across the new direction to a half tile if there is room.
static func _align(tank: Tank, direction: int, field: Field, tanks: Array[Tank]) -> void:
	var axis: int = Vector2i.AXIS_Y if Direction.is_horizontal(direction) else Vector2i.AXIS_X
	var offset: int = tank.position[axis] % Field.HALF_TILE
	if offset == 0:
		return
	var lower: int = tank.position[axis] - offset
	var upper: int = lower + Field.HALF_TILE
	var prefers_upper: bool = offset * 2 > Field.HALF_TILE
	if offset * 2 == Field.HALF_TILE:
		# Tie: take the place behind, by the previous movement. A reversal has no "behind", so the lower coordinate is used.
		prefers_upper = tank.direction == (Direction.LEFT if axis == Vector2i.AXIS_X else Direction.UP)
	for value: int in [upper, lower] if prefers_upper else [lower, upper]:
		var place: Vector2i = tank.position
		place[axis] = value
		if field.is_free(place) and not _is_taken(place, tank, tanks):
			tank.position = place
			return


static func _is_taken(place: Vector2i, tank: Tank, tanks: Array[Tank]) -> bool:
	for other: Tank in tanks:
		if other != tank and other.rect().intersects(Rect2i(place, Vector2i.ONE * Field.TILE)):
			return true
	return false


# Distance to another tank on the path, or `limit` if it is not in the way.
static func _distance_to(tank: Tank, other: Tank, limit: int) -> int:
	var forward: Vector2i = Direction.VECTORS[tank.direction]
	var offset: Vector2i = other.position - tank.position
	var ahead: int = offset.x * forward.x + offset.y * forward.y
	var aside: int = absi(offset.x * forward.y + offset.y * forward.x)
	if ahead <= 0 or aside >= Field.TILE:
		return limit
	return clampi(ahead - Field.TILE, 0, limit)
