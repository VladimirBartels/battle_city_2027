extends "res://tests/support/core_test.gd"
## Which enemies of the stage are still to be destroyed.

const ALL: int = Stage.ENEMY_COUNT


func test_enemies_know_their_place_in_the_order() -> void:
	stage.enemies = "ARFBB".repeat(4)
	_open_battle()
	check_eq(simulation.enemy_order.size(), ALL, "all enemies")
	check_eq(simulation.enemy_order.slice(0, 5), [3, 2, 1, 0, 0] as Array[Tank.EnemyType], "types in order")
	check_eq(simulation.players[0].tank.order_index, -1, "a player has no place")
	for index: int in ALL:
		_bring(1)
		var enemy: Tank = simulation.tanks[-1]
		check_eq([enemy.order_index, enemy.enemy_type], [index, simulation.enemy_order[index]], "enemy %d" % index)
		check_eq(_missing(), range(index), "an enemy on the field is not destroyed yet")
		simulation.tanks.erase(enemy)
	check(simulation.remaining_order().is_empty(), "nobody left")


func test_bullet_destroys_one_out_of_turn() -> void:
	_open_battle()
	_bring(4)
	aim_at(simulation.tanks[3])
	wait(1)
	check_eq(_missing(), [2], "the third is gone, the others are not")


func test_two_destroyed_in_one_tick() -> void:
	_open_battle()
	_bring(4)
	aim_at(simulation.tanks[4])
	aim_at(simulation.tanks[1])
	wait(1)
	check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 2, "in one tick")
	check_eq(_missing(), [0, 3], "both are gone")


## In the same tick the next one arrives.
func test_grenade_destroys_those_on_the_field() -> void:
	_open_battle()
	_bring(4)
	wait(balance.enemy_interval)
	simulation.bonuses = [Bonus.new(0, Bonus.Type.GRENADE, simulation.players[0].tank.position)]
	wait(1)
	check_eq(simulation.tanks[-1].order_index, 4, "the fifth has arrived")
	check_eq(_missing(), [0, 1, 2, 3], "only the four are gone")


func test_enemy_outside_of_the_order_has_no_place() -> void:
	_open_battle()
	var extra: Tank = add_enemy(Vector2i(10, 10) * HALF, Direction.UP)
	_bring(1)
	check_eq([extra.order_index, simulation.tanks[-1].order_index], [-1, 0], "it takes nobody's place")
	check_eq(_missing(), [], "all remain")
	aim_at(extra)
	wait(1)
	check(not simulation.tanks.has(extra), "destroyed")
	check_eq(_missing(), [], "still all remain")


func test_hit_that_does_not_destroy() -> void:
	stage.enemies = "A".repeat(ALL)
	_open_battle()
	_bring(1)
	for hits: int in 4:
		check_eq(_missing(), [], "after %d hits" % hits)
		aim_at(simulation.tanks[1])
		wait(1)
	check_eq(_missing(), [0], "after the last hit")


## The player is out of the way of all points.
func _open_battle() -> void:
	balance.enemy_limit = 4
	start(Vector2i(0, 20) * HALF, Direction.UP)


## Waits for the next enemies and moves them away from the points.
func _bring(count: int) -> void:
	for index: int in count:
		while events_of(GameEvent.Type.TANK_SPAWNED).is_empty() or simulation.tanks[-1].order_index < 0:
			wait(1)
		simulation.tanks[-1].position = Vector2i(index * 4, 14) * HALF
		if index < count - 1:
			wait(1)


## Indices of the destroyed enemies.
func _missing() -> Array:
	var remaining: Array[int] = simulation.remaining_order()
	check_eq(remaining.size(), simulation.enemies_left() - simulation.tanks.filter(func(tank: Tank) -> bool:
		return tank.team == Tank.Team.ENEMY and tank.order_index < 0).size(), "as many as are left")
	return range(ALL).filter(func(index: int) -> bool: return not remaining.has(index))
