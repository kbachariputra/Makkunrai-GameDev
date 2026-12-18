extends PanelContainer

signal closed
signal slot_saved(slot: int)
signal slot_loaded(slot: int)

enum Mode { SAVE, LOAD }
enum ConfirmAction { NONE, OVERWRITE, DELETE }

@export var sfx_ui_click: AudioStream
@export var ui_volume_db: float = -4.0

@onready var title_label: Label = $MarginContainer/VBoxContainer/HeaderHBox/TitleLabel
@onready var close_button: Button = $MarginContainer/VBoxContainer/HeaderHBox/CloseButton
@onready var status_label: Label = $MarginContainer/VBoxContainer/StatusLabel
@onready var scroll_container: ScrollContainer = $MarginContainer/VBoxContainer/ScrollContainer
@onready var slot_list: VBoxContainer = $MarginContainer/VBoxContainer/ScrollContainer/SlotList
@onready var confirm_panel: PanelContainer = $MarginContainer/VBoxContainer/ConfirmPanel
@onready var confirm_label: Label = $MarginContainer/VBoxContainer/ConfirmPanel/ConfirmVBox/ConfirmLabel
@onready var confirm_yes_button: Button = $MarginContainer/VBoxContainer/ConfirmPanel/ConfirmVBox/ConfirmButtons/ConfirmYesButton
@onready var confirm_no_button: Button = $MarginContainer/VBoxContainer/ConfirmPanel/ConfirmVBox/ConfirmButtons/ConfirmNoButton

var _current_mode: Mode = Mode.LOAD
var _pending_action: ConfirmAction = ConfirmAction.NONE
var _pending_slot: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	confirm_panel.visible = false
	status_label.text = ""
	close_button.pressed.connect(_on_close_pressed)
	confirm_yes_button.pressed.connect(_on_confirm_yes)
	confirm_no_button.pressed.connect(_on_confirm_no)
	SaveManager.saves_changed.connect(_on_saves_changed)


func open_save() -> void:
	_current_mode = Mode.SAVE
	_cancel_confirm()
	title_label.text = "Simpan Permainan"
	if SaveManager.can_save_now():
		status_label.text = "Pilih slot untuk menyimpan progres Anda."
	else:
		status_label.text = "Tidak dapat menyimpan saat ini (sedang dialog, transisi, atau sanity habis)."
	visible = true
	refresh()


func open_load() -> void:
	_current_mode = Mode.LOAD
	_cancel_confirm()
	title_label.text = "Muat Permainan"
	status_label.text = "Pilih slot yang ingin dilanjutkan."
	visible = true
	refresh()


func refresh() -> void:
	for child in slot_list.get_children():
		child.queue_free()

	for summary in SaveManager.get_all_slot_summaries():
		slot_list.add_child(_build_slot_row(summary))


func _build_slot_row(summary: Dictionary) -> PanelContainer:
	var slot: int = int(summary.get("slot", 0))
	var exists: bool = bool(summary.get("exists", false))
	var is_active: bool = (slot == SaveManager.active_slot)

	var row := PanelContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	row.add_child(margin)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	margin.add_child(hbox)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hbox.add_child(info)

	var active_tag := " (Aktif)" if is_active else ""
	var header := Label.new()
	if exists:
		header.text = "Slot %d%s  —  %s" % [slot, active_tag, str(summary.get("stage_label", "-"))]
	else:
		header.text = "Slot %d%s  —  Kosong" % [slot, active_tag]
	info.add_child(header)

	var detail := Label.new()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 13)
	detail.modulate = Color(0.82, 0.82, 0.82)
	if exists:
		var sanity_pct := int(round(float(summary.get("sanity", 100.0))))
		detail.text = "Objektif: %s\nSanity: %d%%  |  %s" % [
			str(summary.get("objective_title", "-")),
			sanity_pct,
			str(summary.get("saved_at", "-")),
		]
	else:
		detail.text = "Belum ada data simpanan."
	info.add_child(detail)

	var btn_box := HBoxContainer.new()
	btn_box.alignment = BoxContainer.ALIGNMENT_END
	btn_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn_box.add_theme_constant_override("separation", 6)
	hbox.add_child(btn_box)

	var action_btn := Button.new()
	action_btn.custom_minimum_size = Vector2(82, 0)
	if _current_mode == Mode.SAVE:
		action_btn.text = "Timpa" if exists else "Simpan"
		action_btn.disabled = not SaveManager.can_save_now()
	else:
		action_btn.text = "Muat"
		action_btn.disabled = not exists
	action_btn.pressed.connect(_on_slot_action_pressed.bind(slot, exists))
	btn_box.add_child(action_btn)

	if exists:
		var del_btn := Button.new()
		del_btn.text = "Hapus"
		del_btn.custom_minimum_size = Vector2(68, 0)
		del_btn.pressed.connect(_on_delete_pressed.bind(slot))
		btn_box.add_child(del_btn)

	return row


func _on_slot_action_pressed(slot: int, exists: bool) -> void:
	if ScreenFader.is_changing:
		return
	_play_click()

	if _current_mode == Mode.SAVE:
		if exists:
			_request_confirm(ConfirmAction.OVERWRITE, slot, "Timpa data permainan di Slot %d?" % slot)
		else:
			_execute_save(slot)
	else:
		if SaveManager.load_slot(slot):
			status_label.text = "Memuat Slot %d..." % slot
			slot_loaded.emit(slot)
		else:
			status_label.text = "Gagal memuat Slot %d. File rusak atau tidak ditemukan." % slot


func _execute_save(slot: int) -> void:
	if SaveManager.save_slot(slot):
		status_label.text = "Berhasil disimpan ke Slot %d." % slot
		slot_saved.emit(slot)
	else:
		status_label.text = "Gagal menyimpan ke Slot %d." % slot


func _on_delete_pressed(slot: int) -> void:
	if ScreenFader.is_changing:
		return
	_play_click()
	_request_confirm(ConfirmAction.DELETE, slot, "Hapus permanen data di Slot %d?" % slot)


func _request_confirm(action: ConfirmAction, slot: int, message: String) -> void:
	_pending_action = action
	_pending_slot = slot
	confirm_label.text = message
	scroll_container.visible = false
	confirm_panel.visible = true


func _cancel_confirm() -> void:
	_pending_action = ConfirmAction.NONE
	_pending_slot = 0
	confirm_panel.visible = false
	scroll_container.visible = true


func _on_confirm_yes() -> void:
	_play_click()
	var action := _pending_action
	var slot := _pending_slot
	_cancel_confirm()

	if action == ConfirmAction.OVERWRITE:
		_execute_save(slot)
	elif action == ConfirmAction.DELETE:
		if SaveManager.delete_slot(slot):
			status_label.text = "Slot %d berhasil dihapus." % slot
		else:
			status_label.text = "Gagal menghapus Slot %d." % slot


func _on_confirm_no() -> void:
	_play_click()
	_cancel_confirm()


func _on_close_pressed() -> void:
	if ScreenFader.is_changing:
		return
	_play_click()
	_cancel_confirm()
	visible = false
	closed.emit()


func _on_saves_changed() -> void:
	if visible and not confirm_panel.visible:
		refresh()


func _play_click() -> void:
	if sfx_ui_click != null:
		AudioManager.play_sfx(sfx_ui_click, ui_volume_db)
