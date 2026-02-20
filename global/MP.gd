extends Node

signal peer_connected(id)
signal peer_disconnected(id)
signal connection_success()
signal connection_failed()
signal connection_lost()
signal session_info_updated(peerdata: Dictionary)
signal peer_registered(peerdata: Dictionary)

enum CHANNEL {
	SESSIONDATA = 2,
	POBJDATA = 3,
	MOBJDATA = 4,
	IOBJDATA = 5,
	MISCDATA = 6,
}

@export var DEFAULT_ADDRESS: String = "127.0.0.1"
@export var SERVER_PORT: int = 9904
@export var MAX_PLAYERS: int = 32
@export var DEFAULT_PEER_NAME: String = "Anonymous"
@export var DEFAULT_COLOR: Color = Color(0.65, 0.55, 0.20)

var upnp: UPNP = UPNP.new()
var ports_mapped: bool = false
var _session_started: bool = false

var session_peers: Dictionary = {} # host has 'real' info, clients have host-defined info + their own real info
var session_start_time: float = 0
var session_last_update: float = 0

var local_peer_data: Dictionary = {
	"name": "Anonymous",
	"color": DEFAULT_COLOR,
}

#multiplayer api signals
#	server & client
#	multiplayer.peer_connected
#	multiplayer.peer_disconnected
#
#	client only
#	multiplayer.connected_to_server
#	multiplayer.connection_failed
#	multiplayer.server_disconnected
enum MODE { SERVER, CLIENT }

func _process(_delta: float) -> void:
	if not _session_started:
		return
	
	if multiplayer.is_server() and 2.0 < (Time.get_unix_time_from_system() - session_last_update):
		var timestamp: float = Time.get_unix_time_from_system()
		update_session_info.rpc(timestamp, session_peers)
		session_last_update = timestamp
	
	return

func create_server() -> Error:
	var rc: Error
	rc = init_upnp()
	if OK != rc:
		print("Failed to start server: error %s" % rc)
		#return rc
	
	connect_signals(MODE.SERVER)
	var peer = ENetMultiplayerPeer.new()
	rc = peer.create_server(SERVER_PORT, MAX_PLAYERS)
	if OK != rc:
		print("Failed to start server: error %s" % rc)
		return rc
	
	peer.get_host().compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	session_peers[multiplayer.get_unique_id()] = local_peer_data
	session_start_time = Time.get_unix_time_from_system()
	session_last_update = Time.get_unix_time_from_system()
	_session_started = true
	return OK

func join_server(address: String) -> Error:
	var rc: Error
	rc = init_upnp()
	if OK != rc:
		print("Failed to join server: error %s" % rc)
		#return rc
	
	connect_signals(MODE.CLIENT)
	if address.is_empty():
		address = DEFAULT_ADDRESS
	
	var peer = ENetMultiplayerPeer.new()
	rc = peer.create_client(address, SERVER_PORT)
	if OK != rc:
		print("Failed to join server: error %s" % rc)
		return rc
	
	peer.get_host().compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	session_peers[multiplayer.get_unique_id()] = local_peer_data
	return OK

func connect_signals(mode: MODE) -> void:
	if not multiplayer.peer_connected.is_connected(handle_peer_connected): multiplayer.peer_connected.connect(handle_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(handle_peer_disconnected): multiplayer.peer_disconnected.connect(handle_peer_disconnected)
	
	if MODE.CLIENT == mode:
		if not multiplayer.connected_to_server.is_connected(handle_connection_success): multiplayer.connected_to_server.connect(handle_connection_success)
		if not multiplayer.connection_failed.is_connected(handle_connection_failed): multiplayer.connection_failed.connect(handle_connection_failed)
		if not multiplayer.server_disconnected.is_connected(handle_connection_lost): multiplayer.server_disconnected.connect(handle_connection_lost)
	
	return

func init_upnp() -> Error:
	var rc: int
	rc = upnp.discover()
	if UPNP.UPNPResult.UPNP_RESULT_SUCCESS != rc:
		print("failed to discover upnp")
		return ERR_CANT_ACQUIRE_RESOURCE
	
	if not (upnp.get_gateway() and upnp.get_gateway().is_valid_gateway()):
		print("upnp invalid gateway")
		return ERR_CANT_ACQUIRE_RESOURCE
	
	if 0 != upnp.add_port_mapping(SERVER_PORT, SERVER_PORT, ProjectSettings.get_setting("application/config/name"), "UDP"):
		push_error("UPNP MAPPING REJECTED: %s" % rc)
		return ERR_CANT_ACQUIRE_RESOURCE
		
	if 0 != upnp.add_port_mapping(SERVER_PORT, SERVER_PORT, ProjectSettings.get_setting("application/config/name"), "TCP"):
		push_error("UPNP MAPPING REJECTED: %s" % rc)
		return ERR_CANT_ACQUIRE_RESOURCE
	
	ports_mapped = true
	return OK

func shutdown_upnp() -> void:
	upnp.delete_port_mapping(SERVER_PORT, "UDP")
	upnp.delete_port_mapping(SERVER_PORT, "TCP")

func handle_peer_connected(peer_id: int) -> void:
	if session_peers.has(peer_id):
		return
	
	session_peers[peer_id] = {
		"name": "",
		"color": Color(0,0,0,0),
	}
	peer_connected.emit(peer_id)
	print( peer_connected.get_connections() )
	print(
		"%s handle_peer_connected %s (%s connected)"
		% [multiplayer.get_unique_id(), peer_id, session_peers.size()]
	)
	if multiplayer.is_server():
		update_session_info.rpc(Time.get_unix_time_from_system(), session_peers)
	return

func handle_peer_disconnected(peer_id: int) -> void:
	session_peers.erase(peer_id)
	print(
		"%s handle_peer_disconnected %s (%s connected)"
		% [multiplayer.get_unique_id(), peer_id, session_peers.size()]
	)
	peer_disconnected.emit(peer_id)
	return

func handle_connection_success() -> void:
	print(
		"%s handle_connection_success"
		% [multiplayer.get_unique_id()]
	)
	session_start_time = Time.get_unix_time_from_system()
	session_last_update = Time.get_unix_time_from_system()
	_session_started = true
	send_peer_data.rpc_id(1, local_peer_data)
	connection_success.emit()
	return

func handle_connection_failed() -> void:
	print("handle_connection_failed")
	_session_started = false
	session_start_time = 0
	session_last_update = 0
	connection_failed.emit()
	return

func handle_connection_lost() -> void:
	print("handle_connection_lost")
	_session_started = false
	session_start_time = 0
	session_last_update = 0
	connection_lost.emit()
	return

func _notification(what: int) -> void:
	if (
		(what == NOTIFICATION_WM_CLOSE_REQUEST || what == NOTIFICATION_PREDELETE)
		&& ports_mapped
	):
		shutdown_upnp()
		ports_mapped = false
	return

@rpc("any_peer", "call_remote", "reliable", 2)
func send_peer_data(pd: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	
	var id = multiplayer.get_remote_sender_id()
	if 0 == id:
		return
	
	session_peers[id] = pd
	print("Registered '%s' id: %s" % [pd["name"], id])
	print_session()
	peer_registered.emit(pd)
	return

func set_local_peer_data(pd: Dictionary) -> void:
	local_peer_data = pd
	return

#Server calls this rpc to give updated session info to one / all clients
@rpc("authority", "call_remote", "reliable", 2)
func update_session_info(timestamp: float, peerdata: Dictionary) -> void:
	if multiplayer.is_server():
		return
	
	if session_last_update > timestamp: #shouldnt happen with reliable
		return
	
	session_last_update = timestamp
	for peer in peerdata:
		session_peers[peer] = peerdata[peer]
	
	session_info_updated.emit(peerdata)
	return

func print_session() -> void:
	print("%s connected" % session_peers.size())
	for peer in session_peers:
		print("- %s: %s" % [peer, session_peers[peer]])

#unix timestamp, in seconds
func get_session_start_time() -> float:
	return session_start_time

#in seconds
func get_session_duration() -> float:
	return Time.get_unix_time_from_system() - session_start_time

func get_peerdata(peer_id: int) -> Dictionary:
	if session_peers.has(peer_id):
		return session_peers[peer_id]
	
	return {}

func session_started() -> bool:
	return _session_started

func get_session_peers() -> Dictionary:
	return session_peers
