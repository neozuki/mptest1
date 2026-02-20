#	"player_name"
#	"player_color"
#	"join_address"
#	"server_name"
#	"player_count"
extends Node

@export var default_join_address: String = "localhost"
@export var default_server_name: String = "MPTest Server"
@export var default_player_count: int = 8
@export var default_player_name: String = "Anonymous"
@export var default_player_color: Color = Color(0.65, 0.65, 0)
@export var USER_CONFIG_PATH: String = "user://settings.cfg"
var user_config: ConfigFile
var current_settings: Dictionary

func _enter_tree():
	user_config = ConfigFile.new()
	if OK != load_settings():
		if OK != create_default_settings():
			print("unable to create user settings file")
	return

func get_settings() -> Dictionary:
	return current_settings

func set_settings(settings: Dictionary) -> void:
	current_settings = settings
	return

func load_settings() -> Error:
	var rc: Error
	rc = user_config.load(USER_CONFIG_PATH)
	if OK != rc:
		return rc
	
	current_settings["player_name"] = user_config.get_value("Player", "name", default_player_name)
	current_settings["player_color"] = user_config.get_value("Player", "color", default_player_color)
	current_settings["join_address"] = user_config.get_value("MP", "join_address", default_join_address)
	current_settings["server_name"] = user_config.get_value("MP", "server_name", default_server_name)
	current_settings["player_count"] = user_config.get_value("MP", "player_count", default_player_count)
	return OK

func save_settings() -> Error:
	user_config.set_value("Player", "name", current_settings["player_name"])
	user_config.set_value("Player", "color", current_settings["player_color"])
	user_config.set_value("MP", "join_address", current_settings["join_address"])
	user_config.set_value("MP", "server_name", current_settings["server_name"])
	user_config.set_value("MP", "player_count", current_settings["player_count"])
	return user_config.save(USER_CONFIG_PATH)

func create_default_settings() -> Error:
	user_config.set_value("Player", "name", default_player_name)
	user_config.set_value("Player", "color", default_player_color)
	user_config.set_value("MP", "join_address", default_join_address)
	user_config.set_value("MP", "server_name", default_server_name)
	user_config.set_value("MP", "player_count", default_player_count)
	current_settings["player_name"] = default_player_name
	current_settings["player_color"] = default_player_color
	current_settings["join_address"] = default_join_address
	current_settings["server_name"] = default_server_name
	current_settings["player_count"] = default_player_count
	return user_config.save(USER_CONFIG_PATH)

func change_setting(key: String, to: Variant) -> void:
	current_settings[key] = to
	return
