class_name Hud
extends CanvasLayer

signal upgrade_chosen(index: int)
signal restart_pressed

const TAP_DELAY := 0.5

@onready var gun_panel: GunPanel = $GunPanel
@onready var health_bar: ProgressBar = $Health
@onready var status: Label = $Status
@onready var panel: Control = $Center
@onready var title: Label = $Center/Panel/Box/Title
@onready var choices: HBoxContainer = $Center/Panel/Box/Choices
@onready var message: Label = $Message
@onready var credit: Label = $Credit
@onready var key_help: Label = $KeyHelp
@onready var turn_phone: Control = $TurnPhone


## Shows a line at the top of the screen. An empty text, or the time running out, hides it.
func show_message(text: String, seconds := 0.0) -> void:
	message.text = text
	message.visible = not text.is_empty()
	if seconds > 0.0:
		get_tree().create_timer(seconds).timeout.connect(func() -> void:
			if message.text == text:
				message.hide())


## Map data must be credited on screen.
func set_credit(text: String) -> void:
	credit.text = text


func set_health(health: float, max_health: float) -> void:
	health_bar.max_value = max_health
	health_bar.value = health


func set_status(wave: int, remaining: int, kills: int) -> void:
	status.text = "Wave %d    Zombies left %d    Kills %d" % [wave, remaining, kills]


func show_upgrades(offers: Array[Dictionary]) -> void:
	_clear_choices()
	title.text = "Wave cleared. Pick an upgrade."
	for i in offers.size():
		_add_button("%s\n%s" % [offers[i].name, offers[i].text], upgrade_chosen.emit.bind(i))
	panel.show()


func hide_upgrades() -> void:
	panel.hide()


func show_game_over(wave: int, kills: int, run_seed: int) -> void:
	_clear_choices()
	title.text = "You died on wave %d with %d kills.\nSeed %d" % [wave, kills, run_seed]
	_add_button("New run", restart_pressed.emit)
	panel.show()


## Godot turns only the first finger into clicks. If a thumb is still resting on
## the screen, a tap from another finger has to press the button itself.
func _input(event: InputEvent) -> void:
	if panel.visible and event is InputEventScreenTouch and event.pressed and event.index != 0:
		for button: Button in choices.get_children():
			if not button.disabled and button.get_global_rect().has_point(event.position):
				button.pressed.emit()
				return


func _add_button(text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(200, 90)
	# Space also shoots, so it must not press a focused button.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	# Ignore taps for a moment, because the player was just mashing the screen.
	button.disabled = true
	get_tree().create_timer(TAP_DELAY).timeout.connect(button.set_disabled.bind(false))
	choices.add_child(button)


func _clear_choices() -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
