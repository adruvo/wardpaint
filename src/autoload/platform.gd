extends Node
## Owns the platform backend and Entitlements for the whole run.
## Game code uses Platform.backend / Platform.entitlements only.

const NULL_STORAGE_PATH: String = "user://platform_local.json"

var backend: PlatformBackend
var entitlements: Entitlements


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	backend = PlatformFactory.create(GameConfig.STEAM_APP_ID, NULL_STORAGE_PATH)
	entitlements = Entitlements.new(Entitlements.detect_demo())
	print("Platform: %s, demo: %s" % [backend.backend_name(), entitlements.is_demo()])


func _process(_delta: float) -> void:
	backend.tick()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and backend != null:
		backend.shutdown()


## Also covers get_tree().quit(), which sends no close request. shutdown() may run twice.
func _exit_tree() -> void:
	if backend != null:
		backend.shutdown()
