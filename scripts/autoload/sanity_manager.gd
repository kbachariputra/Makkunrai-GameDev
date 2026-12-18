extends Node

signal sanity_changed (value: float, max_value: float)
signal sanity_depleted

const MAX_SANITY := 100.0

var sanity := MAX_SANITY

func reduce(amount: float) -> void:
	set_sanity(sanity - amount)

func restore(amount: float) -> void:
	set_sanity(sanity + amount)

func reset() -> void:
	set_sanity(MAX_SANITY)

func set_sanity(value: float) -> void:
	var old := sanity
	sanity = clampf(value, 0.0, MAX_SANITY)
	if sanity == old:
		return
	sanity_changed.emit(sanity, MAX_SANITY)
	if sanity == 0.0:
		sanity_depleted.emit()

func get_state() -> float:
	return sanity

func load_state(value: float) -> void:
	# Dibatasi minimal 1.0 agar load save manual tidak langsung memicu Game Over
	sanity = clampf(value, 1.0, MAX_SANITY)
	sanity_changed.emit(sanity, MAX_SANITY)
