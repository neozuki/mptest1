extends CharacterBody3D

@export var timeout: float = 10 #seconds
@export var speed: float = 60 #m/s
@export var sfx_near_min_distance: float = 6 #meters
@export var gravity: float = 4 #m/s
var _time_fired: float = 0 #seconds
@onready var sfx_near: AudioStreamPlayer3D = $SfxNear
@export var max_distance_from_center: float = 100

func _ready() -> void:
	velocity = -global_transform.basis.z * speed
	_time_fired = Time.get_unix_time_from_system()
	return

func _physics_process(delta: float) -> void:
	velocity.y -= gravity * delta
	var distance_to_center: float = global_position.length()
	var elapsed = Time.get_unix_time_from_system() - _time_fired
	if elapsed > timeout or distance_to_center >= max_distance_from_center:
		queue_free()
		return
	
	var col: KinematicCollision3D = move_and_collide(velocity * delta)
	if col:
		var body = col.get_collider(0)
		if body and body.has_method("take_damage") and is_multiplayer_authority():
			body.take_damage.rpc(randf_range(15, 35))

		queue_free()
		return
	
	var listener = get_window().get_camera_3d()
	if listener.doppler_tracking:
		var distance = listener.global_position.distance_to(global_position)
		if distance >= sfx_near_min_distance:
			sfx_near.play()
	
	return
