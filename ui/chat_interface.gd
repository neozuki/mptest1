extends Control

@export var max_messages: int = 8
#prototype message used to display actual messages
@onready var base_message = $PanelContainer/VBoxContainer/MessageContainer/MessageList/BaseMessage
#overall container for chat messages
@onready var message_container = $PanelContainer/VBoxContainer/MessageContainer
#actual node that has messages as children
@onready var message_list = $PanelContainer/VBoxContainer/MessageContainer/MessageList

func _ready() -> void:
	message_container.follow_focus = true
	return

func _process(_delta: float) -> void:
	self.visible = MP.session_started()
	return

func add_message(sender_name: String, line: String) -> void:
	var new_message_label: Label = base_message.duplicate()
	new_message_label.visible = true
	var timestamp = Time.get_datetime_dict_from_system()
	new_message_label.text = "[%02d:%02d:%02d] %s: %s" % [
		timestamp["hour"],
		timestamp["minute"],
		timestamp["second"],
		sender_name,
		line,
	]
	message_list.add_child(new_message_label)
	await get_tree().process_frame
	message_container.ensure_control_visible(new_message_label)
	return

func add_info(line: String, include_stamp: bool = true, color: Vector3 = Vector3.ONE) -> void:
	var new_message_label: Label = base_message.duplicate()
	new_message_label.visible = true
	if include_stamp:
		var timestamp = Time.get_datetime_dict_from_system()
		new_message_label.text = "[%02d:%02d:%02d] %s" % [
			timestamp["hour"],
			timestamp["minute"],
			timestamp["second"],
			line,
		]
	else:
		new_message_label.text = line
	
	new_message_label.modulate = Color(color.x, color.y, color.z, 1)
	message_list.add_child(new_message_label)
	await get_tree().process_frame
	message_container.ensure_control_visible(new_message_label)
	return

#called by clients to send a message to the server
@rpc("any_peer", "call_local", "reliable", 3)
func send_message(line: String) -> void:
	if not multiplayer.is_server():
		return
	
	#can scan / filter messages here
	var sender_id: int = multiplayer.get_remote_sender_id()
	receive_message.rpc(sender_id, line)
	return

#called by server to tell clients about a sent message
@rpc("authority", "call_local", "reliable", 3)
func receive_message(peer_id: int, line: String) -> void:
	var sender_data: Dictionary = MP.get_peerdata(peer_id)
	var sender_name: String = sender_data["name"] if sender_data.has("name") else "???"
	add_message(sender_name, line)
	return

#called by server to give clients info (in chat)
@rpc("authority", "call_local", "reliable", 3)
func receive_info(line: String, include_stamp: bool = true, color: Vector3 = Vector3.ONE) -> void:
	add_info(line, include_stamp, color)
	return

func on_line_entered(line: String) -> void:
	send_message.rpc_id(1, line)
	return
