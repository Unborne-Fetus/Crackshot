extends CharacterBody3D

var active := true
var health := 100.0

func _ready() -> void:
	add_to_group(&"player")

func take_damage(amount: float) -> void:
	health -= amount
