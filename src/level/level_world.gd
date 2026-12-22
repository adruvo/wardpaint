class_name LevelWorld
extends Node3D
## The built level: geometry, lights, and the things the runner talks to (pickups,
## doors, trigger zones, boards, the navigation mesh), found by id.

signal navigation_ready

var data: LevelData
var terrain: Terrain
var night: NightEnvironment
var navigation: NavigationRegion3D
var pickups: Dictionary[StringName, PickupNode] = {}
var doors: Dictionary[StringName, DoorNode] = {}
var zones: Array[TriggerZone] = []
var smashables: Dictionary[StringName, Smashable] = {}
## Checkpoint id to [position, yaw in radians]; "start" is the level start.
var spawns: Dictionary[StringName, Array] = {}


func spawn_of(checkpoint: StringName) -> Array:
	if spawns.has(checkpoint):
		return spawns[checkpoint]
	return spawns.get(&"start", [Vector3.ZERO, 0.0])


## Bakes the navigation mesh from the static colliders (creatures path around houses,
## fences and props). Runs at load; the level waits for it.
func bake_navigation() -> void:
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_collision_mask = 1
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.75
	mesh.agent_max_climb = 0.5
	mesh.agent_max_slope = 45.0
	mesh.cell_size = 0.25
	mesh.cell_height = 0.25
	mesh.region_min_size = 4.0
	var source: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(mesh, source, self)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	navigation = NavigationRegion3D.new()
	navigation.name = "Navigation"
	navigation.navigation_mesh = mesh
	add_child(navigation)
	navigation_ready.emit()
