class_name StageLoader
extends RefCounted
## Loads a stage and rejects an invalid one.

## Why the last load was rejected.
var problems: PackedStringArray = []


## Returns null if the stage is missing or has problems.
func load_stage(path: String) -> Stage:
	problems = []
	var stage: Stage = null
	if ResourceLoader.exists(path):
		stage = load(path) as Stage
	if stage == null:
		problems.append("file not found or not a stage")
	else:
		problems = stage.find_problems()
	return stage if problems.is_empty() else null
