extends StaticBody2D

@export var shop_data: ShopData

@onready var interaction_prompt = $InteractionPrompt
@onready var interaction_area = $"[rumah]interaction_area"

@onready var shop_ui = get_node("../ShopUI")

var player_nearby: bool = false
var shop_stock: Array[bool] = []

func _ready() -> void:
	interaction_prompt.hide()

	if shop_data != null:
		for i in range(shop_data.shop_items.size()):
			shop_stock.append(false)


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
	if shop_data == null:
		return

	shop_ui.open_shop(shop_data, shop_stock)
