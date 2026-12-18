extends Node2D

const CUTSCENE_ARRIVAL_KEY := "cutscene:tilanga_kedatangan"
const CUTSCENE_MANTRA_KEY := "cutscene:tilanga_mantra"
const CUTSCENE_MASAPI_KEY := "cutscene:tilanga_masapi_muncul"
const CUTSCENE_BOMBO_KEY := "cutscene:tilanga_bombo_jumpscare"

@export var rope_objective_id: String = "ikatkan_tali_janji"
## False = Padati memberi dialog pengingat. True = interaksi dikunci sebelum tali diikat.
@export var block_interact_before_rope: bool = false

@export_group("Masapi Cutscene")
@export var masapi_anim_name: StringName = &"idle"
@export var masapi_fade_in_duration: float = 0.8
@export var masapi_fade_out_duration: float = 0.8
@export var masapi_keep_visible_after: bool = false

@export_group("Masapi Cutscene Audio")
@export var sfx_masapi_emerge: AudioStream
@export var masapi_emerge_sfx_count: int = 3
@export var masapi_emerge_sfx_interval: float = 0.45
@export var sfx_masapi_speak: AudioStream
@export var sfx_masapi_submerge: AudioStream
@export var masapi_sfx_volume_db: float = 0.0
@export var masapi_speak_volume_db: float = 1.0

@export_group("Cutscene 6 - Malam & Bombo")
## False = dipicu lewat BomboTrigger. True = langsung terpicu setelah Cutscene 5.
@export var trigger_bombo_after_masapi: bool = false
@export var bombo_idle_anim: StringName = &"idle"
@export var bombo_flip_h: bool = false
@export var night_modulate_color: Color = Color(0.50, 0.54, 0.72, 1.0)
@export var night_fog_color: Color = Color(0.14, 0.19, 0.30, 0.18)
@export var night_transition_duration: float = 1.8
@export var jumpscare_start_scale: Vector2 = Vector2(2.0, 2.0)
@export var jumpscare_end_scale: Vector2 = Vector2(9.0, 9.0)
@export var jumpscare_duration: float = 2.0
@export var stage_end_text: String = ""
@export_file("*.tscn") var next_scene_path: String = ""
@export var back_button_text: String = "Kembali"
@export var back_button_delay: float = 1.2
## Scene tujuan tombol Back (misalnya scene main_menu). Jika kosong, memakai next_scene_path.
@export_file("*.tscn") var back_scene_path: String = ""
## True = setelah jumpscare, layar kembali ke map dengan map_exit aktif (lanjut menuju Desa).
## False = berhenti di layar hitam + BackButton (jika back_scene_path / next_scene_path diisi).
@export var resume_to_exit_after_bombo: bool = false
## Opsional (hanya untuk mode BackButton jika target langsung ke desa.tscn tanpa lewat map_exit).
@export var return_to_desa_objective_id: String = ""

@export_group("Cutscene 6 - Audio Bombo")
@export var sfx_ibu_shiver: AudioStream
@export var shiver_volume_db: float = 20.0
@export var shiver_walk_speed: float = 75.0
@export var sfx_bombo_giggle: AudioStream
@export var bombo_giggle_volume_db: float = 0.0
@export var sfx_bombo_jumpscare: AudioStream
@export var bombo_sfx_volume_db: float = 2.0

@onready var sang_ibu: CharacterBody2D = $WorldObject/sang_ibu
@onready var padati_npc: StaticBody2D = $WorldObject/Npc
@onready var ritual_tree: Node2D = $WorldObject/RitualTree
@onready var ibu_arrival_spot: Marker2D = $CutsceneMarkers/IbuArrivalSpot
@onready var ritual_ibu_spot: Marker2D = $CutsceneMarkers/RitualIbuSpot
@onready var pond_focus_spot: Marker2D = $CutsceneMarkers/PondFocusSpot

@onready var masapi_sprite: AnimatedSprite2D = get_node_or_null("WorldObject/MasapiBonga") as AnimatedSprite2D
@onready var map_exit: Node = get_node_or_null("map_exit")
@onready var map_music: Node = get_node_or_null("MapMusic")
@onready var night_modulate: CanvasModulate = get_node_or_null("NightModulate") as CanvasModulate
@onready var night_fog_rect: ColorRect = get_node_or_null("NightFogRect") as ColorRect
@onready var bombo_world_sprite: AnimatedSprite2D = get_node_or_null("WorldObject/Bombo") as AnimatedSprite2D
@onready var bombo_spawn_spot: Marker2D = get_node_or_null("CutsceneMarkers/BomboSpawnSpot") as Marker2D
@onready var ibu_shiver_spot: Marker2D = get_node_or_null("CutsceneMarkers/IbuShiverSpot") as Marker2D
@onready var bombo_trigger: Area2D = get_node_or_null("BomboTrigger") as Area2D
@onready var jumpscare_layer: CanvasLayer = get_node_or_null("JumpscareLayer") as CanvasLayer
@onready var blackout_rect: ColorRect = get_node_or_null("JumpscareLayer/BlackoutRect") as ColorRect
@onready var flash_rect: ColorRect = get_node_or_null("JumpscareLayer/FlashRect") as ColorRect
@onready var bombo_jumpscare: AnimatedSprite2D = get_node_or_null("JumpscareLayer/BomboJumpscare") as AnimatedSprite2D
@onready var stage_end_label: Label = get_node_or_null("JumpscareLayer/StageEndLabel") as Label
@onready var back_button: Button = get_node_or_null("JumpscareLayer/BackButton") as Button

var _bombo_cutscene_token: int = -1
var _leaving_scene: bool = false
var _shiver_player: AudioStreamPlayer = null


func _ready() -> void:
	if padati_npc != null:
		if padati_npc.has_signal("minigame_dialogue_requested"):
			padati_npc.minigame_dialogue_requested.connect(_on_padati_ritual_requested)
		if padati_npc.has_signal("minigame_completed"):
			padati_npc.minigame_completed.connect(_on_padati_minigame_completed)

	if not ObjectiveManager.objective_started.is_connected(_on_objective_changed):
		ObjectiveManager.objective_started.connect(_on_objective_changed)
	if not ObjectiveManager.objective_completed.is_connected(_on_objective_changed):
		ObjectiveManager.objective_completed.connect(_on_objective_changed)
	if not ObjectiveManager.objectives_loaded.is_connected(_refresh_padati_interact_state):
		ObjectiveManager.objectives_loaded.connect(_refresh_padati_interact_state)
	_refresh_padati_interact_state()

	if masapi_sprite != null:
		_reset_masapi()
		if WorldState.has_value(CUTSCENE_MASAPI_KEY) and masapi_keep_visible_after:
			var anim: StringName = _resolve_sprite_anim(masapi_sprite, masapi_anim_name)
			if anim != &"":
				masapi_sprite.modulate.a = 1.0
				masapi_sprite.visible = true
				masapi_sprite.play(anim)

	if bombo_world_sprite != null:
		bombo_world_sprite.visible = false
	if jumpscare_layer != null:
		jumpscare_layer.visible = false
	if back_button != null:
		back_button.visible = false
		back_button.disabled = true
		back_button.modulate.a = 0.0
		if not back_button.pressed.is_connected(_on_back_button_pressed):
			back_button.pressed.connect(_on_back_button_pressed)
	if night_fog_rect != null:
		night_fog_rect.color = Color(night_fog_color.r, night_fog_color.g, night_fog_color.b, 0.0)
	if bombo_trigger != null and not bombo_trigger.body_entered.is_connected(_on_bombo_trigger_body_entered):
		bombo_trigger.body_entered.connect(_on_bombo_trigger_body_entered)

	if not WorldState.has_value(CUTSCENE_ARRIVAL_KEY):
		_start_cutscene_kedatangan()
	elif _should_resume_masapi_cutscene():
		_resume_masapi_cutscene()


func _exit_tree() -> void:
	if ObjectiveManager.objective_started.is_connected(_on_objective_changed):
		ObjectiveManager.objective_started.disconnect(_on_objective_changed)
	if ObjectiveManager.objective_completed.is_connected(_on_objective_changed):
		ObjectiveManager.objective_completed.disconnect(_on_objective_changed)
	if ObjectiveManager.objectives_loaded.is_connected(_refresh_padati_interact_state):
		ObjectiveManager.objectives_loaded.disconnect(_refresh_padati_interact_state)
	_stop_shiver_audio()
	_bombo_cutscene_token = -1


# =========================================================
# Gerbang Objektif Pohon Ritual
# =========================================================
func _on_objective_changed(_objective: ObjectiveData) -> void:
	_refresh_padati_interact_state()


func _is_rope_tied() -> bool:
	if rope_objective_id != "":
		return ObjectiveManager.is_completed(rope_objective_id)
	if padati_npc != null and "objective_id" in padati_npc:
		var padati_obj_id: String = str(padati_npc.get("objective_id"))
		if padati_obj_id != "":
			return ObjectiveManager.is_active(padati_obj_id) or ObjectiveManager.is_completed(padati_obj_id)
	return true


func _refresh_padati_interact_state() -> void:
	if padati_npc == null or not padati_npc.has_method("set_interact_enabled"):
		return
	var allow: bool = _is_rope_tied() if (block_interact_before_rope and not WorldState.has_value(CUTSCENE_MANTRA_KEY)) else true
	padati_npc.set_interact_enabled(allow)


# =========================================================
# CUTSCENE 3: Kedatangan di Mata Air Tilanga
# =========================================================
func _start_cutscene_kedatangan() -> void:
	await get_tree().process_frame
	while ScreenFader.is_changing:
		await get_tree().process_frame
	if WorldState.has_value(CUTSCENE_ARRIVAL_KEY) or CutsceneManager.is_playing:
		return

	var token: int = CutsceneManager.begin_cutscene(CUTSCENE_ARRIVAL_KEY)
	var arrival_pos: Vector2 = ibu_arrival_spot.global_position
	await CutsceneManager.move_to(sang_ibu, arrival_pos, 175.0, padati_npc.global_position - arrival_pos)
	if not CutsceneManager.is_token_active(token):
		return

	CutsceneManager.face(padati_npc, sang_ibu.global_position - padati_npc.global_position)
	await CutsceneManager.pan_camera(sang_ibu.global_position.lerp(padati_npc.global_position, 0.45), 0.55)
	if not CutsceneManager.is_token_active(token):
		return

	var fallback: Dictionary = _line("Padati", "Sebelum aku membakar kemenyan dan melantunkan mantra pemanggilan, ikatkan terlebih dahulu tali rafia yang kau bawa pada dahan pohon besar di dekat tepi kolam itu. Ikatlah sambil menyematkan niat sucimu di dalam hati.")
	var lines: Array[Dictionary] = [
		_line("Sang Ibu", "Ini... Mata Air Tilanga? Airnya begitu tenang, tapi terasa dingin sekali."),
		_get_padati_line(0, fallback),
	]
	await CutsceneManager.play_dialogue(lines)
	if not CutsceneManager.is_token_active(token):
		return

	if ritual_tree != null:
		await CutsceneManager.pan_camera(ritual_tree.global_position, 0.65)
		if not CutsceneManager.is_token_active(token):
			return
		await CutsceneManager.wait(0.6)
		if not CutsceneManager.is_token_active(token):
			return

	await CutsceneManager.reset_camera(0.55)
	if not CutsceneManager.is_token_active(token):
		return
	WorldState.set_value(CUTSCENE_ARRIVAL_KEY, true)
	CutsceneManager.end_cutscene(token)


# =========================================================
# CUTSCENE 4: Cek Tali -> Mantra Padati -> Skill Check
# =========================================================
func _on_padati_ritual_requested() -> void:
	if CutsceneManager.is_playing:
		return
	if not WorldState.has_value(CUTSCENE_MANTRA_KEY) and not _is_rope_tied():
		if not block_interact_before_rope:
			_play_padati_rope_reminder()
		return
	if WorldState.has_value(CUTSCENE_MANTRA_KEY):
		if padati_npc.has_method("start_minigame_from_cutscene"):
			padati_npc.start_minigame_from_cutscene()
		return
	_play_cutscene_mantra()


func _play_padati_rope_reminder() -> void:
	var token: int = CutsceneManager.begin_cutscene("tilanga_belum_ikat_tali")
	CutsceneManager.face(sang_ibu, padati_npc.global_position - sang_ibu.global_position)
	CutsceneManager.face(padati_npc, sang_ibu.global_position - padati_npc.global_position)
	var lines: Array[Dictionary] = [
		_line("Padati", "Ikatkan terlebih dahulu tali rafia yang kau bawa pada dahan pohon besar di dekat tepi kolam itu. Setelah niatmu terikat, barulah kembalilah padaku."),
	]
	await CutsceneManager.play_dialogue(lines)
	if not CutsceneManager.is_token_active(token):
		return
	if padati_npc != null and "player_in_range" in padati_npc:
		_set_padati_prompt(padati_npc.player_in_range)
	CutsceneManager.end_cutscene(token)


func _play_cutscene_mantra() -> void:
	var token: int = CutsceneManager.begin_cutscene(CUTSCENE_MANTRA_KEY)
	_set_padati_prompt(false)

	var ritual_pos: Vector2 = ritual_ibu_spot.global_position
	var pond_pos: Vector2 = pond_focus_spot.global_position
	await CutsceneManager.move_to(sang_ibu, ritual_pos, 150.0, pond_pos - ritual_pos)
	if not CutsceneManager.is_token_active(token):
		return

	CutsceneManager.face(padati_npc, pond_pos - padati_npc.global_position)
	await CutsceneManager.pan_camera(pond_pos.lerp(padati_npc.global_position, 0.45), 0.6)
	if not CutsceneManager.is_token_active(token):
		return

	var fallback: Dictionary = _line("Padati", "Eee... Masapi Bonga, to ma'pa'puanan ri Tilanga. Sun mako dio mai liku pesambanganmu. Rinding pala'ki' uai malotong, ammu mai sarakki lino...")
	var lines: Array[Dictionary] = [_get_padati_line(1, fallback)]
	await CutsceneManager.play_dialogue(lines)
	if not CutsceneManager.is_token_active(token):
		return

	CutsceneManager.shake_camera(4.0, 0.45)
	await CutsceneManager.wait(0.45)
	if not CutsceneManager.is_token_active(token):
		return
	await CutsceneManager.reset_camera(0.45)
	if not CutsceneManager.is_token_active(token):
		return

	WorldState.set_value(CUTSCENE_MANTRA_KEY, true)
	CutsceneManager.end_cutscene(token)
	if padati_npc.has_method("start_minigame_from_cutscene"):
		padati_npc.start_minigame_from_cutscene()


# =========================================================
# CUTSCENE 5: Kemunculan & Petunjuk Masapi Bonga
# =========================================================
func _on_padati_minigame_completed(success: bool) -> void:
	if success and not WorldState.has_value(CUTSCENE_MASAPI_KEY) and not CutsceneManager.is_playing:
		_play_cutscene_masapi_muncul()


func _play_cutscene_masapi_muncul() -> void:
	var token: int = CutsceneManager.begin_cutscene(CUTSCENE_MASAPI_KEY)
	_set_padati_prompt(false)

	var pond_pos: Vector2 = pond_focus_spot.global_position
	CutsceneManager.face(sang_ibu, pond_pos - sang_ibu.global_position)
	CutsceneManager.face(padati_npc, pond_pos - padati_npc.global_position)
	await CutsceneManager.pan_camera(pond_pos, 0.65)
	if not CutsceneManager.is_token_active(token):
		return

	CutsceneManager.shake_camera(5.0, 0.35)
	await CutsceneManager.wait(0.25)
	if not CutsceneManager.is_token_active(token):
		return

	# 1. Muncul: suara emerge berulang + fade-in
	if masapi_sprite != null:
		masapi_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		masapi_sprite.visible = true
		var anim: StringName = _resolve_sprite_anim(masapi_sprite, masapi_anim_name)
		if anim != &"":
			masapi_sprite.stop()
			masapi_sprite.frame = 0
			masapi_sprite.play(anim)

	var repeat_count: int = maxi(masapi_emerge_sfx_count, 0)
	if sfx_masapi_emerge != null and repeat_count > 0:
		_play_sfx_repeated(sfx_masapi_emerge, masapi_sfx_volume_db, repeat_count, masapi_emerge_sfx_interval, token)

	if masapi_sprite != null:
		await _fade_masapi(1.0, masapi_fade_in_duration, token)
		if not CutsceneManager.is_token_active(token):
			_reset_masapi()
			return

	var fade_elapsed: float = masapi_fade_in_duration if masapi_sprite != null else 0.0
	var total_sfx_span: float = float(maxi(repeat_count - 1, 0)) * maxf(masapi_emerge_sfx_interval, 0.0)
	var wait_after_fade: float = 0.2 if (sfx_masapi_emerge == null or repeat_count == 0) else maxf(0.25, total_sfx_span - fade_elapsed + 0.25)
	await CutsceneManager.wait(wait_after_fade)
	if not CutsceneManager.is_token_active(token):
		_reset_masapi()
		return

	# 2. Dialog Masapi & Padati
	var lines: Array[Dictionary] = [
		_line("Sang Ibu", "Ia... ia muncul! Ia menerima persembahanku!"),
		_line("Masapi Bonga", "...", sfx_masapi_speak, masapi_speak_volume_db),
		_line("Padati", "Lihat riak di permukaan air itu, nak... Bale Masapi telah mendengar pintamu dan menyentuh ikatan janjimu."),
		_line("Padati", "Yang mencuri bayimu bukan anjing biasa. Ia melangkah di antara wujud manusia dan binatang, lalu lari kembali ke arah batas desa ketika fajar hampir tiba."),
		_line("Padati", "Segeralah bersiap untuk kembali sebelum cahaya matahari benar-benar padam. Di waktu magrib seperti ini, penjaga yang lain mulai berkeliaran di jalan pulang..."),
	]
	await CutsceneManager.play_dialogue(lines)
	if not CutsceneManager.is_token_active(token):
		_reset_masapi()
		return

	# 3. Tenggelam: suara submerge + fade-out
	if masapi_sprite != null and masapi_sprite.visible and not masapi_keep_visible_after:
		if sfx_masapi_submerge != null:
			AudioManager.play_sfx(sfx_masapi_submerge, masapi_sfx_volume_db)
		await _fade_masapi(0.0, masapi_fade_out_duration, token)
		_reset_masapi()

	if not CutsceneManager.is_token_active(token):
		return
	await CutsceneManager.reset_camera(0.55)
	if not CutsceneManager.is_token_active(token):
		return

	WorldState.set_value(CUTSCENE_MASAPI_KEY, true)
	CutsceneManager.end_cutscene(token)
	if trigger_bombo_after_masapi and not WorldState.has_value(CUTSCENE_BOMBO_KEY):
		_play_cutscene_bombo()


# =========================================================
# CUTSCENE 6: Kabut Malam, Audio Berhenti & Jumpscare Bombo
# =========================================================
func _on_bombo_trigger_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and WorldState.has_value(CUTSCENE_MASAPI_KEY) and not WorldState.has_value(CUTSCENE_BOMBO_KEY) and not CutsceneManager.is_playing:
		_play_cutscene_bombo()


func _play_cutscene_bombo() -> void:
	var token: int = CutsceneManager.begin_cutscene(CUTSCENE_BOMBO_KEY, self)
	_bombo_cutscene_token = token
	if map_exit != null and "monitoring" in map_exit:
		map_exit.set_deferred("monitoring", false)
	if padati_npc != null and padati_npc.has_method("set_interact_enabled"):
		padati_npc.set_interact_enabled(false)

	_fade_out_map_music(1.2)

	var env_tween: Tween = create_tween().set_parallel(true)
	if night_modulate != null:
		env_tween.tween_property(night_modulate, "color", night_modulate_color, night_transition_duration)
	if night_fog_rect != null:
		env_tween.tween_property(night_fog_rect, "color:a", night_fog_color.a, night_transition_duration)

	var spawn_pos: Vector2 = bombo_spawn_spot.global_position if bombo_spawn_spot != null else (sang_ibu.global_position + Vector2(-180.0, 0.0))
	var walk_target: Vector2 = ibu_shiver_spot.global_position if ibu_shiver_spot != null else sang_ibu.global_position.lerp(spawn_pos, 0.45)

	if sfx_ibu_shiver != null:
		_start_shiver_audio(sfx_ibu_shiver, shiver_volume_db)

	await CutsceneManager.move_to(sang_ibu, walk_target, shiver_walk_speed, spawn_pos - walk_target)
	if not CutsceneManager.is_token_active(token):
		_stop_shiver_audio()
		return

	var intro_lines: Array[Dictionary] = [_line("Sang Ibu", "Kenapa tiba-tiba sepi sekali...? Suara air terjunnya tidak terdengar lagi...")]
	await CutsceneManager.play_dialogue(intro_lines)
	if not CutsceneManager.is_token_active(token):
		_stop_shiver_audio()
		return

	if sfx_bombo_giggle != null:
		AudioManager.play_sfx(sfx_bombo_giggle, bombo_giggle_volume_db)
	await CutsceneManager.wait(0.45)
	if not CutsceneManager.is_token_active(token):
		_stop_shiver_audio()
		return

	CutsceneManager.face(sang_ibu, spawn_pos - sang_ibu.global_position)
	var cam: Camera2D = sang_ibu.get_node_or_null("Camera2D") as Camera2D
	var original_zoom: Vector2 = cam.zoom if cam != null else Vector2.ONE

	if bombo_world_sprite != null:
		bombo_world_sprite.global_position = spawn_pos
		bombo_world_sprite.flip_h = bombo_flip_h
		bombo_world_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
		bombo_world_sprite.visible = true
		var b_anim: StringName = _resolve_sprite_anim(bombo_world_sprite, bombo_idle_anim)
		if b_anim != &"":
			bombo_world_sprite.play(b_anim)
		create_tween().tween_property(bombo_world_sprite, "modulate:a", 1.0, 0.65)
	
	_stop_shiver_audio()
	if has_node("/root/AudioManager"):
		AudioManager.cut_all_for_horror_beat()

	var ending_path: String = _resolve_ending_scene_path()
	var should_resume_exit: bool = resume_to_exit_after_bombo or ending_path == ""
	if not resume_to_exit_after_bombo and ending_path == "":
		push_warning("[Cutscene 6] back_scene_path dan next_scene_path kosong; setelah jumpscare pemain dikembalikan ke jalur exit menuju Desa agar tidak terkunci di layar hitam.")

	await CutsceneManager.wait(0.35)
	if not CutsceneManager.is_token_active(token):
		return

	await _run_bombo_jumpscare(token)
	if not CutsceneManager.is_token_active(token):
		return

	WorldState.set_value(CUTSCENE_BOMBO_KEY, true)

	if should_resume_exit:
		await CutsceneManager.wait(0.8)
		if not CutsceneManager.is_token_active(token):
			return
		_finish_bombo_to_exit(token, cam, original_zoom)
		return

	if stage_end_label != null and stage_end_text != "":
		stage_end_label.text = stage_end_text
		create_tween().tween_property(stage_end_label, "modulate:a", 1.0, 0.9)

	await CutsceneManager.wait(back_button_delay)
	if not CutsceneManager.is_token_active(token):
		return

	if cam != null:
		cam.zoom = original_zoom

	if back_button != null:
		_show_back_button()
		return

	# Fallback tanpa BackButton memakai resolver tujuan yang sama
	_restore_world_exit()
	_bombo_cutscene_token = -1
	CutsceneManager.end_cutscene(token)
	get_tree().change_scene_to_file(ending_path)
	
	await CutsceneManager.pan_camera(spawn_pos, 0.9)
	if not CutsceneManager.is_token_active(token):
		_stop_shiver_audio()
		return

	if cam != null:
		create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(cam, "zoom", original_zoom * 1.18, 0.8)

	var encounter_lines: Array[Dictionary] = [_line("Sang Ibu", "Siapa... yang berdiri di ujung jalan itu?")]
	await CutsceneManager.play_dialogue(encounter_lines)
	if not CutsceneManager.is_token_active(token):
		_stop_shiver_audio()
		return

	_stop_shiver_audio()
	await CutsceneManager.wait(0.35)
	if not CutsceneManager.is_token_active(token):
		return
	
	if _resolve_ending_scene_path() == "":
		push_warning("[Cutscene 6] back_scene_path dan next_scene_path belum diisi; membatalkan blackout agar pemain tidak terkunci.")
		if cam != null:
			cam.zoom = original_zoom
		if map_exit != null and "monitoring" in map_exit:
			map_exit.set_deferred("monitoring", true)
		if padati_npc != null and padati_npc.has_method("set_interact_enabled"):
			padati_npc.set_interact_enabled(true)
		_bombo_cutscene_token = -1
		CutsceneManager.end_cutscene(token)
		return
		
	await _run_bombo_jumpscare(token)
	if not CutsceneManager.is_token_active(token):
		return

	if stage_end_label != null and stage_end_text != "":
		stage_end_label.text = stage_end_text
		create_tween().tween_property(stage_end_label, "modulate:a", 1.0, 0.9)

	WorldState.set_value(CUTSCENE_BOMBO_KEY, true)
	await CutsceneManager.wait(back_button_delay)
	if not CutsceneManager.is_token_active(token):
		return

	if cam != null:
		cam.zoom = original_zoom

	if back_button != null:
		_show_back_button()
		return

	# Fallback otomatis hanya jika node BackButton belum ditambahkan
	var target_path: String = _resolve_ending_scene_path()
	_bombo_cutscene_token = -1
	CutsceneManager.end_cutscene(token)
	if target_path != "":
		get_tree().change_scene_to_file(target_path)
	elif jumpscare_layer != null:
		jumpscare_layer.visible = false


func _run_bombo_jumpscare(token: int) -> void:
	if jumpscare_layer != null:
		jumpscare_layer.visible = true
	if blackout_rect != null:
		blackout_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	if flash_rect != null:
		flash_rect.color = Color(flash_rect.color.r, flash_rect.color.g, flash_rect.color.b, 0.75)
		create_tween().tween_property(flash_rect, "color:a", 0.0, 0.25)

	var center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	if bombo_jumpscare != null:
		if bombo_jumpscare.sprite_frames == null and bombo_world_sprite != null:
			bombo_jumpscare.sprite_frames = bombo_world_sprite.sprite_frames
		bombo_jumpscare.flip_h = bombo_flip_h
		bombo_jumpscare.position = center
		bombo_jumpscare.scale = jumpscare_start_scale
		bombo_jumpscare.modulate = Color(1.0, 1.0, 1.0, 1.0)
		bombo_jumpscare.visible = true
		var j_anim: StringName = _resolve_sprite_anim(bombo_jumpscare, bombo_idle_anim)
		if j_anim != &"":
			bombo_jumpscare.play(j_anim)
		create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT).tween_property(bombo_jumpscare, "scale", jumpscare_end_scale, maxf(jumpscare_duration * 0.45, 0.12))

	if sfx_bombo_jumpscare != null:
		AudioManager.play_sfx(sfx_bombo_jumpscare, bombo_sfx_volume_db)

	CutsceneManager.shake_camera(14.0, jumpscare_duration)
	await _shake_node_2d(bombo_jumpscare, center, 22.0, jumpscare_duration, token)
	if not CutsceneManager.is_token_active(token):
		return

	if bombo_jumpscare != null:
		bombo_jumpscare.visible = false
	if flash_rect != null:
		flash_rect.color.a = 0.0

func _show_back_button() -> void:
	if back_button == null:
		return
	if back_button_text != "":
		back_button.text = back_button_text
	back_button.modulate.a = 0.0
	back_button.visible = true
	back_button.disabled = false
	create_tween().tween_property(back_button, "modulate:a", 1.0, 0.45)


func _resolve_ending_scene_path() -> String:
	return back_scene_path if back_scene_path != "" else next_scene_path


func _restore_world_exit() -> void:
	if map_exit != null and "monitoring" in map_exit:
		map_exit.set_deferred("monitoring", true)
	_refresh_padati_interact_state()


func _finish_bombo_to_exit(token: int, cam: Camera2D, original_zoom: Vector2) -> void:
	if blackout_rect != null:
		blackout_rect.color.a = 0.0
	if flash_rect != null:
		flash_rect.color.a = 0.0
	if jumpscare_layer != null:
		jumpscare_layer.visible = false
	if cam != null:
		cam.zoom = original_zoom
	_restore_world_exit()
	_bombo_cutscene_token = -1
	CutsceneManager.end_cutscene(token)


func _on_back_button_pressed() -> void:
	if _leaving_scene:
		return
	var target_path: String = _resolve_ending_scene_path()
	if target_path == "":
		push_warning("[Cutscene 6] back_scene_path dan next_scene_path belum diisi di Inspector MataAirTilanga!")
		return

	_leaving_scene = true
	if back_button != null:
		back_button.disabled = true

	_restore_world_exit()
	if return_to_desa_objective_id != "" and target_path.get_file() == "desa.tscn" and ObjectiveManager.is_active(return_to_desa_objective_id):
		ObjectiveManager.add_progress(return_to_desa_objective_id)

	var token_to_end: int = _bombo_cutscene_token
	_bombo_cutscene_token = -1
	if token_to_end != -1:
		CutsceneManager.end_cutscene(token_to_end)

	get_tree().change_scene_to_file(target_path)
	
# =========================================================
# Helper Umum, Audio & Animasi
# =========================================================
func _line(speaker: String, text: String, audio: AudioStream = null, volume_db: float = 0.0) -> Dictionary:
	var data: Dictionary = {"speaker": speaker, "text": text}
	if audio != null:
		data["audio"] = audio
		data["audio_volume_db"] = volume_db
	return data


func _get_padati_line(index: int, fallback: Dictionary) -> Dictionary:
	if padati_npc != null and "dialogue_lines_before" in padati_npc and padati_npc.dialogue_lines_before.size() > index:
		var raw: Variant = padati_npc.dialogue_lines_before[index]
		if raw is Dictionary:
			return raw
	return fallback


func _set_padati_prompt(is_visible: bool) -> void:
	if padati_npc != null and "prompt_label" in padati_npc and padati_npc.prompt_label != null:
		padati_npc.prompt_label.visible = is_visible


func _shake_node_2d(target: Node2D, base_pos: Vector2, intensity: float, duration: float, token: int) -> void:
	if target == null or duration <= 0.0:
		await CutsceneManager.wait(maxf(duration, 0.0))
		return
	var elapsed: float = 0.0
	while elapsed < duration and is_instance_valid(target) and CutsceneManager.is_token_active(token):
		await get_tree().process_frame
		if not is_instance_valid(target) or not CutsceneManager.is_token_active(token):
			break
		if get_tree().paused:
			continue
		elapsed += get_process_delta_time()
		target.position = base_pos + Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity))
	if is_instance_valid(target):
		target.position = base_pos


func _fade_out_map_music(duration: float) -> void:
	if has_node("/root/AudioManager"):
		AudioManager.fade_out_music_and_ambience(duration)


func _start_shiver_audio(stream: AudioStream, volume_db: float) -> void:
	_stop_shiver_audio()
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = volume_db
	player.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	player.finished.connect(func() -> void:
		if is_instance_valid(player) and player == _shiver_player:
			player.play()
	)
	_shiver_player = player
	add_child(player)
	player.play()

func _stop_shiver_audio() -> void:
	if _shiver_player != null and is_instance_valid(_shiver_player):
		_shiver_player.stop()
		_shiver_player.queue_free()
		_shiver_player = null


func _play_sfx_repeated(stream: AudioStream, volume_db: float, count: int, interval: float, token: int) -> void:
	for i in count:
		if not CutsceneManager.is_token_active(token):
			return
		AudioManager.play_sfx(stream, volume_db)
		if i < count - 1 and interval > 0.0:
			await CutsceneManager.wait(interval)


func _fade_masapi(target_alpha: float, duration: float, token: int) -> void:
	if masapi_sprite == null:
		return
	if duration <= 0.0:
		masapi_sprite.modulate.a = target_alpha
		return
	var tween: Tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(masapi_sprite, "modulate:a", target_alpha, duration)
	while is_instance_valid(tween) and tween.is_running() and CutsceneManager.is_token_active(token):
		await get_tree().process_frame
	if is_instance_valid(tween) and tween.is_running():
		tween.kill()


func _reset_masapi() -> void:
	if masapi_sprite == null:
		return
	masapi_sprite.stop()
	masapi_sprite.frame = 0
	masapi_sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)
	masapi_sprite.visible = false


func _resolve_sprite_anim(sprite: AnimatedSprite2D, preferred: StringName) -> StringName:
	if sprite == null or sprite.sprite_frames == null:
		return &""
	if preferred != &"" and sprite.sprite_frames.has_animation(preferred):
		return preferred
	if sprite.sprite_frames.has_animation(&"default"):
		return &"default"
	var names: PackedStringArray = sprite.sprite_frames.get_animation_names()
	return StringName(names[0]) if names.size() > 0 else &""

func _should_resume_masapi_cutscene() -> bool:
	if WorldState.has_value(CUTSCENE_MASAPI_KEY):
		return false
	if padati_npc == null:
		return false
	if "minigame_done" in padati_npc and bool(padati_npc.get("minigame_done")):
		return true
	if "objective_id" in padati_npc:
		var padati_obj_id: String = str(padati_npc.get("objective_id"))
		if padati_obj_id != "":
			return ObjectiveManager.is_completed(padati_obj_id)
	return false


func _resume_masapi_cutscene() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return
	while ScreenFader.is_changing:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if WorldState.has_value(CUTSCENE_MASAPI_KEY) or CutsceneManager.is_playing:
		return
	_play_cutscene_masapi_muncul() 
