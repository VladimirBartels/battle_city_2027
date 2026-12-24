extends RefCounted
## Основа тестового файла: `extends "res://tests/support/base_test.gd"`.
## Для каждого метода `test_*` создаётся новый экземпляр. Метод может использовать await.

## Дерево сцены, в котором идёт запуск.
var tree: SceneTree
var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	# Сравнение разных типов через == в GDScript может быть ошибкой выполнения.
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: получено %s, ожидалось %s" % [message, var_to_str(actual), var_to_str(expected)])
