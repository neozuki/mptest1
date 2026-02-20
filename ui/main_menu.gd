extends MarginContainer
#Join Options
signal join_address_changed(to: String)
signal join_button_pressed()
#Host Options
signal server_name_changed(to: String)
signal player_count_changed(to: int)
signal host_button_pressed()
#Player Options
signal player_name_changed(to: String)
signal player_color_changed(to: Color)

@onready var ui_address = $Tabs/Join/Address/PanelContainer/LineEdit
@onready var ui_server_name = $Tabs/Host/ServerName/PanelContainer/LineEdit
@onready var ui_player_count = $Tabs/Host/Players/PanelContainer/SpinBox
@onready var ui_player_name = $Tabs/Player/Name/PanelContainer/LineEdit
@onready var ui_player_color = $Tabs/Player/ColorBox/ColorPicker
@onready var version: Label = $Version

func _ready() -> void:
	set_options(UserConfig.get_settings())
	#var app_name: String = ProjectSettings.get_setting("application/config/name")
	var app_version: String = ProjectSettings.get_setting("application/config/version")
	version.text = "%s " % [
		app_version
	]

func set_options(opts: Dictionary) -> void:
	for opt in opts:
		match opt:
			"join_address":
				ui_address.text = opts[opt]
			"server_name":
				ui_server_name.text = opts[opt]
			"player_count":
				ui_player_count.value = opts[opt]
			"player_name":
				ui_player_name.text = opts[opt]
			"player_color":
				ui_player_color.color = opts[opt]
			_:
				print("unknown option %s" % opt)
	return

func on_host_pressed() -> void:
	print("HOST GAME PRESSED")
	self.hide()
	UserConfig.save_settings()
	host_button_pressed.emit()
	return

func on_join_pressed() -> void:
	print("JOIN GAME PRESSED")
	self.hide()
	UserConfig.save_settings()
	join_button_pressed.emit()
	return

func on_exit_pressed() -> void:
	UserConfig.save_settings()
	get_tree().quit()

func on_join_address_changed(to: String) -> void:
	UserConfig.change_setting("join_address", to)
	join_address_changed.emit(to)
	return

func on_server_name_changed(to: String) -> void:
	UserConfig.change_setting("server_name", to)
	server_name_changed.emit(to)
	return

func on_player_count_changed(to: float) -> void:
	UserConfig.change_setting("player_count", int(to))
	player_count_changed.emit(int(to))
	return

func on_player_name_changed(to: String) -> void:
	UserConfig.change_setting("player_name", to)
	player_name_changed.emit(to)
	return

func on_player_color_changed(to: Color) -> void:
	UserConfig.change_setting("player_color", to)
	player_color_changed.emit(to)
	return
