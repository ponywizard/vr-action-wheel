extends "res://world/inventory/briefcase_inventory.gd"

func _gesture(sample: Dictionary, delta: float):
	if _desktop:
		super(sample, delta)

func _quick_gesture(sample: Dictionary, delta: float) -> void:
	if _desktop:
		super(sample, delta)
