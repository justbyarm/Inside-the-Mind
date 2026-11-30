extends Control
## Окно диалога: реплики по очереди и выбор ответа.

signal finished

var panel: PanelContainer
var name_label: Label
var text_label: Label
var hint_label: Label
var choices_box: VBoxContainer

var _lines: Array = []
var _index := 0
var _on_done: Callable
var _on_choice: Callable
var _choosing := false
var _cooldown := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

	panel = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -470
	panel.offset_right = 470
	panel.offset_top = -230
	panel.offset_bottom = -40
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.03, 0.06, 0.88)
	sb.border_color = Color(0.88, 0.14, 0.18, 0.7)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 24
	sb.content_margin_right = 24
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	name_label = Label.new()
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", Color("#E0242F"))
	v.add_child(name_label)
	text_label = Label.new()
	text_label.add_theme_font_size_override("font_size", 22)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.custom_minimum_size = Vector2(850, 0)
	v.add_child(text_label)
	choices_box = VBoxContainer.new()
	v.add_child(choices_box)
	hint_label = Label.new()
	hint_label.text = "[E] или клик — далее"
	hint_label.add_theme_font_size_override("font_size", 14)
	hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(hint_label)
	visible = false


func is_open() -> bool:
	return visible


## lines: массив словарей {"name": ..., "text": ...}
func show_lines(lines: Array, on_done: Callable) -> void:
	_lines = lines
	_index = 0
	_on_done = on_done
	_choosing = false
	visible = true
	_cooldown = 0.2
	_show_current()


## options: массив строк; on_choice получает индекс выбранного варианта.
func show_choice(speaker: String, question: String, options: Array, on_choice: Callable) -> void:
	_on_choice = on_choice
	_choosing = true
	visible = true
	_cooldown = 0.3
	name_label.text = speaker
	text_label.text = question
	hint_label.text = "Выберите ответ: 1, 2, 3 или клик"
	for c in choices_box.get_children():
		c.queue_free()
	for i in options.size():
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, options[i]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(_pick.bind(i))
		choices_box.add_child(b)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_current() -> void:
	for c in choices_box.get_children():
		c.queue_free()
	hint_label.text = "[E] или клик — далее"
	var line: Dictionary = _lines[_index]
	name_label.text = line.get("name", "")
	text_label.text = line.get("text", "")


func _advance() -> void:
	_index += 1
	if _index >= _lines.size():
		visible = false
		finished.emit()
		if _on_done.is_valid():
			_on_done.call()
	else:
		_show_current()
		Sfx.play("blip", -8.0, 0.05)
	_cooldown = 0.15


func _pick(i: int) -> void:
	if not _choosing:
		return
	_choosing = false
	visible = false
	for c in choices_box.get_children():
		c.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _on_choice.is_valid():
		_on_choice.call(i)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= delta


func _input(event: InputEvent) -> void:
	if not visible or _cooldown > 0.0 or get_tree().paused:
		return
	if _choosing:
		for i in 3:
			if event.is_action_pressed("choice_%d" % (i + 1)) and i < choices_box.get_child_count():
				get_viewport().set_input_as_handled()
				_pick(i)
				return
		return
	var advance := event.is_action_pressed("interact") or event.is_action_pressed("jump")
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		advance = true
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ENTER:
		advance = true
	if advance:
		get_viewport().set_input_as_handled()
		_advance()
