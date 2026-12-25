class_name PlayerProgress
extends RefCounted
## What a player takes from one stage to the next.

## 0 keeps the player out of the next stage.
var lives: int
## Of the whole game. It also tells which lives for points were given already.
var score: int
## Star level of the tank, 0 for a player who was waiting for a new one.
var stars: int


func _init(p_lives: int, p_score: int, p_stars: int) -> void:
	lives = p_lives
	score = p_score
	stars = p_stars
