
extends StaticBody2D

@onready var interaction_prompt = $InteractionPrompt
@onready var interaction_area = $rumahinteraction_area

@onready var shop_ui = get_node("../ShopUI")

var player_nearby: bool = false


func _ready() -> void:
	# Sembunyikan prompt saat game dimulai
	interaction_prompt.hide()

	# Pastikan Area2D aktif
	#interaction_area.monitoring = true


func _process(_delta: float) -> void:
	if player_nearby and not shop_ui.visible:
		if Input.is_action_just_pressed("interact"):
			interact_with_house()


func _on_rumahinteraction_area_body_entered(body: Node2D) -> void:
	print("Objek memasuki area: ", body.name)

	if body.name == "sang_ibu":
		player_nearby = true
		interaction_prompt.show()
		print("Sang Ibu terdeteksi! Prompt ditampilkan.")


func _on_rumahinteraction_area_body_exited(body: Node2D) -> void:
	print("Objek keluar dari area: ", body.name)

	if body.name == "sang_ibu":
		player_nearby = false
		interaction_prompt.hide()
		print("Sang Ibu keluar. Prompt disembunyikan.")


func interact_with_house() -> void:
	shop_ui.open_shop()
