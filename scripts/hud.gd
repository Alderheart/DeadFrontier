class_name Hud
extends CanvasLayer

signal upgrade_chosen(index: int)

@onready var health_bar: ProgressBar = $Health
@onready var status: Label = $Status
@onready var panel: Control = $Center
@onready var title: Label = $Center/Panel/Box/Title
@onready var choices: HBoxContainer = $Center/Panel/Box/Choices


func set_health(health: float, max_health: float) -> void:
	health_bar.max_value = max_health
	health_bar.value = health


func set_status(wave: int, remaining: int, kills: int) -> void:
	status.text = "Wave %d    Zombies left %d    Kills %d" % [wave, remaining, kills]


func show_upgrades(offers: Array[Dictionary]) -> void:
	_clear_choices()
	title.text = "Wave cleared. Pick an upgrade."
	for i in offers.size():
		var button := Button.new()
		button.text = "%s\n%s" % [offers[i].name, offers[i].text]
		button.custom_minimum_size = Vector2(200, 90)
		# Space also shoots, so it must not press a focused button.
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(func() -> void: upgrade_chosen.emit(i))
		choices.add_child(button)
	panel.show()


func hide_upgrades() -> void:
	panel.hide()


func show_game_over(wave: int, kills: int, run_seed: int) -> void:
	_clear_choices()
	title.text = "You died on wave %d with %d kills.\nPress R to start a new run.\nSeed %d" % [wave, kills, run_seed]
	panel.show()


func _clear_choices() -> void:
	for child in choices.get_children():
		child.queue_free()
