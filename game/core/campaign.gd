class_name Campaign
extends Resource
## The stages of a game in their order. Any number of them.

## Paths, not resources: `StageLoader` can then say which stage is missing or wrong.
@export_file_path("*.tres") var stage_paths: Array[String]
