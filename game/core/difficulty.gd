class_name Difficulty
extends Resource
## A level of difficulty: what it changes in the balance. Everything else is the same on all levels.

## New ones only at the end: the settings file and the greeting to a friend carry the number.
enum Level { EASY, MEDIUM, HARD, EXPERT }

const TITLES: Dictionary[Level, String] = {
	Level.EASY: "Easy", Level.MEDIUM: "Medium", Level.HARD: "Hard", Level.EXPERT: "Expert",
}

## Only the values that differ, by their names in `Balance`. A value of a resource in it is written like
## `enemy_behavior:min_shot_interval`.
@export var changes: Dictionary[String, int]


## The whole balance of this level. `base` stays as it is, and the result shares nothing with it.
func make_balance(base: Balance) -> Balance:
	var result: Balance = base.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	for path: String in changes:
		if result.get_indexed(path) is int:
			result.set_indexed(path, changes[path])
		else:
			push_error("The balance has no number '%s'" % path)
	return result
