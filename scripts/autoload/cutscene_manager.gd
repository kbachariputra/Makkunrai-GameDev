extends Node

signal cutscene_started(cutscene_id: String)
signal cutscene_ended(cutscene_id: String)

const FOOTSTEP_INTERVAL := 0.36
const BOB_HEIGHT := 3.5
const BOB_FREQ := 13.0
const BOB_TILT_RAD := 0.06

var is_playing: bool = false
var current_cutscene_id: String = ""

var _run_id: int = 0
var _locked_by_cutscene: bool = false
var _controlled_actors: Array[Node2D] = []

var _cam_node: Camera2D = null
var _cam_panned: bool = false
var _cam_orig_top_level: bool = false
var _cam_orig_global_pos: Vector2 = Vector2.ZERO
var _cam_orig_offset: Vector2 = Vector2.ZERO
var _owner_node: Node = null
var _owner_exit_callable: Callable = Callable()

func begin_cutscene(cutscene_id: String = "", owner_node: Node = null) -> int:
	if is_playing:
		cancel()

	_run_id += 1
	is_playing = true
	current_cutscene_id = cutscene_id
	_track_owner(owner_node, _run_id)

	if not _locked_by_cutscene:
		PlayerLock.lock()
		_locked_by_cutscene = true

	cutscene_started.emit(cutscene_id)
	return _run_id


func end_cutscene(token: int = -1) -> void:
	if token != -1 and token != _run_id:
		return
	_release_cutscene_state(false)


func cancel() -> void:
	if not is_playing and not _locked_by_cutscene and not _cam_panned:
		return
	_run_id += 1
	_release_cutscene_state(true)


func is_token_active(token: int) -> bool:
	return is_playing and token == _run_id


func _release_cutscene_state(force_stop_dialogue: bool) -> void:
	var finished_id := current_cutscene_id
	_untrack_owner()
	is_playing = false
	current_cutscene_id = ""

	for actor in _controlled_actors:
		if is_instance_valid(actor) and "is_cutscene_controlled" in actor:
			actor.set("is_cutscene_controlled", false)
	_controlled_actors.clear()

	if force_stop_dialogue and get_tree() != null:
		var dialogue_box := get_tree().get_first_node_in_group("dialogue_ui")
		if is_instance_valid(dialogue_box) and "is_active" in dialogue_box and dialogue_box.get("is_active") and dialogue_box.has_method("end_dialogue"):
			dialogue_box.end_dialogue()

	_restore_camera_immediate()

	if _locked_by_cutscene:
		_locked_by_cutscene = false
		PlayerLock.unlock()

	cutscene_ended.emit(finished_id)


func wait(seconds: float) -> void:
	if seconds <= 0.0:
		return
	var token := _run_id
	var remaining := seconds
	while remaining > 0.0 and token == _run_id:
		await get_tree().process_frame
		if get_tree().paused:
			continue
		remaining -= get_process_delta_time()


func play_dialogue(lines: Array[Dictionary]) -> void:
	if lines.is_empty():
		return
	var dialogue_box := get_tree().get_first_node_in_group("dialogue_ui")
	if dialogue_box == null:
		push_warning("CutsceneManager: node group 'dialogue_ui' tidak ditemukan.")
		return

	var token := _run_id
	if dialogue_box.has_method("start_cutscene_dialogue"):
		dialogue_box.start_cutscene_dialogue(lines)
	else:
		dialogue_box.start_dialogue(lines)

	while is_instance_valid(dialogue_box) and dialogue_box.is_active and token == _run_id:
		await get_tree().process_frame


func move_to(
	actor: Node2D,
	target_pos: Vector2,
	speed: float = 160.0,
	face_at_end: Vector2 = Vector2.ZERO
) -> void:
	if not is_instance_valid(actor):
		return
	var state := {"remaining": 1}
	await _run_move_task(actor, target_pos, speed, face_at_end, _run_id, state)


# Setiap item Dictionary:
# { "actor": Node2D, "target": Vector2, "speed": float, "face_at_end": Vector2 }
func move_many(tasks: Array[Dictionary]) -> void:
	if tasks.is_empty():
		return
	var token := _run_id
	var state := {"remaining": tasks.size()}

	for task in tasks:
		var actor := task.get("actor", null) as Node2D
		var target: Vector2 = task.get("target", Vector2.ZERO)
		var speed: float = float(task.get("speed", 160.0))
		var face_end: Vector2 = task.get("face_at_end", Vector2.ZERO)
		_run_move_task(actor, target, speed, face_end, token, state)

	while int(state["remaining"]) > 0 and token == _run_id:
		await get_tree().process_frame


func _run_move_task(
	actor: Node2D,
	target_pos: Vector2,
	speed: float,
	face_at_end: Vector2,
	token: int,
	state: Dictionary
) -> void:
	if not is_instance_valid(actor) or token != _run_id:
		state["remaining"] = int(state["remaining"]) - 1
		return

	_register_actor(actor)
	var sprite := _get_actor_sprite(actor)
	var anims := _resolve_anim_names(sprite)
	var has_walk: bool = str(anims["down"]) != "" or str(anims["up"]) != "" or str(anims["side"]) != "" 
	var base_pos := sprite.position if sprite != null else Vector2.ZERO
	var base_rot := sprite.rotation if sprite != null else 0.0

	var elapsed := 0.0
	var step_timer := 0.05
	var move_speed := maxf(speed, 1.0) 

	if actor.global_position.distance_to(target_pos) <= 2.0:
		actor.global_position = target_pos
	else:
		while is_instance_valid(actor) and token == _run_id:
			await get_tree().process_frame
			if not is_instance_valid(actor) or token != _run_id:
				break
			if get_tree().paused:
				continue

			var delta := get_process_delta_time()
			var to_target := target_pos - actor.global_position
			var dist := to_target.length()
			var step := move_speed * delta

			if dist <= maxf(step, 2.0):
				actor.global_position = target_pos
				break

			var dir := to_target / dist
			actor.global_position += dir * step
			elapsed += delta

			if is_instance_valid(sprite):
				if dir.x < -0.05:
					sprite.flip_h = true
				elif dir.x > 0.05:
					sprite.flip_h = false

				if has_walk:
					_play_walk_anim(sprite, anims, dir)
				else:
					# Fallback untuk warga yang hanya memiliki animasi idle
					_play_safe(sprite, anims["idle"])
					sprite.position.y = base_pos.y - absf(sin(elapsed * BOB_FREQ)) * BOB_HEIGHT
					sprite.rotation = base_rot + sin(elapsed * BOB_FREQ) * BOB_TILT_RAD

			if actor.has_method("play_footstep"):
				step_timer -= delta
				if step_timer <= 0.0:
					actor.play_footstep()
					step_timer = FOOTSTEP_INTERVAL

	if is_instance_valid(sprite):
		sprite.position = base_pos
		sprite.rotation = base_rot

	if is_instance_valid(actor):
		if face_at_end.length_squared() > 0.0001:
			face(actor, face_at_end)
		elif is_instance_valid(sprite):
			_play_safe(sprite, anims["idle"])

	state["remaining"] = int(state["remaining"]) - 1


func face(actor: Node2D, direction: Vector2) -> void:
	if not is_instance_valid(actor) or direction.length_squared() < 0.0001:
		return
	var sprite := _get_actor_sprite(actor)
	if sprite == null:
		return
	if direction.x < -0.05:
		sprite.flip_h = true
	elif direction.x > 0.05:
		sprite.flip_h = false
	var anims := _resolve_anim_names(sprite)
	_play_safe(sprite, anims["idle"])


func play_anim(actor: Node2D, anim_name: String) -> void:
	var sprite := _get_actor_sprite(actor)
	_play_safe(sprite, anim_name)


func pan_camera(target_pos: Vector2, duration: float = 0.8) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return

	if not _cam_panned or not is_instance_valid(_cam_node):
		_cam_node = cam
		_cam_orig_top_level = cam.top_level
		_cam_orig_global_pos = cam.global_position
		_cam_orig_offset = cam.offset
		cam.top_level = true
		cam.global_position = _cam_orig_global_pos
		_cam_panned = true

	var token := _run_id
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_cam_node, "global_position", target_pos, maxf(duration, 0.01))
	await _await_tween(tween, token)


func reset_camera(duration: float = 0.6) -> void:
	if not _cam_panned or not is_instance_valid(_cam_node):
		_restore_camera_immediate()
		return

	var target := _cam_orig_global_pos
	var parent_node := _cam_node.get_parent() as Node2D
	if parent_node != null and not _cam_orig_top_level:
		target = parent_node.global_position

	var token := _run_id
	var tween := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_cam_node, "global_position", target, maxf(duration, 0.01))
	await _await_tween(tween, token)

	if token == _run_id:
		_restore_camera_immediate()


func shake_camera(strength: float = 8.0, duration: float = 0.35) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return

	var base_offset := cam.offset
	var token := _run_id
	var elapsed := 0.0

	while elapsed < duration and is_instance_valid(cam) and token == _run_id:
		await get_tree().process_frame
		if not is_instance_valid(cam) or token != _run_id:
			break
		if get_tree().paused:
			continue
		elapsed += get_process_delta_time()
		var decay := 1.0 - clampf(elapsed / maxf(duration, 0.001), 0.0, 1.0)
		cam.offset = base_offset + Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		) * decay

	if is_instance_valid(cam):
		cam.offset = base_offset


func _restore_camera_immediate() -> void:
	if _cam_panned and is_instance_valid(_cam_node):
		_cam_node.top_level = _cam_orig_top_level
		_cam_node.offset = _cam_orig_offset
		if _cam_orig_top_level:
			_cam_node.global_position = _cam_orig_global_pos
		else:
			_cam_node.position = Vector2.ZERO
	_cam_node = null
	_cam_panned = false


func _await_tween(tween: Tween, token: int) -> void:
	while is_instance_valid(tween) and tween.is_running() and token == _run_id:
		await get_tree().process_frame
	if is_instance_valid(tween) and token != _run_id:
		tween.kill()


func _register_actor(actor: Node2D) -> void:
	if not _controlled_actors.has(actor):
		_controlled_actors.append(actor)
	if "is_cutscene_controlled" in actor:
		actor.set("is_cutscene_controlled", true)


func _get_actor_sprite(actor: Node2D) -> AnimatedSprite2D:
	if actor.has_method("get_cutscene_sprite"):
		var custom := actor.call("get_cutscene_sprite") as AnimatedSprite2D
		if custom != null:
			return custom

	var fallback: AnimatedSprite2D = null
	for child in actor.get_children():
		var spr := child as AnimatedSprite2D
		if spr == null:
			continue
		if spr.visible:
			return spr
		if fallback == null:
			fallback = spr
	return fallback


func _resolve_anim_names(sprite: AnimatedSprite2D) -> Dictionary:
	var result := {"idle": "", "down": "", "up": "", "side": ""}
	if sprite == null or sprite.sprite_frames == null:
		return result

	var names: PackedStringArray = sprite.sprite_frames.get_animation_names()
	for raw in names:
		var n := str(raw)
		if result["idle"] == "" and (n.ends_with("_idle") or n == "idle"):
			result["idle"] = n
		elif result["down"] == "" and (n.ends_with("_walk_down") or n == "walk_down"):
			result["down"] = n
		elif result["up"] == "" and (n.ends_with("_walk_up") or n == "walk_up"):
			result["up"] = n
		elif result["side"] == "" and (n.ends_with("_walk_sideway") or n == "walk_sideway" or n == "walk_side"):
			result["side"] = n

	if result["idle"] == "" and names.has("default"):
		result["idle"] = "default"
	return result


func _play_walk_anim(sprite: AnimatedSprite2D, anims: Dictionary, dir: Vector2) -> void:
	var chosen := ""
	if absf(dir.x) > absf(dir.y):
		chosen = str(anims["side"])
	elif dir.y < 0.0:
		chosen = str(anims["up"])
	else:
		chosen = str(anims["down"])

	if chosen == "":
		chosen = str(anims["down"]) if anims["down"] != "" else str(anims["side"])
	if chosen == "":
		chosen = str(anims["up"]) if anims["up"] != "" else str(anims["idle"])
	_play_safe(sprite, chosen)


func _play_safe(sprite: AnimatedSprite2D, anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null or anim_name == "":
		return
	if sprite.sprite_frames.has_animation(anim_name):
		if sprite.animation != anim_name or not sprite.is_playing():
			sprite.play(anim_name)

func _track_owner(owner_node: Node, token: int) -> void:
	_untrack_owner()
	var target: Node = owner_node if is_instance_valid(owner_node) else (get_tree().current_scene if get_tree() != null else null)
	if not is_instance_valid(target):
		return
	_owner_node = target
	_owner_exit_callable = _on_owner_tree_exiting.bind(target, token)
	if not _owner_node.tree_exiting.is_connected(_owner_exit_callable):
		_owner_node.tree_exiting.connect(_owner_exit_callable)


func _untrack_owner() -> void:
	if is_instance_valid(_owner_node) and _owner_exit_callable.is_valid():
		if _owner_node.tree_exiting.is_connected(_owner_exit_callable):
			_owner_node.tree_exiting.disconnect(_owner_exit_callable)
	_owner_node = null
	_owner_exit_callable = Callable()


func _on_owner_tree_exiting(owner: Node, token: int) -> void:
	if _owner_node == owner and token == _run_id and is_playing:
		cancel() 
