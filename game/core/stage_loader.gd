class_name StageLoader
extends RefCounted
## Загружает карту и отклоняет негодную.

## Причины отказа последней загрузки.
var problems: PackedStringArray = []


## Возвращает null, если карты нет или в ней есть ошибки.
func load_stage(path: String) -> Stage:
	problems = []
	var stage: Stage = null
	if ResourceLoader.exists(path):
		stage = load(path) as Stage
	if stage == null:
		problems.append("файл не найден или это не карта")
	else:
		problems = stage.find_problems()
	return stage if problems.is_empty() else null
