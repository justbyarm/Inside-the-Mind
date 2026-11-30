extends Control
## Интерфейс: шкалы самообладания и энергии, подсказки, прицел, сообщения.

var composure_bar: ProgressBar
var energy_bar: ProgressBar
var pages_label: Label
var objective_label: Label
var fear_box: VBoxContainer
var fear_bar: ProgressBar
var fear_title: Label
var prompt_label: Label
var status_label: Label
var message_label: Label
var hints_label: Label
var crosshair: Label
var vision_overlay: ColorRect
var damage_overlay: ColorRect
var gameplay_box: Control
var vignette: ColorRect
var vignette_mat: ShaderMaterial

var _message_time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	vignette = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette_mat = ShaderMaterial.new()
	vignette_mat.shader = load("res://shaders/vignette.gdshader")
	vignette_mat.set_shader_parameter("tint", Color(0.6, 0.0, 0.05, 1.0))
	vignette.material = vignette_mat
	add_child(vignette)

	vision_overlay = ColorRect.new()
	vision_overlay.color = Color(0.5, 0.0, 0.05, 0.0)
	vision_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vision_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vision_overlay)

	damage_overlay = ColorRect.new()
	damage_overlay.color = Color(0.9, 0.05, 0.1, 0.0)
	damage_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	damage_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(damage_overlay)

	gameplay_box = Control.new()
	gameplay_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gameplay_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gameplay_box)

	# Шкалы слева внизу.
	var bars := VBoxContainer.new()
	_place(bars, Vector4(0, 1, 0, 1), Vector4(30, -150, 340, -30))
	bars.add_theme_constant_override("separation", 8)
	gameplay_box.add_child(bars)
	composure_bar = _make_bar(bars, "Самообладание", Color("#D9C7A0"))
	energy_bar = _make_bar(bars, "Энергия", Game.RED)

	pages_label = _label(gameplay_box, "", 22, Color("#F5F5F0"))
	pages_label.position = Vector2(30, 24)
	pages_label.visible = false
	objective_label = _label(gameplay_box, "", 18, Color("#F5F5F0"))
	objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(objective_label, Vector4(0, 0, 0, 0), Vector4(30, 24, 560, 140))
	objective_label.add_theme_color_override("font_outline_color", Color.BLACK)
	objective_label.add_theme_constant_override("outline_size", 5)

	fear_box = VBoxContainer.new()
	_place(fear_box, Vector4(0.5, 0, 0.5, 0), Vector4(-300, 20, 300, 70))
	gameplay_box.add_child(fear_box)
	var ft := _label(fear_box, "ЗРИТЕЛЬ — сила страха", 16, Color("#FFD23F"))
	fear_title = ft
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fear_bar = ProgressBar.new()
	fear_bar.custom_minimum_size = Vector2(600, 16)
	fear_bar.show_percentage = false
	fear_bar.max_value = 100
	var fbg := StyleBoxFlat.new()
	fbg.bg_color = Color(0, 0, 0, 0.6)
	fbg.set_corner_radius_all(4)
	var ffg := StyleBoxFlat.new()
	ffg.bg_color = Color("#7A3AB0")
	ffg.set_corner_radius_all(4)
	fear_bar.add_theme_stylebox_override("background", fbg)
	fear_bar.add_theme_stylebox_override("fill", ffg)
	fear_box.add_child(fear_bar)
	fear_box.visible = false

	hints_label = _label(gameplay_box, "WASD — ходьба   Пробел — прыжок   Мышь — камера\nЛКМ — удар   ПКМ (держать) — телекинез   Q (держать) — зрение\nE — взаимодействие   Esc — пауза", 15, Color(1, 1, 1, 0.55))
	hints_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hints_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_place(hints_label, Vector4(1, 1, 1, 1), Vector4(-700, -110, -30, -30))

	crosshair = _label(gameplay_box, "•", 26, Color(1, 1, 1, 0.8))
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(crosshair, Vector4(0.5, 0.5, 0.5, 0.5), Vector4(-20, -20, 20, 20))

	prompt_label = _center_label(gameplay_box, 22, Color("#FFFFFF"), 90)
	status_label = _center_label(gameplay_box, 20, Color("#FFF3C4"), 130)
	message_label = _label(self, "", 26, Color("#F5F5F0"))
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_place(message_label, Vector4(0, 0, 1, 0), Vector4(40, 120, -40, 240))
	message_label.add_theme_color_override("font_outline_color", Color.BLACK)
	message_label.add_theme_constant_override("outline_size", 6)


func _make_bar(parent: Control, title: String, color: Color) -> ProgressBar:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	_label(row, title, 16, Color(1, 1, 1, 0.8))
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(280, 14)
	bar.show_percentage = false
	bar.max_value = 100
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = color
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	row.add_child(bar)
	return bar


func _label(parent: Control, text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _center_label(parent: Control, size: int, color: Color, from_bottom: float) -> Label:
	var l := _label(parent, "", size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_place(l, Vector4(0, 1, 1, 1), Vector4(40, -from_bottom - 34, -40, -from_bottom))
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	return l


## anchors: (левый, верхний, правый, нижний), offsets: то же в пикселях.
func _place(c: Control, anchors: Vector4, offsets: Vector4) -> void:
	c.anchor_left = anchors.x
	c.anchor_top = anchors.y
	c.anchor_right = anchors.z
	c.anchor_bottom = anchors.w
	c.offset_left = offsets.x
	c.offset_top = offsets.y
	c.offset_right = offsets.z
	c.offset_bottom = offsets.w


func show_message(text: String, seconds := 4.0) -> void:
	message_label.text = text
	_message_time = seconds
	message_label.modulate.a = 1.0


func flash_damage(strength := 0.55) -> void:
	damage_overlay.color.a = maxf(damage_overlay.color.a, strength)


func set_objective(text: String) -> void:
	objective_label.text = ("Цель: " + text) if text != "" else ""


func set_fear(visible_now: bool, value: float) -> void:
	fear_box.visible = visible_now
	fear_bar.value = value


func set_gameplay_visible(on: bool) -> void:
	gameplay_box.visible = on


func set_fear_title(t: String) -> void:
	if fear_title and fear_title.text != t:
		fear_title.text = t


func update_from(player: Player, show_pages: bool) -> void:
	if player == null:
		return
	composure_bar.value = player.composure
	energy_bar.value = player.energy
	pages_label.visible = false
	pages_label.text = "Страницы: %d/%d" % [Game.pages, Game.PAGES_TOTAL]
	if player.nearest_interactable != null:
		prompt_label.text = "[E] " + player.nearest_interactable.prompt
	else:
		prompt_label.text = ""
	if player.grace > 0.0:
		status_label.text = "Вдох… выдох… Самообладание возвращается"
	elif player.is_lit():
		status_label.text = "ЗАЛ СМОТРИТ НА ТЕБЯ" if player.exposure > 1.0 else "шёпот зала…"
	else:
		status_label.text = ""
	var danger := clampf((45.0 - player.composure) / 45.0, 0.0, 1.0)
	if player.is_lit():
		danger = maxf(danger, 0.25)
	vignette_mat.set_shader_parameter("pulse", danger * (0.25 + 0.1 * sin(Time.get_ticks_msec() * 0.008)))
	crosshair.add_theme_color_override("font_color", Game.RED if player.aimed != null or player.held != null else Color(1, 1, 1, 0.8))


func _process(delta: float) -> void:
	var target := 0.22 if Game.vision_active else 0.0
	vision_overlay.color.a = lerpf(vision_overlay.color.a, target, clampf(delta * 8.0, 0.0, 1.0))
	damage_overlay.color.a = maxf(0.0, damage_overlay.color.a - delta * 0.8)
	if _message_time > 0.0:
		_message_time -= delta
		if _message_time < 1.0:
			message_label.modulate.a = maxf(0.0, _message_time)
