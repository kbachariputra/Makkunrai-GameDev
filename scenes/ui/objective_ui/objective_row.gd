extends HBoxContainer

@onready var title_label: Label = $title
@onready var progress_label: Label = $progress

@export_group("Tampilan Baris")
@export var row_font_size: int = 12
@export var column_separation: int = 10
@export var progress_min_width: float = 36.0
@export var active_title_color: Color = Color("#e4e8ec")
@export var active_progress_color: Color = Color("#f2e3b6")
@export var completed_color: Color = Color("#7c9b8a")
@export var enable_update_flash: bool = true
@export_range(0.05, 0.8, 0.01) var flash_duration: float = 0.25

var _current_id: String = ""
var _last_progress = null
var _was_completed: bool = false
var _flash_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", column_separation)

	if title_label != null:
		title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if row_font_size > 0:
			title_label.add_theme_font_size_override("font_size", row_font_size)

	if progress_label != null:
		progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		progress_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		progress_label.size_flags_horizontal = Control.SIZE_SHRINK_END
		progress_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		progress_label.custom_minimum_size.x = progress_min_width
		if row_font_size > 0:
			progress_label.add_theme_font_size_override("font_size", row_font_size)


func _exit_tree() -> void:
	_kill_flash_tween()


func setup(data: ObjectiveData) -> void:
	if data == null or title_label == null or progress_label == null:
		return

	var obj_id: String = str(data.id)
	var is_same_objective := (obj_id != "" and obj_id == _current_id)
	var target_amount = data.target_amount
	var current_progress = data.current_progress

	var is_completed: bool = (target_amount > 0 and current_progress >= target_amount)
	if not is_completed and obj_id != "" and has_node("/root/ObjectiveManager"):
		is_completed = ObjectiveManager.is_completed(obj_id)

	var progressed: bool = is_same_objective and _last_progress != null and current_progress > _last_progress
	var just_completed: bool = is_same_objective and not _was_completed and is_completed

	_current_id = obj_id
	_last_progress = current_progress
	_was_completed = is_completed

	var prefix := "✓ " if is_completed else "• "
	title_label.text = prefix + str(data.title)

	if target_amount > 0:
		progress_label.visible = true
		progress_label.text = "%s/%s" % [str(current_progress), str(target_amount)]
	else:
		progress_label.visible = false

	if is_completed:
		title_label.add_theme_color_override("font_color", completed_color)
		progress_label.add_theme_color_override("font_color", completed_color)
	else:
		title_label.add_theme_color_override("font_color", active_title_color)
		progress_label.add_theme_color_override("font_color", active_progress_color)

	if enable_update_flash and is_inside_tree() and (progressed or just_completed):
		_play_flash(Color("#b5f0cc") if just_completed else Color("#fff0b8"))


func _play_flash(flash_color: Color) -> void:
	_kill_flash_tween()
	modulate = flash_color
	_flash_tween = create_tween()
	_flash_tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_flash_tween.tween_property(self, "modulate", Color.WHITE, flash_duration)


func _kill_flash_tween() -> void:
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_flash_tween = null
