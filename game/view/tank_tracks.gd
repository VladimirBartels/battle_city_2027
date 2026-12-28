class_name TankTracks
extends RefCounted
## Runs the tracks of one tank by the distance it drives. Sliding on ice and the snap to the half-tile grid in a turn
## are not driving. A shader parameter is not smoothed by Godot, so it is set in every frame between two ticks, in step
## with the position of the tank.

## Distance driven forwards in tiles, from 0 to `WRAP`. An instance uniform of the materials that have tracks, all
## others ignore it.
const PARAMETER: StringName = &"track_shift"
## Then the distance begins again at 0, so that it stays precise. A multiple of the distance between two cleats, or the
## tracks would jump.
const WRAP: float = 1.0

var _model_id: int = 0
var _meshes: Array[MeshInstance3D] = []
var _position: Vector2i
# After the last two ticks. Less than 0 before a tick in which the distance began again.
var _before: float = 0.0
var _now: float = 0.0
## Number of the last tick of the engine with a tick of the battle.
var _tick: int = -1
var _shown: float = 0.0


func _init(tank: Tank) -> void:
	_position = tank.position


## Called once after every tick. `model` is a new one when the tank changes its look.
func refresh(tank: Tank, model: Node3D) -> void:
	if model.get_instance_id() != _model_id:
		_model_id = model.get_instance_id()
		_meshes.assign(model.find_children("*", "MeshInstance3D", true, false))
		if _shown != 0.0:
			_apply()
	_before = _now
	if tank.is_driving:
		# A turn moves the tank only across its new direction.
		var step: Vector2i = (tank.position - _position) * Direction.VECTORS[tank.direction]
		_now += float(step.x + step.y) / Field.TILE
	_position = tank.position
	var begun: float = floorf(_now / WRAP) * WRAP
	_before -= begun
	_now -= begun
	_tick = Engine.get_physics_frames()


## Called in every frame.
func show_frame() -> void:
	# Without ticks, as in a pause, the tank stands where the last one has put it.
	var part: float = Engine.get_physics_interpolation_fraction() if Engine.get_physics_frames() == _tick else 1.0
	var shift: float = fposmod(lerpf(_before, _now, part), WRAP)
	if shift != _shown:
		_shown = shift
		_apply()


func _apply() -> void:
	for mesh: MeshInstance3D in _meshes:
		mesh.set_instance_shader_parameter(PARAMETER, _shown)
