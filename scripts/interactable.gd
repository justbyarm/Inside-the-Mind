class_name Interactable
extends Node3D
## Объект, с которым можно взаимодействовать клавишей E.

signal interacted

@export var prompt := "Взаимодействовать"
@export var radius := 2.6
var enabled := true


func _ready() -> void:
	add_to_group("interactables")


func is_available() -> bool:
	return enabled and is_visible_in_tree()


func interact() -> void:
	interacted.emit()
