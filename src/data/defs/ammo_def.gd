class_name AmmoDef
extends Resource
## One kind of ammunition: how much the painter can carry and how the HUD draws it.

enum Icon { SHELL, BULLET, NAIL, POT }

@export var id: StringName = &""
@export var name_key: String = ""
@export var max_amount: int = 100
@export var icon: Icon = Icon.SHELL
