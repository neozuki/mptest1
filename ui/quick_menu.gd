extends PanelContainer

@onready var start_menu: Control = $"../Menu"

func _process(_delta: float) -> void:
	if start_menu.visible:
		return
	
	self.visible = Input.is_action_pressed("quick menu")
