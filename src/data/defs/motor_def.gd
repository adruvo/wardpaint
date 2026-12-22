class_name MotorDef
extends Resource
## Movement numbers of the player (docs/gdd.md, "Player movement"). Metres and seconds.

@export var top_speed: float = 10.0
@export var accel_time: float = 0.10
@export var stop_time: float = 0.12
## Share of the ground acceleration available in the air.
@export var air_control: float = 0.7
## Horizontal speed that strafe jumping cannot raise further.
@export var strafe_cap: float = 12.5
@export var jump_height: float = 1.4
@export var gravity_up: float = 24.0
@export var gravity_down: float = 32.0
@export var max_fall_speed: float = 40.0
@export var coyote_time: float = 0.10
@export var jump_buffer: float = 0.12
@export var slide_speed: float = 14.0
@export var slide_end_speed: float = 10.0
@export var slide_time: float = 0.6
@export var slide_cooldown: float = 1.0
## A slide starts only from at least this ground speed.
@export var slide_min_speed: float = 7.0
## Turn rate of the slide direction toward the stick or keys, radians per second.
@export var slide_steer: float = 1.5
@export var crouch_speed: float = 5.0
@export var stand_height: float = 1.8
@export var crouch_height: float = 1.0
@export var eye_height: float = 1.6
@export var radius: float = 0.35
@export var step_height: float = 0.45
@export var max_slope_degrees: float = 45.0
@export var deep_snow_factor: float = 0.7
## Ice multiplies the time to reach top speed and to stop.
@export var ice_factor: float = 4.0


func jump_velocity() -> float:
	return sqrt(2.0 * gravity_up * jump_height)


func apex_time() -> float:
	return jump_velocity() / gravity_up


func ground_acceleration() -> float:
	return top_speed / accel_time


func ground_deceleration() -> float:
	return top_speed / stop_time


func air_acceleration() -> float:
	return ground_acceleration() * air_control
