class_name DemoDef
extends Resource
## What the demo build holds (docs/gdd.md "Demo"): its levels in playing order and the
## levels whose time trial it opens. Finishing the last of its levels ends the demo.

@export var levels: Array[StringName] = []
@export var time_trials: Array[StringName] = []
