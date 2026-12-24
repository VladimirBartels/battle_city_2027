class_name EnemyBehavior
extends Resource
## Balance numbers of the computer that drives enemies. Times are in ticks.

## Chance to choose a direction again at a half-tile border, in percent.
@export var turn_chance: int
@export var min_shot_interval: int
@export var max_shot_interval: int
## How long an enemy keeps shooting at an obstacle that a bullet can destroy.
@export var min_hold_time: int
@export var max_hold_time: int

@export_group("Weights of directions, at least 1")
@export var toward_base_weight: int
@export var other_weight: int
@export var back_weight: int
## For a direction where the way must be shot open first.
@export var breakable_weight: int
