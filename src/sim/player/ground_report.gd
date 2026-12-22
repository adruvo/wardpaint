class_name GroundReport
extends RefCounted
## What the world layer measured after moving the player's capsule.

enum Surface { NORMAL, DEEP_SNOW, ICE }

var grounded: bool = false
var floor_normal: Vector3 = Vector3.UP
var surface: Surface = Surface.NORMAL
## False when a ceiling is too low to stand up from a crouch.
var can_stand: bool = true


static func on_floor(kind: Surface = Surface.NORMAL) -> GroundReport:
	var report: GroundReport = GroundReport.new()
	report.grounded = true
	report.surface = kind
	return report


static func in_air() -> GroundReport:
	return GroundReport.new()
