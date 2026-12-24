extends RefCounted
## Base of a test file: `extends "res://tests/support/base_test.gd"`.
## A new instance is created for every `test_*` method. A method may use await.

## Scene tree the run takes place in.
var tree: SceneTree
var failures: PackedStringArray = []


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	# Comparing different types with == can be a runtime error in GDScript.
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%s: got %s, expected %s" % [message, var_to_str(actual), var_to_str(expected)])
