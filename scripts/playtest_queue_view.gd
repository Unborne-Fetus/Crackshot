extends PanelContainer
## Only queued local samples and their own notes; not a video player.
signal closed

var _stream: Node
var _reports: OptionButton
var _frames: Array = []
var _frame := 0
var _image: TextureRect
var _caption: Label
var _notes: TextEdit
var _notice: Label
var _prev: Button
var _next: Button
var _retry: Button
var _drain: Button
var _status: Label
var _status_clock := 0.0
var _shown_names: Array[String] = []
var _clip_delivery: Label

func setup(stream: Node) -> void:
	_stream = stream
	name = "QueuedPlaytestPreview"
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("#0b1a25")
	skin.border_color = Color("#33586a")
	skin.set_border_width_all(2)
	skin.set_corner_radius_all(16)
	skin.content_margin_top = 16
	skin.content_margin_bottom = 16
	skin.content_margin_left = 18
	skin.content_margin_right = 18
	add_theme_stylebox_override("panel",skin)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -280
	offset_right = 280
	offset_top = -250
	offset_bottom = 250
	var rows := VBoxContainer.new()
	add_child(rows)
	var title := Label.new()
	title.text = "QUEUED PLAYTEST CLIPS"
	title.add_theme_font_size_override("font_size",24)
	rows.add_child(title)
	_reports = OptionButton.new()
	_reports.name = "QueuedClips"
	_reports.accessibility_name = "Queued clips on this device"
	_reports.custom_minimum_size.y = 38
	_reports.fit_to_longest_item = false
	rows.add_child(_reports)
	_reports.item_selected.connect(_select)
	_image = TextureRect.new()
	_image.name = "QueuedFrame"
	_image.accessibility_name = "Captured gameplay still"
	_image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image.custom_minimum_size = Vector2(0,186)
	_image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(_image)
	_caption = Label.new()
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rows.add_child(_caption)
	var pager := HBoxContainer.new()
	rows.add_child(pager)
	_prev = _button(pager,"Previous image","PreviousImage",func(): _draw_frame(_frame-1))
	_next = _button(pager,"Next image","NextImage",func(): _draw_frame(_frame+1))
	_notes = TextEdit.new()
	_notes.name = "QueuedClipNotes"
	_notes.accessibility_name = "Written notes attached to the queued clip"
	_notes.editable = false
	_notes.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_notes.custom_minimum_size.y = 58
	rows.add_child(_notes)
	_notice = Label.new()
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.custom_minimum_size.y = 42
	rows.add_child(_notice)
	var buttons := HBoxContainer.new()
	rows.add_child(buttons)
	_button(buttons,"Back","QueuedClipsBack",func(): closed.emit())
	_button(buttons,"Refresh","QueuedClipsRefresh",refresh)
	_retry = _button(buttons,"Retry selected clip","RetrySelectedClip",_retry_selected)
	_drain = _button(rows,"Drain backlog (pause recording)","DrainPlaytestBacklog",_toggle_drain)
	_button(rows,"Export all remaining clips (local ZIP)","ExportQueuedRecovery",_export_recovery)
	_clip_delivery=Label.new()
	_clip_delivery.name="SelectedClipDelivery"
	_clip_delivery.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(_clip_delivery)
	_status = Label.new()
	_status.name = "QueueDeliveryStatus"
	_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size.y=50
	rows.add_child(_status)
	offset_top=-320
	offset_bottom=320
	hide()

func _process(delta: float) -> void:
	if not visible or not is_instance_valid(_stream):
		return
	_status_clock+=delta
	if _status_clock>=.5:
		_status_clock=0.0
		if _shown_names!=_stream.preview_queue():
			refresh()
		else:
			_update_delivery()

func _update_delivery() -> void:
	_status.text=_stream.delivery_details()
	var selected := _selected_file()
	_clip_delivery.text=_stream.clip_delivery_status(selected) if not selected.is_empty() else "No selected clip."
	_drain.disabled=not _stream.enabled or _stream._endpoint.is_empty()
	_drain.text="Resume recording" if _stream.is_draining() else "Drain backlog (pause recording)"

func _export_recovery() -> void:
	var result: Dictionary = _stream.export_queued_recovery()
	if result.count==0:
		_notice.text="No readable clips exported; originals kept."
		return
	_notice.text="%d clips exported, %d skipped. Originals kept. Share the ZIP manually if needed." % [result.count,result.skipped]
	OS.shell_open(String(result.path).get_base_dir())

func _toggle_drain() -> void:
	_notice.text=_stream.set_drain_only(not _stream.is_draining())
	refresh()
	_update_delivery()

func _button(row: Container, label: String, id: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.text = label
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 38
	button.pressed.connect(action)
	row.add_child(button)
	return button

func open() -> void:
	show()
	refresh()
	if _reports.item_count>0:
		_reports.grab_focus()
	else:
		find_child("QueuedClipsBack",true,false).grab_focus()

func refresh() -> void:
	var previous := _selected_file()
	_reports.clear()
	_shown_names=_stream.preview_queue()
	for name: String in _shown_names:
		var ordinal := _reports.item_count+1
		_reports.add_item(_stream.preview_clip_label(name,ordinal))
		_reports.set_item_metadata(ordinal-1,name)
		if name==previous:
			_reports.select(ordinal-1)
	_reports.disabled = _reports.item_count==0
	_select(_reports.selected)
	_update_delivery()

func _selected_file() -> String:
	if _reports.selected<0 or _reports.selected>=_reports.item_count:
		return ""
	return _reports.get_item_metadata(_reports.selected)

func _select(_index: int) -> void:
	var name := _selected_file()
	var preview: Dictionary = _stream.preview_report(name) if not name.is_empty() else {}
	_frames = preview.get("frames",[])
	_notes.text = "\n".join(preview.get("notes",[])) if not preview.get("notes",[]).is_empty() else "No written notes."
	_draw_frame(0)
	_retry.disabled = not _stream.can_retry_report(name)
	_clip_delivery.text=_stream.clip_delivery_status(name) if not name.is_empty() else "No selected clip."
	if name.is_empty():
		_notice.text = "No queued clips for the current inbox or local-only recording."
	elif preview.is_empty():
		_notice.text = "This clip was sent or cannot be read. Refresh to check."
	else:
		_notice.text = "Local preview only. Retry sends the selected clip to its existing paired inbox." if not _retry.disabled else "Local preview only. No matching active inbox for retry."

func _draw_frame(index: int) -> void:
	_image.texture = null
	_frame = clampi(index,0,maxi(0,_frames.size()-1))
	_prev.disabled = _frame==0
	_next.disabled = _frame+1>=_frames.size()
	if _frames.is_empty():
		_caption.text = "No gameplay stills in this clip."
		return
	var frame: Dictionary = _frames[_frame]
	var image := Image.new()
	if image.load_jpg_from_buffer(frame.pixels)==OK:
		_image.texture = ImageTexture.create_from_image(image)
	_caption.text = "%d / %d · %s s from clip end" % [_frame+1,_frames.size(),frame.offset]

func _retry_selected() -> void:
	_notice.text = _stream.retry_report(_selected_file())
