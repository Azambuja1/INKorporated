class_name HUD
extends CanvasLayer

@onready var ammo_label: Label = $MarginContainer/AmmoLabel

func _ready() -> void:
	add_to_group("HUD")

func atualizar_municao(atual: int, maxima: int) -> void:
	ammo_label.text = "%d / %d" % [atual, maxima]
