extends Node

var counter := 0
var hold_locks: bool = false

func lock() -> void:
	counter += 1
	hold_locks = true

func unlock() -> void:
	counter = maxi(counter - 1, 0)
	if counter == 0:
		hold_locks = false

func is_locked() -> bool:
	return counter > 0

func reset() -> void:
	counter = 0
	hold_locks = false

func _exit_tree() -> void:
	if hold_locks:
		reset()
