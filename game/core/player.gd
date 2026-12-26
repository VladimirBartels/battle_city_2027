class_name Player
extends RefCounted
## What a player keeps between tanks.

## Top left corner of the spawn point in tile units.
var spawn: Vector2i
## Lives left, including the tank in play.
var lives: int
## null while the player waits for a new tank or has no lives left.
var tank: Tank = null
## Ticks until a new tank may appear.
var respawn_left: int = 0
var score: int = 0
## Whether fire was pressed in the last tick, with or without a tank: only a new press takes a life of the partner.
var holds_fire: bool = false


func _init(p_spawn: Vector2i, p_lives: int) -> void:
	spawn = p_spawn
	lives = p_lives


## Everything but the tank, see `Simulation.state_numbers`.
func state_numbers() -> PackedInt64Array:
	return [spawn.x, spawn.y, lives, respawn_left, score, int(holds_fire)]
