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
		tank.position = turned_position(tank, direction, field, tanks)
		tank.direction = direction


static func move(tank: Tank, field: Field, tanks: Array[Tank]) -> void:
	var wanted: int = tank.speed if tank.is_driving else mini(tank.speed, tank.slide_left)
	if wanted == 0:
		return
	var distance: int = free_distance(tank, tank.position, tank.direction, wanted, field, tanks)
	tank.position += Direction.VECTORS[tank.direction] * distance
	if not tank.is_driving:
		tank.slide_left -= distance
		if distance < wanted or not field.is_ice(tank.center()):
			tank.slide_left = 0


## How much of `distance` the tank could drive from `place` before terrain, the field border or another tank.
static func free_distance(
	tank: Tank, place: Vector2i, direction: int, distance: int, field: Field, tanks: Array[Tank]
) -> int:
	var result: int = field.free_distance(place, direction, distance)
	for other: Tank in tanks:
		if other != tank:
			result = mini(result, _distance_to(place, direction, other, result))
	return result


## Where the tank stands after turning: the coordinate across the new direction snaps to a half tile if there is room.
static func turned_position(tank: Tank, direction: int, field: Field, tanks: Array[Tank]) -> Vector2i:
	if direction == tank.direction:
		return tank.position
	var axis: int = Vector2i.AXIS_Y if Direction.is_horizontal(direction) else Vector2i.AXIS_X
	var offset: int = tank.position[axis] % Field.HALF_TILE
	if offset == 0:
		return tank.position
	var lower: int = tank.position[axis] - offset
	var upper: int = lower + Field.HALF_TILE
	var prefers_upper: bool = offset * 2 > Field.HALF_TILE
	if offset * 2 == Field.HALF_TILE:
		# Tie: take the place behind, by the previous movement. A reversal has no "behind", so the lower coordinate is used.
		prefers_upper = tank.direction == (Direction.LEFT if axis == Vector2i.AXIS_X else Direction.UP)
	for value: int in [upper, lower] if prefers_upper else [lower, upper]:
		var place: Vector2i = tank.position
		place[axis] = value
		if field.is_free(place) and not is_taken(place, tanks, tank):
			return place
	return tank.position


## Whether a tank other than `ignored` overlaps a tank-sized place.
static func is_taken(place: Vector2i, tanks: Array[Tank], ignored: Tank = null) -> bool:
	for other: Tank in tanks:
		if other != ignored and other.rect().intersects(Rect2i(place, Vector2i.ONE * Field.TILE)):
			return true
	return false


# Distance to another tank on the path, or `limit` if it is not in the way.
static func _distance_to(place: Vector2i, direction: int, other: Tank, limit: int) -> int:
	var forward: Vector2i = Direction.VECTORS[direction]
	var offset: Vector2i = other.position - place
	var ahead: int = offset.x * forward.x + offset.y * forward.y
	var aside: int = absi(offset.x * forward.y + offset.y * forward.x)
	if ahead <= 0 or aside >= Field.TILE:
		return limit
	return clampi(ahead - Field.TILE, 0, limit)
