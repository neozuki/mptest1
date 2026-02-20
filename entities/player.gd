extends CharacterBody3D

@onready var camera: Camera3D = $Camera3D
@onready var mesh_body: MeshInstance3D = $PivotBody/MeshBody
@onready var weapon_gun: Node3D = $PivotBody/PivotHandR/Gun
#melee weapon goes here

#audio
@onready var sfx_pain: AudioStreamPlayer3D = $SfxPain
@onready var sfx_swap: AudioStreamPlayer3D = $SfxSwap

#animation
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var pivot_body = $PivotBody
@onready var pivot_head: Node3D = $PivotBody/PivotHead
@onready var pivot_hand_r = $PivotBody/PivotHandR
@onready var pivot_hand_l = $PivotBody/PivotHandL

# fine tune options
@export var mouse_sensitivity: float = 1.0
const base_mouse_sensitivity: float = 0.0015
@export var walk_speed: float = 3.8
@export var sprint_speed: float = 6.2
@export var jump_accel: float = 11.5
@export var gravity: float = 25
@export var death_height: float = -100
@export var cam_fov: float = 80
@export var cam_zoom_speed: float = 8
@export var cam_zoom_min: float = 30
@export var cam_zoom_max: float = 70
var cam_current_fov: float = cam_fov
var cam_current_zoom: float = cam_zoom_max
@export var max_health: float = 100
var _current_health: float = max_health

@export var testing: int = -1

enum BODYSTATE {
	NONE = 0,
	HOLDRIGHT = 2,
	HOLDBOTH = 4,
}
const WIELDING_OFFSET = 8 * 1
enum WIELDING {
	NONE = 0,
	MELEE = 2,
	GUN = 4,
}
const MOVESTATE_OFFSET = 8 * 2
enum MOVESTATE {
	IDLE = 0,
	FALL = 2,
	GROUND = 4,
}
const MOVEMEDIUM_OFFSET = 8 * 3
enum MOVEMEDIUM {
	VOID = 0,
	GROUND = 2,
	WATER = 4,
	AIR = 8
}

var body_state: BODYSTATE = BODYSTATE.NONE
var body_state_elapsed: float = 0
var wielding: WIELDING = WIELDING.NONE

var move_state: MOVESTATE = MOVESTATE.IDLE
var move_medium: MOVEMEDIUM = MOVEMEDIUM.GROUND
var move_state_elapsed: float = 0
var move_state_accumulate: float = 0 #increments based on changing position

#multiplayer
var player_color: Color = Color(0,0,0)
var sync_velocity: Vector3 = Vector3.ZERO
var ghost_velocity: Vector3 = Vector3.ZERO
var sync_rotation: Vector2 = Vector2.ZERO
var ghost_rotation: Vector2 = Vector2.ZERO
var sync_state: int
var _sync_body_state: BODYSTATE = BODYSTATE.NONE
var ghost_body_state: BODYSTATE = BODYSTATE.NONE
var ghost_body_state_elapsed: float = 0
var _sync_wielding: WIELDING = WIELDING.NONE
var ghost_wielding: WIELDING = WIELDING.NONE
var _sync_move_state: MOVESTATE = MOVESTATE.IDLE
var ghost_move_state: MOVESTATE = MOVESTATE.IDLE
var _sync_move_medium: MOVEMEDIUM = MOVEMEDIUM.VOID
var ghost_move_medium: MOVEMEDIUM = MOVEMEDIUM.VOID
var ghost_move_state_elapsed: float = 0
var ghost_move_state_accumulate: float = 0
@onready var multiplayer_synchronizer: MultiplayerSynchronizer = $MultiplayerSynchronizer
@onready var nametag: Label3D = $Nametag

#player input
var move_vector: Vector2 = Vector2.ZERO
var action_pressed: bool = false
var jump_pressed: bool = false
var sprint_pressed: bool = false
var zoom_pressed: bool = false

func _enter_tree() -> void:
	set_multiplayer_authority(str(name).to_int())
	var uid = multiplayer.get_unique_id()
	var auth = str(name).to_int()
	print("Peer %s spawning Player '%s' auth: %s" % [uid, name, auth])

func _ready() -> void:
	var shirt: BaseMaterial3D = mesh_body.get_active_material(0).duplicate()
	mesh_body.set_surface_override_material(0, shirt)
	multiplayer_synchronizer.set_multiplayer_authority(str(name).to_int())
	if is_multiplayer_authority():
		pivot_head.hide()
		camera.current = true
		nametag.hide()
		sfx_pain.volume_db -= 6
	else:
		nametag.text = str(name)
		camera.current = false
		pass

func _unhandled_input(event: InputEvent) -> void:
	if not is_multiplayer_authority():
		return
	
	if event is InputEventMouseMotion && Input.MOUSE_MODE_CAPTURED == Input.mouse_mode:
		var s = mouse_sensitivity * base_mouse_sensitivity
		self.rotation.y -= event.relative.x * s
		camera.rotation.x = clampf(camera.rotation.x - event.relative.y * s, -1.0, 1.5)
		sync_rotation.y = rotation.y
		sync_rotation.x = camera.rotation.x
		return
	
	if (
		event.is_action("forward") or
		event.is_action("back") or
		event.is_action("strafe left") or
		event.is_action("strafe right")
	):
		move_vector = Input.get_vector("strafe left", "strafe right", "forward", "back")
		return
	
	if event.is_action_pressed("jump"):
		jump_pressed = true
		return
	
	if event.is_action_released("jump"):
		jump_pressed = false
		return
	
	if event.is_action_pressed("sprint"):
		sprint_pressed = true
		return
	
	if event.is_action_released("sprint"):
		sprint_pressed = false
		return
	
	if event.is_action_pressed("zoom"):
		zoom_pressed = true
		return
	
	if event.is_action_released("zoom"):
		zoom_pressed = false
		return
	
	if event.is_action_pressed("swap item"):
		swap_item()
		return
	
	if event.is_action_pressed("action"):
		action_pressed = true
		return
	
	if event.is_action_released("action"):
		action_pressed = false
		return
	
	return

func _process(_delta: float) -> void:
	if not is_multiplayer_authority():
		return
	
	if zoom_pressed and Input.is_action_just_pressed("zoom increase"):
		cam_current_zoom = max(cam_current_zoom - 5.0, cam_zoom_min)
	
	if zoom_pressed and Input.is_action_just_pressed("zoom decrease"):
		cam_current_zoom = min(cam_current_zoom + 5.0, cam_zoom_max)
	
	return

func _physics_process(delta: float) -> void:
	update_color()
	if not is_multiplayer_authority():
		_remote_update(delta)
		return
	
	#authority
	if position.y < death_height or _current_health <= 0:
		respawn()
		return
	
	var move_dir: Vector3 = transform.basis * Vector3(move_vector.x, 0, move_vector.y)
	var accel: float = sprint_speed if sprint_pressed else walk_speed
	velocity.x = accel * move_dir.x
	velocity.z = accel * move_dir.z
	if is_on_floor():
		if jump_pressed:
			velocity.y = jump_accel
			if not sfx_pain.playing: sfx_pain.play()
			
		else:
			velocity.y = 0
	else:
		velocity.y += -gravity * delta
	
	update_body_state_animation()
	update_weapon_visibility()
	move_and_slide()
	update_zoom(delta)
	if action_pressed:
		use_item()
	
	_pack_syncvars()
	return

func _remote_update(_delta: float) -> void:
	if is_multiplayer_authority():
		return
	
	_unpack_syncvars()
	velocity = sync_velocity
	rotation.y = sync_rotation.y
	pivot_head.rotation.x = sync_rotation.x
	body_state = _sync_body_state
	wielding = _sync_wielding
	move_state = _sync_move_state
	move_medium = _sync_move_medium
	update_body_state_animation()
	update_weapon_visibility()
	move_and_slide()
	update_nametag()
	return

func use_item() -> void:
	if wielding == WIELDING.GUN and not weapon_gun.is_reloading():
			weapon_gun.shoot.rpc()
	
	return

func respawn() -> void:
	position = Vector3(randf_range(-3, 3), 1, randf_range(-3, 3))
	velocity = Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
	basis = Basis.IDENTITY
	_current_health = max_health
	return

func update_body_state_animation() -> void:
	match body_state:
		BODYSTATE.NONE:
			if animation_player.assigned_animation != "idle":
				animation_player.play("idle")
			
			return
		BODYSTATE.HOLDRIGHT:
			var anim = "fp_aiming" if is_multiplayer_authority() else "right_hand_forward"
			if animation_player.assigned_animation != anim:
				animation_player.play(anim)
			
			
			if not animation_player.is_playing():
				if is_multiplayer_authority():
					pivot_hand_r.basis = camera.basis
					pivot_hand_r.rotation_degrees.x += 90
				else:
					pivot_hand_r.rotation.x = sync_rotation.x + (PI*0.5)
			
		BODYSTATE.HOLDBOTH:
			pass
		_:
			animation_player.play("idle")
	
	return

func update_weapon_visibility() -> void:
	match wielding:
		WIELDING.NONE:
			#melee weapon hide
			weapon_gun.visible = false
		WIELDING.MELEE:
			pass
		WIELDING.GUN:
			weapon_gun.visible = true
	
	return

func _pack_syncvars() -> void:
	if not is_multiplayer_authority():
		return
	
	#sync props
	sync_velocity = velocity
	sync_rotation = Vector2(camera.rotation.x, rotation.y)
	#encode state
	var _body_state = body_state
	var _wielding = wielding << WIELDING_OFFSET
	var _move_state = move_state << MOVESTATE_OFFSET
	var _move_medium = move_medium << MOVEMEDIUM_OFFSET
	sync_state = _body_state | _wielding | _move_state | _move_medium
	return

func _unpack_syncvars() -> void:
	if is_multiplayer_authority():
		return
	
	_sync_body_state = (sync_state & (0xFF)) as BODYSTATE
	_sync_wielding = (sync_state & (0xFF << WIELDING_OFFSET)) >> WIELDING_OFFSET as WIELDING
	_sync_move_state = (sync_state & (0xFF << MOVESTATE_OFFSET)) >> MOVESTATE_OFFSET as MOVESTATE
	_sync_move_medium = (sync_state & (0xFF << MOVEMEDIUM_OFFSET)) >> MOVEMEDIUM_OFFSET as MOVEMEDIUM
	return

func update_nametag() -> void:
	var peer_id: int = self.name.to_int()
	var peer_name: String = MP.get_peerdata(peer_id)["name"]
	if not peer_name.is_empty() && peer_name != nametag.text:
		nametag.text = peer_name
	
	var active_cam: Camera3D = get_viewport().get_camera_3d()
	if active_cam:
		var adjusted_pos = Vector3(
			active_cam.global_position.x,
			nametag.global_position.y,
			active_cam.global_position.z
		)
		adjusted_pos = adjusted_pos - nametag.global_position
		if adjusted_pos.length() > 0.5:
			nametag.visible = true
			nametag.global_basis = Basis.looking_at(adjusted_pos, Vector3.UP, true)
		
		else:
			nametag.visible = false
	
	return

func update_color() -> void:
	var peer_id: int = self.name.to_int()
	var peer_color: Color = MP.get_peerdata(peer_id)["color"]
	var shirt: BaseMaterial3D = mesh_body.get_active_material(0)
	shirt.albedo_color = Color(peer_color.r, peer_color.g, peer_color.b, 1)
	return

func update_zoom(delta: float) -> void:
	if zoom_pressed:
		cam_current_fov = lerpf(cam_current_fov, cam_current_zoom, cam_zoom_speed * delta)
	
	else:
		cam_current_fov = lerpf(cam_current_fov, cam_fov, cam_zoom_speed * delta)
	
	camera.fov = cam_current_fov
	return

func swap_item() -> void:
	#change between nothing, melee, gun
	sfx_swap.play()
	match wielding:
		WIELDING.NONE:
			body_state = BODYSTATE.HOLDRIGHT
			wielding = WIELDING.MELEE
			#weapon melee visible
			
		WIELDING.MELEE:
			wielding = WIELDING.GUN
			#weapon melee hide
			weapon_gun.visible = true
		WIELDING.GUN:
			body_state = BODYSTATE.NONE
			wielding = WIELDING.NONE
			weapon_gun.visible = false
	
	return

@rpc("any_peer", "call_local", "reliable")
func take_damage(damage: float) -> void:
	_current_health -= damage
	if not sfx_pain.playing: sfx_pain.play()
	return
