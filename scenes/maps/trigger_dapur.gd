extends Area2D

var activated := false

func _on_body_entered(body: Node2D) -> void:
	if not ObjectiveManager.is_active("periksa_setiap_ruangan_rumah"):
		return
	
	if activated == true:
		return
	
	if body.is_in_group("player"):
		
		#TODO: tambahin dialog
		ObjectiveManager.add_progress("periksa_setiap_ruangan_rumah")
		activated = true
