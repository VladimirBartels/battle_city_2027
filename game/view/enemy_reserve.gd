class_name EnemyReserve
extends Node3D
## Small models beside the field, one for every enemy of the stage that is still to be destroyed.
## The model of a destroyed enemy shrinks and is gone. If the enemy comes back, its model grows again.

var _shrink_ticks: int
## Visible models by index in `Simulation.enemy_order`: ticks until the model would be gone, all of them at full size.
var _ticks_left: Dictionary[int, int] = {}
## By index in `Simulation.enemy_order`.
var _slots: Array[Transform3D] = []
var _types: Array[Tank.EnemyType] = []
## Index of the model in the batch of its type.
var _copies: Array[int] = []
var _batches: Dictionary[Tank.EnemyType, ModelBatch] = {}


func _init(theme: VisualTheme, simulation: Simulation, shrink_ticks: int) -> void:
	_shrink_ticks = shrink_ticks
	_types = simulation.enemy_order
	var scene: Node3D = theme.reserve.instantiate()
	add_child(scene)
	var slots: Node3D = scene.get_node("Slots")
	var slots_by_type: Dictionary[Tank.EnemyType, Array] = {}
	for index: int in _types.size():
		var slot: Node3D = slots.get_node("Slot%02d" % (index + 1))
		_slots.append(scene.transform * slots.transform * slot.transform)
		var same_type: Array = slots_by_type.get_or_add(_types[index], [])
		_copies.append(same_type.size())
		same_type.append(_slots[index])
	for type: Tank.EnemyType in slots_by_type:
		var places: Array[Transform3D] = []
		places.assign(slots_by_type[type])
		_batches[type] = ModelBatch.new(theme.undamaged_enemy_tank(type), places)
		add_child(_batches[type])
		# Their shadows are hardly visible, but would double the cost.
		for mesh: MultiMeshInstance3D in _batches[type].get_children():
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var remaining: Array[int] = simulation.remaining_order()
	for index: int in _types.size():
		if remaining.has(index):
			_ticks_left[index] = _shrink_ticks
		else:
			_batches[_types[index]].hide_copy(_copies[index])


## Once per tick. `remaining`: indices of the enemies still to be destroyed.
func refresh(remaining: Array[int]) -> void:
	for index: int in _types.size():
		var before: int = _ticks_left.get(index, 0)
		var now: int = clampi(before + (1 if remaining.has(index) else -1), 0, _shrink_ticks)
		if now == before:
			continue
		_ticks_left[index] = now
		var batch: ModelBatch = _batches[_types[index]]
		if _ticks_left[index] > 0:
			var size: float = float(_ticks_left[index]) / _shrink_ticks
			batch.place_copy(_copies[index], _slots[index].scaled_local(Vector3.ONE * size))
		else:
			_ticks_left.erase(index)
			batch.hide_copy(_copies[index])


## Whether the model is still there, at least partly.
func has(index: int) -> bool:
	return _ticks_left.has(index)
