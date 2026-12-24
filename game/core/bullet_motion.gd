class_name BulletMotion
extends RefCounted
## Bullet paths within a tick and the effects of hits. The field does not change while bullets fly:
## hits are applied afterwards, so the order of bullets in the list does not affect the result.


## Checks the full path of every bullet for the tick. Does not move the bullets.
static func find_contacts(bullets: Array[Bullet], field: Field, tanks: Array[Tank]) -> Array[BulletContact]:
	var contacts: Array[BulletContact] = []
	for bullet: Bullet in bullets:
		var contact: BulletContact = BulletContact.new(bullet)
		_touch_terrain(contact, field)
		for tank: Tank in tanks:
			# Snapping on a turn can push a tank forward onto its own slow bullet.
			if tank.id != bullet.owner_id:
				_touch_tank(contact, tank)
		contacts.append(contact)
	_touch_bullets(contacts)
	return contacts


## Changes the field. A bullet removes brick in a strip, everything else is hit only in the first layer.
static func apply(contact: BulletContact, field: Field) -> void:
	var bullet: Bullet = contact.bullet
	if contact.touches_base:
		field.base_alive = false
	if bullet.pierces_steel:
		for cell: int in contact.steel_cells:
			field.remove_steel(cell)
	if contact.touches_brick:
		var step: int = 1 if Direction.is_forward(bullet.direction) else -1
		for depth: int in bullet.brick_depth:
			var layer: int = contact.layer + depth * step
			if Field.has_layer(layer):
				for lane: int in _lanes(bullet, Bullet.BRICK_HALF_WIDTH):
					field.remove_brick(Field.layer_cell(layer, lane, bullet.direction))


static func _touch_terrain(contact: BulletContact, field: Field) -> void:
	var bullet: Bullet = contact.bullet
	var direction: int = bullet.direction
	var edge: int = bullet.position.x if Direction.is_horizontal(direction) else bullet.position.y
	var layer: int = Field.first_layer(edge, direction)
	while Field.layer_distance(edge, layer, direction) < bullet.speed:
		if not Field.has_layer(layer):
			contact.add_surface(GameEvent.Surface.BORDER)
		else:
			_touch_layer(contact, layer, field)
		if contact.surface != GameEvent.Surface.NONE:
			contact.layer = layer
			contact.distance = Field.layer_distance(edge, layer, direction)
			return
		layer += 1 if Direction.is_forward(direction) else -1


static func _touch_layer(contact: BulletContact, layer: int, field: Field) -> void:
	var bullet: Bullet = contact.bullet
	for lane: int in _lanes(bullet, Bullet.BRICK_HALF_WIDTH):
		if field.cells[Field.layer_cell(layer, lane, bullet.direction)] == Field.Terrain.BRICK:
			contact.touches_brick = true
			contact.add_surface(GameEvent.Surface.BRICK)
	for lane: int in _lanes(bullet, Bullet.HALF_WIDTH):
		var cell: int = Field.layer_cell(layer, lane, bullet.direction)
		if field.cells[cell] == Field.Terrain.STEEL:
			contact.steel_cells.append(cell)
			contact.add_surface(GameEvent.Surface.STEEL)
		elif field.cells[cell] == Field.Terrain.BASE:
			contact.touches_base = true
			contact.add_surface(GameEvent.Surface.BASE)


static func _touch_tank(contact: BulletContact, tank: Tank) -> void:
	var bullet: Bullet = contact.bullet
	var forward: Vector2i = Direction.VECTORS[bullet.direction]
	var offset: Vector2i = tank.center() - bullet.position
	var ahead: int = offset.x * forward.x + offset.y * forward.y
	var aside: int = absi(offset.x * forward.y + offset.y * forward.x)
	if ahead <= -Field.HALF_TILE or aside >= Field.HALF_TILE + Bullet.HALF_WIDTH:
		return
	var distance: int = maxi(0, ahead - Field.HALF_TILE)
	if distance >= bullet.speed or distance > contact.distance:
		return
	if distance < contact.distance:
		# The tank is closer than the terrain, so the bullet will not reach the terrain.
		contact.distance = distance
		contact.touches_brick = false
		contact.touches_base = false
		contact.steel_cells.clear()
	contact.add_surface(GameEvent.Surface.TANK)


# Bullets of different teams destroy each other. The path of a tick is walked in small steps, all bullets
# at once; the fastest bullet moves one tile unit per step.
static func _touch_bullets(contacts: Array[BulletContact]) -> void:
	var pairs: Array[Array] = []
	var steps: int = 0
	for i: int in contacts.size():
		for j: int in range(i + 1, contacts.size()):
			var first: Bullet = contacts[i].bullet
			var second: Bullet = contacts[j].bullet
			if first.team != second.team and _path(first).intersects(_path(second)):
				pairs.append([contacts[i], contacts[j]])
				steps = maxi(steps, maxi(first.speed, second.speed))
	if pairs.is_empty():
		return
	for step: int in steps + 1:
		for pair: Array in pairs:
			var first: BulletContact = pair[0]
			var second: BulletContact = pair[1]
			if not _is_flying(first, step, steps) or not _is_flying(second, step, steps):
				continue
			var first_distance: int = first.bullet.speed * step / steps
			var second_distance: int = second.bullet.speed * step / steps
			if first.bullet.body(first_distance).intersects(second.bullet.body(second_distance)):
				_cancel(first, first_distance)
				_cancel(second, second_distance)


static func _path(bullet: Bullet) -> Rect2i:
	return bullet.body(0).merge(bullet.body(bullet.speed))


# Whether the bullet got as far as this step without meeting an obstacle or another bullet.
static func _is_flying(contact: BulletContact, step: int, steps: int) -> bool:
	return contact.surface != GameEvent.Surface.BULLET and contact.bullet.speed * step <= contact.distance * steps


static func _cancel(contact: BulletContact, distance: int) -> void:
	contact.distance = distance
	contact.surface = GameEvent.Surface.BULLET
	contact.touches_brick = false
	contact.touches_base = false
	contact.steel_cells.clear()


# Indices of the layer cells touched by a bullet with this half width.
static func _lanes(bullet: Bullet, half_width: int) -> Array:
	var center: int = bullet.position.y if Direction.is_horizontal(bullet.direction) else bullet.position.x
	return range(maxi(0, (center - half_width) / Field.CELL), mini(Field.GRID, (center + half_width - 1) / Field.CELL + 1))
