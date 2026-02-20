extends Node3D

@onready var barrel = $Barrel
@export var bullet_scene: PackedScene
@export var reload_time: float = 0.35 # in seconds
@onready var sfx_gunshot: AudioStreamPlayer3D = $SfxGunshot

var _reloading: float = 0

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if _reloading:
		_reloading = max(0, _reloading - delta)
	
	return

func is_reloading() -> bool:
	return true if _reloading else false

@rpc("authority", "call_local", "reliable")
func shoot() -> void:
	if _reloading:
		return
	
	var owner_id = multiplayer.get_remote_sender_id()
	var new_bullet: Node3D = bullet_scene.instantiate()
	new_bullet.position = barrel.global_position
	new_bullet.rotation = barrel.global_rotation
	new_bullet.set_multiplayer_authority(owner_id)
	get_node("/root/").add_child(new_bullet)
	_reloading += reload_time
	sfx_gunshot.play()
	return
