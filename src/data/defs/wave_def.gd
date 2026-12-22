class_name WaveDef
extends Resource
## A group of spawns. A wave starts when the previous wave has at most `after_left`
## creatures still fighting, and after its delay.

@export var spawns: Array[SpawnDef] = []
@export var after_left: int = 0
@export var delay: float = 0.0
