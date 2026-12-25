class_name PlayerProgress
extends RefCounted
## What a player takes from one stage to the next.

## 0 for a player who is out of the game.
var lives: int
var score: int
## Star level of the tank, 0 for a player who was waiting for a new one.
var stars: int
var has_extra_life: bool


func _init(p_lives: int, p_score: int, p_stars: int, p_has_extra_life: bool) -> void:
	lives = p_lives
	score = p_score
	stars = p_stars
	has_extra_life = p_has_extra_life
