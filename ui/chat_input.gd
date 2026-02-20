extends Control

signal line_sent(line: String)
@onready var line_edit = $LineEdit

func _ready() -> void:
	self.hide()
	return

func _process(_delta: float) -> void:
	if not MP.session_started():
		return
	
	if Input.is_action_just_pressed("message"):
		self.visible = true
		line_edit.grab_focus()
	
	if not line_edit.has_focus() and line_edit.text.is_empty():
		self.visible = false
	
	return

func on_message_entered(line: String) -> void:
	self.hide()
	if not line.is_empty():
		line_edit.clear()
		line_sent.emit(line)
	
	return
