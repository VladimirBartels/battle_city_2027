class_name PartnerBehavior
extends Resource
## Balance numbers of the computer that plays as a partner. Times are in ticks, distances in half tiles.

@export_group("Attention")
## From the moment a tank or a bullet comes into sight until the partner knows of it.
@export var reaction_time: int
## How long an enemy has to be in line before the partner turns to it and shoots.
@export var aim_time: int
## How long the partner remembers where an enemy went into the forest.
@export var memory_time: int
## From one choice of a goal to the next.
@export var think_time: int
## How long the partner stands in the way of another player before it gives way.
@export var yield_time: int

@export_group("Shooting")
## Longest distance of a shot at an enemy.
@export var sight: int
## The partner drives on towards an enemy in line until it is this near.
@export var close_range: int
## Time between two shots at enemies.
@export var min_shot_interval: int
@export var max_shot_interval: int
## Chance to defend itself against a bullet it has noticed, in percent.
@export var dodge_chance: int
## What the partner expects of its bullets before it has seen one of them, in tile units per tick.
@export var expected_bullet_speed: int

## The partner drives to the goal with the lowest sum of the way and these numbers. One half tile of free way costs 10.
@export_group("Choice of the goal")
## Extra way through brick, for one half tile. The same for steel, which only a tank with all stars can open.
@export var brick_cost: int
@export var steel_cost: int
## For every half tile between an enemy and the base.
@export var base_weight: int
## An enemy this near to the base is a danger: it comes before everything else.
@export var danger_range: int
## Added to everything that is no danger while there is one.
@export var danger_weight: int
## Added to an enemy that is nearer to another player.
@export var leave_weight: int
## Added to an enemy other than the one it is after already.
@export var switch_weight: int
## Added to a bonus.
@export var bonus_weight: int
## A bonus farther away than this does not interest the partner.
@export var bonus_range: int
## How long a bonus that is nearer to another player is left to that player.
@export var bonus_patience: int

## The partner is a defender: as long as another player is in the battle, it stays in the lower part of the field.
@export_group("Defending")
## First row of its part, in half tiles from the top.
@export var home_row: int
## An enemy this near above that row is met from below. To finish one the partner may go as far up itself.
@export var border_range: int
## Longest time above that row.
@export var finish_time: int
## Its part may be cut in two. Longest time for changing to the other side, and shortest time from one change to the next.
@export var cross_time: int
@export var cross_pause: int
## Added to every half tile of a way above that row.
@export var border_cost: int
## Farthest guard post from the base, across and up.
@export var guard_range: int
## Added to a post on the side of the base where another player is.
@export var side_weight: int
## Time at one post, unless the danger moves.
@export var min_guard_time: int
@export var max_guard_time: int
