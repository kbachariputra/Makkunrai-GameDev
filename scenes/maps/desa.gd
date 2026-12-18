extends Node2D

const CUTSCENE_WARGA_KEY := "cutscene:desa_kerumunan_warga"
const CUTSCENE_PADATI_KEY := "cutscene:desa_temui_padati"
const OBJ_TEMUI_PADATI := "temui_padati"

@onready var sang_ibu: CharacterBody2D = $WorldObject/sang_ibu
@onready var ambo_salle: CharacterBody2D = $WorldObject/AmboSalle
@onready var padati: StaticBody2D = $WorldObject/padati
@onready var warga_1: CharacterBody2D = $WorldObject/IbuIbu2
@onready var warga_2: CharacterBody2D = $WorldObject/IbuIbu
@onready var anak_warga: CharacterBody2D = $WorldObject/AnakAnak

@onready var ibu_start_spot: Marker2D = $CutsceneMarkers/IbuStartSpot
@onready var ambo_spot: Marker2D = $CutsceneMarkers/AmboSpot
@onready var warga_1_spot: Marker2D = $CutsceneMarkers/Warga1Spot
@onready var warga_2_spot: Marker2D = $CutsceneMarkers/Warga2Spot
@onready var warga_exit_1: Marker2D = $CutsceneMarkers/WargaExit1
@onready var warga_exit_2: Marker2D = $CutsceneMarkers/WargaExit2
@onready var padati_meet_spot: Marker2D = $CutsceneMarkers/PadatiMeetSpot
@onready var padati_trigger: Area2D = $CutsceneMarkers/PadatiTrigger
const CUTSCENE_BRIDGE_KEY := "cutscene:desa_padati_ke_jembatan"

@onready var padati_bridge_spot: Marker2D = $CutsceneMarkers/PadatiBridgeSpot

func _ready() -> void:
	if padati_trigger != null:
		padati_trigger.body_entered.connect(_on_padati_trigger_body_entered)

	if padati != null and padati.has_signal("submission_completed"):
		padati.submission_completed.connect(_on_padati_submission_completed)

	# Prioritaskan posisi jembatan jika Cutscene 2b sudah selesai
	if padati != null:
		if WorldState.has_value(CUTSCENE_BRIDGE_KEY):
			if padati_bridge_spot != null:
				padati.global_position = padati_bridge_spot.global_position
				CutsceneManager.face(padati, Vector2.LEFT)
			if padati.has_method("set_custom_dialogue"):
				padati.set_custom_dialogue(_get_bridge_waiting_lines())
		elif WorldState.has_value(CUTSCENE_PADATI_KEY) and padati_meet_spot != null:
			padati.global_position = padati_meet_spot.global_position

	if not WorldState.has_value(CUTSCENE_WARGA_KEY):
		_start_cutscene_kerumunan_warga()


func _start_cutscene_kerumunan_warga() -> void:
	# Tunggu satu frame agar posisi dari MapRouter/SaveManager/CheckpointManager selesai terpasang
	await get_tree().process_frame
	while ScreenFader.is_changing:
		await get_tree().process_frame

	if WorldState.has_value(CUTSCENE_WARGA_KEY) or CutsceneManager.is_playing:
		return

	var token := CutsceneManager.begin_cutscene(CUTSCENE_WARGA_KEY)

	# 1. Sang Ibu melangkah keluar rumah lalu berteriak meminta tolong
	var ibu_target := ibu_start_spot.global_position
	await CutsceneManager.move_to(sang_ibu, ibu_target, 190.0, Vector2.DOWN)
	if not CutsceneManager.is_token_active(token):
		return

	CutsceneManager.shake_camera(5.0, 0.3)
	var teriak_lines: Array[Dictionary] = [
		{
			"speaker": "Sang Ibu",
			"text": "Tolong! Warga, tolong saya! Bayi saya hilang! Ada yang mencuri anak saya tadi malam!",
		},
	]
	await CutsceneManager.play_dialogue(teriak_lines)
	if not CutsceneManager.is_token_active(token):
		return

	# 2. Warga dan Ambo' Salle bergegas datang mengepung Sang Ibu
	var anak_target := warga_2_spot.global_position + Vector2(-46.0, 20.0)
	var gather_tasks: Array[Dictionary] = [
		{
			"actor": warga_1,
			"target": warga_1_spot.global_position,
			"speed": 260.0,
			"face_at_end": ibu_target - warga_1_spot.global_position,
		},
		{
			"actor": warga_2,
			"target": warga_2_spot.global_position,
			"speed": 240.0,
			"face_at_end": ibu_target - warga_2_spot.global_position,
		},
		{
			"actor": anak_warga,
			"target": anak_target,
			"speed": 220.0,
			"face_at_end": ibu_target - anak_target,
		},
		{
			"actor": ambo_salle,
			"target": ambo_spot.global_position,
			"speed": 295.0,
			"face_at_end": ibu_target - ambo_spot.global_position,
		},
	]
	await CutsceneManager.move_many(gather_tasks)
	if not CutsceneManager.is_token_active(token):
		return

	# 3. Dialog dengan Warga
	CutsceneManager.face(sang_ibu, warga_1_spot.global_position - ibu_target)
	var warga_lines: Array[Dictionary] = [
		{
			"speaker": "Warga 1",
			"text": "Ada apa ini, Indo'?! Pagi-pagi begini sudah berteriak meminta tolong di tengah jalan!",
		},
		{
			"speaker": "Sang Ibu",
			"text": "Bayi saya hilang dari ayunan tadi malam! Saat saya keluar kamar, jendela ruang tamu saya sudah terbuka lebar dan ada bekas cakaran seperti cakaran anjing di kayunya! Tolong bantu saya kumpulkan warga untuk mencarinya!",
		},
		{
			"speaker": "Warga 2",
			"text": "Cakaran anjing di jendela...? Tapi semalam badai turun deras sekali, tidak ada satu pun warga yang berani keluar rumah. Anjing kampung pun mana mungkin bisa memanjat sampai ke jendela rumah panggung setinggi itu...",
		},
		{
			"speaker": "Warga 1",
			"text": "Jangan-jangan... ini bukan ulah manusia atau hewan biasa. Saya tidak berani ikut mencari kalau sudah menyangkut hal gaib di malam pekat seperti semalam.",
		},
		{
			"speaker": "Sang Ibu",
			"text": "Kumohon, jangan tinggalkan saya! Dia baru saja lahir kemarin malam, dia masih sangat lemah!",
		},
	]
	await CutsceneManager.play_dialogue(warga_lines)
	if not CutsceneManager.is_token_active(token):
		return

	# 4. Ambo' Salle menenangkan dan mengarahkan Sang Ibu ke Padati
	CutsceneManager.face(sang_ibu, ambo_spot.global_position - ibu_target)
	var ambo_lines: Array[Dictionary] = [
		{
			"speaker": "Ambo' Salle",
			"text": "Tenangkan dirimu dulu, Indo'. Warga di sini tidak akan berani menyusuri jejak sesuatu yang datang di malam badai seperti itu. Kalau hilang tanpa jejak di malam pekat... bukan urusan manusia lagi penjelasannya.",
		},
		{
			"speaker": "Sang Ibu",
			"text": "Lalu aku harus bagaimana, Ambo'?! Siapa yang bisa menolongku menemukan anakku?",
		},
		{
			"speaker": "Ambo' Salle",
			"text": "Pergilah ke hulu mata air. Temui Padati, Juru Kunci penjaga mata air Tilanga. Minta petunjuk pada Bale Masapi. Hanya sang penjaga mata air yang tahu apa saja yang melintas di tanah ini saat malam tiba.",
		},
	]
	await CutsceneManager.play_dialogue(ambo_lines)
	if not CutsceneManager.is_token_active(token):
		return

	# 5. Warga & Ambo' Salle membubarkan diri kembali ke arah kiri desa
	var disperse_tasks: Array[Dictionary] = [
		{
			"actor": warga_1,
			"target": warga_exit_1.global_position,
			"speed": 175.0,
			"face_at_end": Vector2.RIGHT,
		},
		{
			"actor": warga_2,
			"target": warga_exit_2.global_position,
			"speed": 165.0,
			"face_at_end": Vector2.RIGHT,
		},
		{
			"actor": anak_warga,
			"target": warga_exit_2.global_position + Vector2(-46.0, 20.0),
			"speed": 160.0,
			"face_at_end": Vector2.RIGHT,
		},
		{
			"actor": ambo_salle,
			"target": warga_exit_1.global_position + Vector2(-52.0, 16.0),
			"speed": 150.0,
			"face_at_end": Vector2.RIGHT,
		},
	]
	await CutsceneManager.move_many(disperse_tasks)
	if not CutsceneManager.is_token_active(token):
		return

	WorldState.set_value(CUTSCENE_WARGA_KEY, true)
	ObjectiveManager.start_objective(OBJ_TEMUI_PADATI)
	CutsceneManager.end_cutscene(token)


func _on_padati_trigger_body_entered(body: Node2D) -> void:
	if not body.is_in_group("player"):
		return
	if WorldState.has_value(CUTSCENE_PADATI_KEY) or CutsceneManager.is_playing:
		return
	if not WorldState.has_value(CUTSCENE_WARGA_KEY):
		return

	_play_cutscene_pertemuan_padati()


func _play_cutscene_pertemuan_padati() -> void:
	var token := CutsceneManager.begin_cutscene(CUTSCENE_PADATI_KEY)

	var meet_pos := padati_meet_spot.global_position
	var cam_focus := sang_ibu.global_position.lerp(meet_pos, 0.5)

	CutsceneManager.face(sang_ibu, meet_pos - sang_ibu.global_position)
	await CutsceneManager.pan_camera(cam_focus, 0.6)
	if not CutsceneManager.is_token_active(token):
		return

	await CutsceneManager.move_to(
		padati,
		meet_pos,
		140.0,
		sang_ibu.global_position - meet_pos
	)
	if not CutsceneManager.is_token_active(token):
		return

	CutsceneManager.face(sang_ibu, padati.global_position - sang_ibu.global_position)

	var padati_lines: Array[Dictionary] = []
	if "dialogue_lines_before" in padati and not padati.dialogue_lines_before.is_empty():
		padati_lines = padati.dialogue_lines_before
	else:
		padati_lines = [
			{
				"speaker": "Padati",
				"text": "Matamu membawa duka yang teramat pekat, nak. Aku sudah mencium bau darah persalinan yang terputus sebelum kau menaiki tangga rumahku.",
			},
			{
				"speaker": "Sang Ibu",
				"text": "Puang, tolong saya. Warga bilang hanya Masapi di mata air yang bisa menolong saya menemukan anak saya.",
			},
			{
				"speaker": "Padati",
				"text": "Bale Masapi adalah penjaga yang adil, tetapi mereka tidak menerima tangan yang kosong. Jika ingin Masapi Bonga menampakkan diri dan mendengar pintamu, kita harus menyiapkan persembahan maccera.",
			},
			{
				"speaker": "Padati",
				"text": "Masuklah kembali ke desa, bawakan aku tiga barang: seutas tali rafia penanda janji, sebutir telur ayam mentah yang utuh, dan potongan daging ayam segar. Cepatlah, sebelum matahari tenggelam.",
			},
		]

	await CutsceneManager.play_dialogue(padati_lines)
	if not CutsceneManager.is_token_active(token):
		return

	await CutsceneManager.reset_camera(0.5)
	if not CutsceneManager.is_token_active(token):
		return

	WorldState.set_value(CUTSCENE_PADATI_KEY, true)
	if ObjectiveManager.is_active(OBJ_TEMUI_PADATI):
		ObjectiveManager.add_progress(OBJ_TEMUI_PADATI)
	
	if padati != null and padati.has_method("set_custom_dialogue"):
		padati.set_custom_dialogue(_get_bridge_waiting_lines())
	
	CutsceneManager.end_cutscene(token)

func _on_padati_submission_completed() -> void:
	if WorldState.has_value(CUTSCENE_BRIDGE_KEY) or CutsceneManager.is_playing:
		return
	_play_cutscene_padati_ke_jembatan()


func _play_cutscene_padati_ke_jembatan() -> void:
	# Tunggu satu frame agar InventoryUi selesai menutup dengan bersih
	await get_tree().process_frame
	if WorldState.has_value(CUTSCENE_BRIDGE_KEY) or CutsceneManager.is_playing:
		return

	var token := CutsceneManager.begin_cutscene(CUTSCENE_BRIDGE_KEY)

	if "prompt_label" in padati and padati.prompt_label != null:
		padati.prompt_label.visible = false

	var after_lines: Array[Dictionary] = []
	if "dialogue_lines_after" in padati and not padati.dialogue_lines_after.is_empty():
		after_lines = padati.dialogue_lines_after
	else:
		after_lines = [
			{
				"speaker": "Padati",
				"text": "Bagus, semuanya masih segar dan utuh. Simpan kembali ketiga benda ini di dalam tasmu, nak. Dalam adat Tilanga, akulah yang akan merapal mantra pemanggil, tetapi pemohon hajat sendirilah yang wajib mengikat janji dan menyuapi Bale Masapi secara langsung dengan tangannya.",
			},
			{
				"speaker": "Sang Ibu",
				"text": "Saya mengerti, Puang. Ke mana kita harus pergi sekarang?",
			},
			{
				"speaker": "Padati",
				"text": "Aku akan berjalan lebih dulu dan menunggumu di jembatan kayu dekat rumahku ini. Susul aku ke sana, kita akan menyeberang masuk ke dalam hutan menuju Mata Air Tilanga.",
			},
		]

	CutsceneManager.face(sang_ibu, padati.global_position - sang_ibu.global_position)
	CutsceneManager.face(padati, sang_ibu.global_position - padati.global_position)
	await CutsceneManager.play_dialogue(after_lines)
	if not CutsceneManager.is_token_active(token):
		return

	if padati_bridge_spot != null:
		var bridge_pos := padati_bridge_spot.global_position
		var cam_focus := sang_ibu.global_position.lerp(bridge_pos, 0.45)
		await CutsceneManager.pan_camera(cam_focus, 0.5)
		if not CutsceneManager.is_token_active(token):
			return

		await CutsceneManager.move_to(padati, bridge_pos, 150.0, Vector2.LEFT)
		if not CutsceneManager.is_token_active(token):
			return

		await CutsceneManager.wait(0.25)
		if not CutsceneManager.is_token_active(token):
			return

		await CutsceneManager.reset_camera(0.5)
		if not CutsceneManager.is_token_active(token):
			return

	WorldState.set_value(CUTSCENE_BRIDGE_KEY, true)
	CutsceneManager.end_cutscene(token) 

func _get_bridge_waiting_lines() -> Array[Dictionary]:
	return [
		{
			"speaker": "Padati",
			"text": "Jangan terlalu lama, nak. Matahari semakin turun. Seberangi jembatan di sebelahku ini menuju Mata Air Tilanga, aku akan menunggumu di sana.",
		},
	]
