class_name SoundEffect
extends Resource
## A short sound together with the rules for playing it.

## One of them is chosen every time, never the same one twice in a row.
@export var variants: Array[AudioStream]
## How many of them can be heard at once. For the sounds of a player's tank this counts for every player separately.
@export var limit: int = 1
## Never gives up its voice to another sound and always gets one.
@export var is_important: bool = false
