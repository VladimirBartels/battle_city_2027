class_name Campaign
extends Resource
## The stages of a game in their order. Any number of them.

## How many stages a game can have, from the first one on. A campaign with fewer of them ends with its last one.
const LENGTHS: Array[int] = [10, 20, 30]
const DEFAULT_LENGTH: int = 20

## Paths, not resources: `StageLoader` can then say which stage is missing or wrong.
@export_file_path("*.tres") var stage_paths: Array[String]
