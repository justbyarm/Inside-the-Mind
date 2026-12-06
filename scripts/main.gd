extends Node
## Главный узел: меню, смена уровней, переходы, пауза, интерфейс.

const LEVELS := {
	"anna": preload("res://scripts/anna.gd"),
	"last_night": preload("res://scripts/last_night.gd"),
	"office": preload("res://scripts/office.gd"),
	"theater": preload("res://scripts/theater.gd"),
	"village": preload("res://scripts/village.gd"),
	"circus": preload("res://scripts/circus.gd"),
}
const VORTEX := preload("res://shaders/vortex.gdshader")
const DIVE := preload("res://shaders/dive.gdshader")
const HUD_SCRIPT := preload("res://scripts/hud.gd")
const DIALOGUE_SCRIPT := preload("res://scripts/dialogue_box.gd")

var world: Node3D
var level: Level
var level_name := ""
var player: Player

var ui: CanvasLayer
var hud: Control
var dialogue: Control
var menu: Control
var pause_menu: Control
var fade: ColorRect
var fade_mat: ShaderMaterial
var dive_rect: ColorRect
var dive_mat: ShaderMaterial
var end_screen: Control
var transitioning := false
var _end_labels: Array[Label] = []
var _menu_buttons: VBoxContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	world = Node3D.new()
	world.name = "World"
	world.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(world)
	_build_ui()
	_show_menu()


# --- Интерфейс ------------------------------------------------------------------

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(ui)

	hud = HUD_SCRIPT.new()
	ui.add_child(hud)
	dialogue = DIALOGUE_SCRIPT.new()
	ui.add_child(dialogue)

	fade = ColorRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_mat = ShaderMaterial.new()
	fade_mat.shader = VORTEX
	fade.material = fade_mat
	fade.visible = false
	ui.add_child(fade)

	dive_rect = ColorRect.new()
	dive_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dive_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dive_mat = ShaderMaterial.new()
	dive_mat.shader = DIVE
	dive_rect.material = dive_mat
	dive_rect.visible = false
	ui.add_child(dive_rect)

	end_screen = _build_end()
	ui.add_child(end_screen)

	menu = _build_menu()
	ui.add_child(menu)
	pause_menu = _build_pause()
	ui.add_child(pause_menu)


func _panel_bg(alpha: float) -> ColorRect:
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.05, alpha)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return bg


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(func() -> void: Sfx.play("click", -6.0))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.04, 0.06, 0.9)
	sb.border_color = Color(0.88, 0.14, 0.18, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	var sbh := sb.duplicate()
	sbh.bg_color = Color(0.35, 0.05, 0.08, 0.95)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("focus", sb)
	b.custom_minimum_size = Vector2(320, 56)
	b.add_theme_font_size_override("font_size", 24)
	return b


func _build_menu() -> Control:
	var root := _panel_bg(1.0)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	root.add_child(box)
	var title := Label.new()
	title.text = "ИЗНАНКА РАЗУМА"
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_color_override("font_color", Game.RED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Психолог, который слышит чужие страхи"
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 30)
	box.add_child(spacer)
	_menu_buttons = VBoxContainer.new()
	_menu_buttons.add_theme_constant_override("separation", 14)
	box.add_child(_menu_buttons)
	_refresh_menu()
	var quit := _button("Выйти")
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)
	return root


## Кнопки меню зависят от сохранённого прогресса.
func _refresh_menu() -> void:
	if _menu_buttons == null:
		return
	for c in _menu_buttons.get_children():
		c.queue_free()
	var completed := Game.load_completed_sessions()
	var done := Game.completed_count(completed)
	var sessions := [
		[1, "Сеанс 1. София — «Тысяча глаз»"],
		[2, "Сеанс 2. Глеб — «Цепной»"],
		[3, "Сеанс 3. Константин — «Последнее представление»"],
		[4, "Сеанс 4. Анна — «С листа»"],
		[5, "Финал. Андрей — «После приёма»"],
	]
	for entry in sessions:
		var session: int = entry[0]
		if session > done + 1:
			continue
		var label: String = entry[1]
		var is_done: bool = completed.get(str(session), false)
		var prefix := "Переиграть: " if is_done else ("Начать: " if session == 1 else "Продолжить: ")
		var button := _button(prefix + label)
		var session_id := session
		button.pressed.connect(func() -> void: _start_game(session_id))
		_menu_buttons.add_child(button)


func _build_pause() -> Control:
	var root := _panel_bg(0.7)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.add_theme_constant_override("separation", 16)
	root.add_child(box)
	var title := Label.new()
	title.text = "Пауза"
	title.add_theme_font_size_override("font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var cont := _button("Продолжить")
	cont.pressed.connect(_toggle_pause)
	box.add_child(cont)
	var to_menu := _button("В главное меню")
	to_menu.pressed.connect(func() -> void:
		_toggle_pause()
		_show_menu())
	box.add_child(to_menu)
	root.visible = false
	return root


func _build_end() -> Control:
	var root := _panel_bg(0.92)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 18)
	root.add_child(box)
	for t in [["Конец первого сеанса", 48, Game.RED], ["София больше не боится сцены.\nНо что-то из её страха осталось в кабинете Андрея…", 22, Color(1, 1, 1, 0.8)], ["Продолжение следует", 20, Color(1, 1, 1, 0.5)]]:
		var l := Label.new()
		_end_labels.append(l)
		l.text = t[0]
		l.add_theme_font_size_override("font_size", t[1])
		l.add_theme_color_override("font_color", t[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	var b := _button("В главное меню")
	b.pressed.connect(func() -> void:
		end_screen.visible = false
		_show_menu())
	box.add_child(b)
	root.visible = false
	return root


func _show_end() -> void:
	if player != null:
		player.controls_enabled = false
	hud.visible = false
	Sfx.stop_all_loops()
	Sfx.stop_effects()
	_clear_level()
	Sfx.set_loop("amb_epilogue", -15.0)
	if Game.flags.get("session5_done", false):
		_end_labels[0].text = "Изнанка разума"
		_end_labels[1].text = "На двери кабинета появилась записка: «Сегодня приём до шести».\nВ шесть Андрей выключил свет. На улице его ждала Вера."
		_end_labels[2].text = "Конец"
	elif Game.flags.get("session3_done", false) and _end_labels.size() >= 2:
		_end_labels[0].text = "Конец третьего сеанса"
		_end_labels[1].text = "Константин снова может смотреть на сцену.\nНо после салюта в кабинете дрожит стекло…"
	elif Game.flags.get("session2_done", false) and _end_labels.size() >= 2:
		_end_labels[0].text = "Конец второго сеанса"
		_end_labels[1].text = "Глеб больше не сворачивает от собак.\nА ночью за дверью кабинета Андрея звенит цепь…"
	elif _end_labels.size() >= 2:
		_end_labels[0].text = "Конец первого сеанса"
		_end_labels[1].text = "София больше не боится сцены.\nНо что-то из её страха осталось в кабинете Андрея…"
	end_screen.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_menu() -> void:
	_clear_level()
	Sfx.stop_all_loops()
	Sfx.set_loop("amb_theater", -18.0)
	_refresh_menu()
	menu.visible = true
	hud.visible = false
	dialogue.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _start_game(session := 1) -> void:
	var done := Game.completed_count(Game.load_completed_sessions())
	if session < 1 or session > mini(done + 1, Game.SESSION_COUNT):
		return
	menu.visible = false
	Game.reset_session()
	if session == 4:
		Game.flags["anna_admitted"] = true
		_load_level("office")
		return
	if session == 5:
		_load_level("last_night")
		return
	if session >= 2:
		# Сеанс Софии уже пройден: сразу «на следующий день» — приходит Глеб.
		Game.flags["session1_done"] = true
		Game.flags["session1_wrapped"] = true
	if session >= 3:
		Game.flags["session2_done"] = true
		Game.flags["session2_wrapped"] = true
	_load_level("office")


# --- Уровни -------------------------------------------------------------------

func _clear_level() -> void:
	if level != null:
		level.queue_free()
	level = null
	player = null


func _load_level(lvl: String, notify_ready := true) -> void:
	_clear_level()
	level_name = lvl
	level = Level.new() if not LEVELS.has(lvl) else LEVELS[lvl].new()
	level.name = lvl.capitalize()
	world.add_child(level)
	level.request_dialogue.connect(_on_request_dialogue)
	level.request_transition.connect(_on_request_transition)
	level.request_choice.connect(_on_request_choice)
	level.objective_changed.connect(func(t: String) -> void: hud.set_objective(t))
	hud.set_objective("")
	level.show_message.connect(func(t: String) -> void: hud.show_message(t, 6.0))

	player = Player.new()
	player.name = "Andrey"
	level.add_child(player)
	player.set_checkpoint(level.spawn_position, level.spawn_yaw)
	player.composure_depleted.connect(_on_composure_depleted)
	player.hurt.connect(func() -> void: hud.flash_damage(0.35))

	hud.visible = true
	hud.set_gameplay_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.stop_all_loops()
	if level.ambient_loop != "":
		Sfx.set_loop(level.ambient_loop, -13.0 if WORLD_MUSIC.has(lvl) else -6.0)
	if WORLD_MUSIC.has(lvl):
		Sfx.set_loop(WORLD_MUSIC[lvl], -12.0)
	if notify_ready:
		level.on_player_ready(player)


func _on_request_dialogue(lines: Array, on_done: Callable) -> void:
	if player != null:
		player.controls_enabled = false
		player.release_held()
	hud.set_gameplay_visible(false)
	Sfx.play("blip", -8.0)
	dialogue.show_lines(lines, func() -> void:
		if player != null:
			player.controls_enabled = true
		hud.set_gameplay_visible(true)
		if on_done.is_valid():
			on_done.call())


func _on_request_choice(speaker: String, question: String, options: Array, on_choice: Callable) -> void:
	if player != null:
		player.controls_enabled = false
		player.release_held()
	hud.set_gameplay_visible(false)
	dialogue.show_choice(speaker, question, options, func(i: int) -> void:
		if player != null:
			player.controls_enabled = true
		hud.set_gameplay_visible(true)
		if on_choice.is_valid():
			on_choice.call(i))


const WORLD_MUSIC := {
	"theater": "score_theater",
	"village": "score_village",
	"circus": "score_circus",
	"anna": "score_anna",
	"last_night": "score_final",
}


const DIVE_MUSIC := {
	"theater": "dive_sofia",
	"village": "dive_gleb",
	"circus": "dive_kostya",
	"anna": "dive_anna",
}


# --- Переходы между мирами --------------------------------------------------------

func _on_request_transition(next_level: String) -> void:
	if transitioning:
		return
	if next_level == "end":
		_show_end()
		return
	if next_level == "next_day":
		_next_day()
		return
	transitioning = true
	if player != null:
		player.controls_enabled = false
		player.release_held()
	hud.set_gameplay_visible(false)
	var anna_transition := next_level == "anna" or level_name == "anna" or next_level == "last_night"
	var dive: Dictionary = level.get_dive_point() if level != null else {}
	if level_name == "office" and DIVE_MUSIC.has(next_level):
		Sfx.set_loop("amb_office", -27.0)
		Sfx.play(DIVE_MUSIC[next_level], -6.0)
	if anna_transition:
		await _fade_in_place()
	elif not dive.is_empty():
		await _dive_in(dive)
	else:
		await _rise_out()
	_load_level(next_level, false)
	player.controls_enabled = false
	hud.set_gameplay_visible(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	await _arrive(anna_transition)
	player.controls_enabled = true
	hud.set_gameplay_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	transitioning = false
	level.on_player_ready(player)


## Затемнение «На следующий день» и новый день в кабинете.
func _next_day() -> void:
	transitioning = true
	if player != null:
		player.controls_enabled = false
	hud.set_gameplay_visible(false)
	var black := ColorRect.new()
	black.color = Color(0, 0, 0, 0)
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(black)
	var lbl := Label.new()
	lbl.text = "На следующий день"
	lbl.add_theme_font_size_override("font_size", 40)
	lbl.modulate.a = 0.0
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	black.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(black, "color:a", 1.0, 1.2)
	tw.tween_property(lbl, "modulate:a", 1.0, 0.8)
	tw.tween_interval(1.4)
	await tw.finished
	_load_level("office", false)
	await get_tree().physics_frame
	var tw2 := create_tween()
	tw2.tween_property(lbl, "modulate:a", 0.0, 0.6)
	tw2.tween_property(black, "color:a", 0.0, 1.2)
	await tw2.finished
	black.queue_free()
	player.controls_enabled = true
	hud.set_gameplay_visible(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	transitioning = false
	level.on_player_ready(player)


func _make_cine(from: Transform3D, fov: float) -> Camera3D:
	var cam := Camera3D.new()
	level.add_child(cam)
	cam.global_transform = from
	cam.fov = fov
	cam.current = true
	return cam


func _look(from: Vector3, at: Vector3) -> Transform3D:
	return Transform3D(Basis(), from).looking_at(at, Vector3.UP)


## Нырок: камера подлетает к лицу пациента и входит прямо в голову.
func _dive_in(dive: Dictionary) -> void:
	var head: Vector3 = dive.head
	var face: Vector3 = dive.face
	face.y = 0.0
	face = face.normalized()
	var cam := _make_cine(player.camera.global_transform, player.camera.fov)
	player._arm_flick = 3.5
	Sfx.play("dive", -13.0)
	# Голова пациента начинает светиться красным.
	var glow := OmniLight3D.new()
	glow.light_color = Game.RED
	glow.light_energy = 0.0
	glow.omni_range = 2.5
	level.add_child(glow)
	glow.global_position = head + face * 0.3
	var near := head + face * 0.85 + Vector3(0, 0.03, 0)
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(cam, "global_transform", _look(near, head), 1.4)
	tw.parallel().tween_property(cam, "fov", 45.0, 1.4)
	tw.parallel().tween_property(glow, "light_energy", 3.0, 1.4)
	await tw.finished
	dive_rect.visible = true
	dive_mat.set_shader_parameter("progress", 0.0)
	var tw2 := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw2.tween_property(cam, "global_transform", _look(head + face * 0.02, head - face), 1.2)
	tw2.parallel().tween_property(cam, "fov", 18.0, 1.2)
	tw2.parallel().tween_method(func(v: float) -> void: dive_mat.set_shader_parameter("progress", v), 0.0, 1.0, 1.2)
	await tw2.finished


## Выход из сознания: камера взмывает вверх, мир темнеет.
func _rise_out() -> void:
	var start := player.camera.global_transform
	var cam := _make_cine(start, player.camera.fov)
	Sfx.play("dive", -2.0)
	dive_rect.visible = true
	var up := start.origin + Vector3(0, 6.0, 0)
	var tw := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(cam, "global_transform", _look(up, player.global_position + Vector3(0, 1, 0)), 1.6)
	tw.parallel().tween_property(cam, "fov", 30.0, 1.6)
	tw.parallel().tween_method(func(v: float) -> void: dive_mat.set_shader_parameter("progress", v), 0.0, 1.0, 1.6)
	await tw.finished


## Появление в новом мире: камера влетает и опускается к герою.
func _fade_in_place() -> void:
	dive_rect.visible = true
	Sfx.play("dive",-9)
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_method(func(value: float) -> void: dive_mat.set_shader_parameter("progress",value),0.0,1.0,0.65)
	await tween.finished


func _arrive(in_place := false) -> void:
	if in_place:
		var reveal := create_tween().set_trans(Tween.TRANS_SINE)
		reveal.tween_method(func(value: float) -> void: dive_mat.set_shader_parameter("progress",value),1.0,0.0,0.65)
		await reveal.finished
		dive_rect.visible = false
		return
	var target := player.camera.global_transform
	var from: Variant = level.get_arrival_transform()
	var dive: Dictionary = level.get_dive_point()
	if from == null and not dive.is_empty():
		# Выныриваем из головы пациента обратно в кабинет.
		var face: Vector3 = dive.face
		face.y = 0.0
		face = face.normalized()
		from = _look(dive.head + face * 0.05, dive.head + face * 2.0)
	if from == null:
		from = target
	var cam := _make_cine(from, 20.0)
	dive_rect.visible = true
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(v: float) -> void: dive_mat.set_shader_parameter("progress", v), 1.0, 0.0, 1.0)
	tw.parallel().tween_property(cam, "fov", player.camera.fov, 1.9)
	tw.parallel().tween_property(cam, "global_transform", target, 1.9)
	await tw.finished
	dive_rect.visible = false
	player.camera.current = true
	cam.queue_free()


func _on_composure_depleted() -> void:
	if player == null:
		return
	hud.flash_damage()
	Sfx.play("composure_lost", -2.0)
	hud.show_message("Самообладание потеряно. Возвращаемся к началу зала…", 3.0)
	player.respawn()


# --- Каждый кадр -----------------------------------------------------------------

func _process(_delta: float) -> void:
	if player != null and is_instance_valid(player):
		hud.update_from(player, level_name == "theater")
		var b: Variant = level.get("boss") if level != null else null
		if b != null and is_instance_valid(b) and "fear" in b:
			var title: Variant = level.get("boss_title")
			hud.set_fear_title(title if title != null else "ЗРИТЕЛЬ — сила страха")
			hud.set_fear(b.fighting, b.fear)
		else:
			hud.set_fear(false, 0.0)
		# Звук опасности: шёпот и гул прожектора в луче, сердцебиение при низком самообладании.
		var lit := player.is_lit()
		Sfx.set_loop("whisper", -4.0 + minf(player.exposure, 2.0) * 3.0 if lit else -80.0)
		Sfx.set_loop("spot_hum", -14.0 if lit else -80.0)
		Sfx.set_loop("heartbeat", lerpf(-20.0, 0.0, clampf((50.0 - player.composure) / 40.0, 0.0, 1.0)) if player.composure < 50.0 else -80.0)
	else:
		for n in ["whisper", "spot_hum", "heartbeat"]:
			Sfx.set_loop(n, -80.0)


func _toggle_pause() -> void:
	if menu.visible or end_screen.visible:
		return
	var p := not get_tree().paused
	get_tree().paused = p
	pause_menu.visible = p
	if p:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif not dialogue.is_open() or not dialogue._choosing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and not transitioning:
		_toggle_pause()
	elif event is InputEventMouseButton and event.pressed and player != null \
			and not get_tree().paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED \
			and not dialogue.is_open():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
