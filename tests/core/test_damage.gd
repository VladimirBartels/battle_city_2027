extends "res://tests/support/core_test.gd"
## Enemy types and what bullets do to tanks.

const PLACE: Vector2i = Vector2i(10, 10) * HALF


func test_enemy_types_take_values_from_balance() -> void:
	for type: Tank.EnemyType in [
		Tank.EnemyType.BASIC, Tank.EnemyType.FAST, Tank.EnemyType.RAPID_FIRE, Tank.EnemyType.ARMORED,
	]:
		var stats: EnemyStats = balance.enemies[type]
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(PLACE, Direction.RIGHT, type)
		check_eq(enemy.hits_left, stats.hits, "hits, type %d" % type)
		simulation.tick({enemy.id: TankCommand.new(Direction.RIGHT, true)})
		check_eq(enemy.position.x, PLACE.x + stats.speed, "speed, type %d" % type)
		check_eq(simulation.bullets[0].position.x, enemy.muzzle().x + stats.bullet_speed, "bullet speed, type %d" % type)
		simulation.tick({enemy.id: TankCommand.new(Direction.RIGHT, true)})
		check_eq(simulation.bullets.size(), stats.bullet_limit, "bullet limit, type %d" % type)


func test_enemy_bullet_removes_brick_but_not_steel() -> void:
	balance.enemies[Tank.EnemyType.RAPID_FIRE].brick_depth = 2
	for depth: int in [1, 2]:
		stage = make_stage()
		put("B", 14, 10, 2, 2)
		put("S", 14, 16, 2, 2)
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var type: Tank.EnemyType = Tank.EnemyType.BASIC if depth == 1 else Tank.EnemyType.RAPID_FIRE
		var ids: Array[int] = [add_enemy(PLACE, Direction.RIGHT, type).id]
		ids.append(add_enemy(Vector2i(10, 16) * HALF, Direction.RIGHT, type).id)
		shoot(ids)
		wait_for_hits()
		check_eq(cells(28, 20, 4, 1), PackedStringArray([".BBB" if depth == 1 else "..BB"]), "brick, depth %d" % depth)
		check_eq(cells(28, 32, 4, 1), PackedStringArray(["SSSS"]), "steel holds")


func test_armored_tank_takes_four_hits() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(PLACE, Direction.UP, Tank.EnemyType.ARMORED)
	for hit: int in 4:
		check(simulation.tanks.has(enemy), "alive before hit %d" % (hit + 1))
		aim_at(enemy)
		wait(1)
		check_eq(enemy.hits_left, 3 - hit, "hits left")
		check_eq(events_of(GameEvent.Type.TANK_HIT).size(), 1 if hit < 3 else 0, "damage event, hit %d" % (hit + 1))
		check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 0 if hit < 3 else 1, "destruction event, hit %d" % (hit + 1))
	check(not simulation.tanks.has(enemy), "destroyed by the fourth hit")


func test_destroyed_event_has_place_and_tank() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(PLACE, Direction.UP)
	aim_at(enemy)
	wait(1)
	var destroyed: Array[GameEvent] = events_of(GameEvent.Type.TANK_DESTROYED)
	check_eq(destroyed.size(), 1, "one event")
	check_eq(destroyed[0].tank_id, enemy.id, "tank")
	check_eq(destroyed[0].position, PLACE + Vector2i(HALF, HALF), "center of the tank")


func test_own_side_is_not_harmed() -> void:
	var first: Tank = start(PLACE, Direction.UP, 0, 2)
	add_bullet(Tank.Team.PLAYER, first.center() - Vector2i(HALF, 0), Direction.RIGHT)
	var enemy: Tank = add_enemy(Vector2i(10, 4) * HALF, Direction.UP)
	add_bullet(Tank.Team.ENEMY, enemy.center() - Vector2i(HALF, 0), Direction.RIGHT)
	wait(1)
	check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.TANK, GameEvent.Surface.TANK], "both bullets stop")
	check_eq(simulation.bullets.size(), 0, "no bullets left")
	check(simulation.tanks.has(first) and simulation.tanks.has(enemy), "both tanks are unharmed")
	check_eq(events_of(GameEvent.Type.TANK_HIT).size(), 0, "no damage event")


func test_protected_tank_stops_bullets_without_harm() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	tank.protection_left = 2
	for tick: int in 2:
		aim_at(tank)
		wait(1)
		check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.TANK], "bullet stops at the tank")
		check_eq(events_of(GameEvent.Type.TANK_HIT).size(), 0, "no damage event")
		check(simulation.tanks.has(tank), "protected in tick %d" % tick)
	aim_at(tank)
	wait(1)
	check(not simulation.tanks.has(tank), "protection is over")


func test_new_player_tank_is_protected_for_set_time() -> void:
	for last_tick: bool in [true, false]:
		simulation = Simulation.new(stage, balance, make_generator())
		var tank: Tank = simulation.tanks[0]
		wait(balance.protection_time - (1 if last_tick else 0))
		aim_at(tank)
		wait(1)
		check_eq(simulation.tanks.has(tank), last_tick, "alive, last tick of protection: %s" % last_tick)


func test_two_bullets_in_one_tick() -> void:
	# Hits before, hits after. A basic tank must not die twice, an armored one takes both hits.
	for type: Tank.EnemyType in [Tank.EnemyType.BASIC, Tank.EnemyType.ARMORED]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var enemy: Tank = add_enemy(PLACE, Direction.UP, type)
		aim_at(enemy)
		add_bullet(Tank.Team.PLAYER, enemy.center() + Vector2i(HALF, 0), Direction.LEFT)
		wait(1)
		check_eq(simulation.bullets.size(), 0, "both bullets stop")
		check_eq(events_of(GameEvent.Type.BULLET_HIT).size(), 2, "both hits are reported")
		check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 1 if type == Tank.EnemyType.BASIC else 0, "destroyed once")
		check_eq(enemy.hits_left, 0 if type == Tank.EnemyType.BASIC else 2, "hits left")
	var tank: Tank = start(PLACE, Direction.UP)
	aim_at(tank)
	add_bullet(Tank.Team.ENEMY, tank.center() + Vector2i(HALF, 0), Direction.LEFT)
	wait(1)
	check_eq(simulation.players[0].lives, 2, "two bullets take one life")


## Three stars, then the tank itself.
func test_hits_take_stars_from_a_player() -> void:
	var tank: Tank = start(PLACE, Direction.RIGHT, 3)
	for left: int in [2, 1, 0]:
		aim_at(tank)
		wait(1)
		check_eq(events_of(GameEvent.Type.TANK_HIT).size(), 1, "hit, %d stars left" % left)
		check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 0, "not destroyed, %d stars left" % left)
		check_eq([tank.stars, simulation.players[0].lives, tank.protection_left], [left, 3, 0], "only a star is lost")
		check(simulation.players[0].tank == tank and tank.position == PLACE and tank.direction == Direction.RIGHT, "the same tank")
	aim_at(tank)
	wait(1)
	check_eq(events_of(GameEvent.Type.TANK_HIT).size(), 0, "no damage event")
	check(simulation.players[0].tank == null, "destroyed without stars")
	check_eq(simulation.players[0].lives, 2, "a life is lost")


func test_two_bullets_take_two_stars() -> void:
	for stars: int in [3, 2, 1]:
		var tank: Tank = start(PLACE, Direction.UP, stars)
		aim_at(tank)
		add_bullet(Tank.Team.ENEMY, tank.center() + Vector2i(HALF, 0), Direction.LEFT)
		wait(1)
		check_eq(events_of(GameEvent.Type.BULLET_HIT).size(), 2, "both hits are reported")
		check_eq(events_of(GameEvent.Type.TANK_HIT).size(), mini(stars, 2), "stars lost of %d" % stars)
		check_eq(simulation.tanks.has(tank), stars > 1, "survives with %d stars" % stars)
		check_eq(simulation.players[0].lives, 3 if stars > 1 else 2, "lives with %d stars" % stars)
		if stars > 1:
			check_eq(tank.stars, stars - 2, "stars left of %d" % stars)


func test_protection_saves_the_stars() -> void:
	var tank: Tank = start(PLACE, Direction.UP, 2)
	tank.protection_left = 1
	aim_at(tank)
	wait(1)
	check_eq([tank.stars, events_of(GameEvent.Type.TANK_HIT).size()], [2, 0], "protected")
	add_bullet(Tank.Team.PLAYER, tank.center() - Vector2i(HALF, 0), Direction.RIGHT)
	wait(1)
	check_eq(tank.stars, 2, "bullets of players take nothing")


## Bullets in flight stay as they are, the next shot follows the lower level.
func test_shots_after_the_loss_of_a_star() -> void:
	var tank: Tank = start(Vector2i(0, 10) * HALF, Direction.RIGHT, 3)
	shoot()
	wait(balance.shot_pause)
	shoot()
	check_eq(simulation.bullets.size(), 2, "two in flight")
	var strong: Array[Bullet] = simulation.bullets.duplicate()
	for left: int in [2, 1]:
		aim_at(tank)
		wait(1)
	check_eq([tank.stars, simulation.bullets], [1, strong], "both fly on")
	for bullet: Bullet in strong:
		check(bullet.pierces_steel and bullet.brick_depth == 2 and bullet.speed == FAST, "as strong as before")
	wait(balance.shot_pause)
	for allowed: bool in [false, false, true]:
		shoot()
		check_eq(events_of(GameEvent.Type.SHOT_FIRED).size(), 1 if allowed else 0, "a shot with %d bullets in flight" % (simulation.bullets.size() - int(allowed)))
		if not allowed:
			simulation.bullets.pop_back()
	var weak: Bullet = simulation.bullets[0]
	check(not weak.pierces_steel and weak.brick_depth == 1, "a bullet of the first level")


func test_bullet_hits_two_tanks_side_by_side() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var left: Tank = add_enemy(PLACE, Direction.UP)
	var right: Tank = add_enemy(PLACE + Vector2i(TILE, 0), Direction.UP)
	var behind: Tank = add_enemy(PLACE - Vector2i(0, TILE), Direction.UP)
	add_bullet(Tank.Team.PLAYER, PLACE + Vector2i(TILE, TILE), Direction.UP)
	wait(1)
	check(not simulation.tanks.has(left) and not simulation.tanks.has(right), "both touched tanks are destroyed")
	check(simulation.tanks.has(behind), "the tank behind them is not")


func test_nearer_tank_covers_farther_one() -> void:
	# Both are within reach of one tick, in either order of creation.
	for near_first: bool in [true, false]:
		start(Vector2i(0, 24) * HALF, Direction.UP)
		var near_place: Vector2i = PLACE + Vector2i(0, 40)
		var far_place: Vector2i = PLACE + Vector2i(TILE, 20)
		var first: Tank = add_enemy(near_place if near_first else far_place, Direction.UP)
		var second: Tank = add_enemy(far_place if near_first else near_place, Direction.UP)
		add_bullet(Tank.Team.PLAYER, PLACE + Vector2i(TILE, TILE + 45), Direction.UP)
		wait(1)
		check_eq(simulation.tanks.has(first), not near_first, "first tank, near first: %s" % near_first)
		check_eq(simulation.tanks.has(second), near_first, "second tank, near first: %s" % near_first)


func test_bullet_destroyed_by_bullet_does_not_harm_tank_behind() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var enemy: Tank = add_enemy(PLACE, Direction.LEFT)
	add_bullet(Tank.Team.PLAYER, PLACE + Vector2i(-40, HALF), Direction.RIGHT)
	shoot([enemy.id])
	check_eq(surfaces(events_of(GameEvent.Type.BULLET_HIT)), [GameEvent.Surface.BULLET, GameEvent.Surface.BULLET], "bullets meet")
	check(simulation.tanks.has(enemy), "the tank is unharmed")


func test_bullet_outlives_its_tank() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var shooter: Tank = add_enemy(Vector2i(2, 10) * HALF, Direction.RIGHT)
	var target: Tank = simulation.players[0].tank
	target.position = Vector2i(16, 10) * HALF
	shoot([shooter.id])
	aim_at(shooter)
	wait(1)
	check(not simulation.tanks.has(shooter), "the shooter is destroyed")
	check_eq(simulation.bullets.size(), 1, "its bullet keeps flying")
	wait_for_hits()
	check(not simulation.tanks.has(target), "and hits")


func test_tanks_destroy_each_other_in_one_tick() -> void:
	var tank: Tank = start(PLACE, Direction.UP)
	var enemy: Tank = add_enemy(Vector2i(20, 10) * HALF, Direction.UP)
	aim_at(tank)
	aim_at(enemy)
	wait(1)
	check(simulation.tanks.is_empty(), "both are gone")
	check_eq(events_of(GameEvent.Type.TANK_DESTROYED).size(), 2, "two events")
	check_eq(simulation.players[0].lives, 2, "one life lost")
	check_eq(simulation.state, Simulation.State.PLAYING, "the battle goes on")


func test_hit_names_its_tanks() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var usual: Tank = add_enemy(PLACE, Direction.UP)
	var guarded: Tank = add_enemy(PLACE + Vector2i(TILE, 0), Direction.UP)
	guarded.protection_left = 1
	# On the line between the two tanks.
	add_bullet(Tank.Team.PLAYER, PLACE + Vector2i(TILE, TILE), Direction.UP)
	wait(1)
	var hit: GameEvent = events_of(GameEvent.Type.BULLET_HIT)[0]
	check_eq(hit.hit_tank_ids, PackedInt32Array([usual.id, guarded.id]), "both tanks")
	check(hit.hit_protection, "one of them was protected in this tick")
	check_eq(guarded.protection_left, 0, "but not any more")
	aim_at(guarded)
	wait(1)
	hit = events_of(GameEvent.Type.BULLET_HIT)[0]
	check_eq(hit.hit_tank_ids, PackedInt32Array([guarded.id]), "one tank")
	check(not hit.hit_protection, "not protected")
	add_bullet(Tank.Team.PLAYER, Vector2i(25, 2) * HALF, Direction.RIGHT)
	wait(1)
	hit = wait_for_hits()[0]
	check_eq([hit.surface, hit.hit_tank_ids.size(), hit.hit_protection], [GameEvent.Surface.BORDER, 0, false], "no tank")


func test_hit_keeps_protection_of_first_tank() -> void:
	start(Vector2i(0, 24) * HALF, Direction.UP)
	var guarded: Tank = add_enemy(PLACE, Direction.UP)
	var usual: Tank = add_enemy(PLACE + Vector2i(TILE, 0), Direction.UP)
	guarded.protection_left = 1
	# On the line between the two tanks.
	add_bullet(Tank.Team.PLAYER, PLACE + Vector2i(TILE, TILE), Direction.UP)
	wait(1)
	var hit: GameEvent = events_of(GameEvent.Type.BULLET_HIT)[0]
	check_eq(hit.hit_tank_ids, PackedInt32Array([guarded.id, usual.id]), "both tanks, the protected one first")
	check(hit.hit_protection, "the unprotected tank after it does not hide the protection")
