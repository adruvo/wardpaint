class_name SurfaceReport
extends RefCounted
## Where the aim ray met the world, measured by the world layer for ward painting.

var hit: bool = false
var point: Vector3 = Vector3.ZERO
var normal: Vector3 = Vector3.UP
var distance: float = 0.0
## False for surfaces that never take paint (creatures, water, the sky).
var paintable: bool = true
## Where the painter looked when painting (a line ward runs across it).
var aim: Vector3 = Vector3.FORWARD


static func at(where: Vector3, facing: Vector3, how_far: float) -> SurfaceReport:
	var report: SurfaceReport = SurfaceReport.new()
	report.hit = true
	report.point = where
	report.normal = facing.normalized()
	report.distance = how_far
	return report
