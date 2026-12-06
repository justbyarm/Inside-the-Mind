extends Node
## Глобальное состояние игры (автозагрузка «Game»).
## Здесь настраиваются клавиши и хранятся общие данные сеанса.

signal page_collected(count: int)

const RED := Color("#E0242F")

## Включено ли телепатическое зрение (Q) прямо сейчас.
var vision_active := false
## Сколько страниц речи Софии найдено.
var pages := 0
const PAGES_TOTAL := 3
## Сюжетные отметки: что уже произошло.
var flags := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	# Озвучку и звук создаём сами, если их нет в настройках проекта.
	_ensure_singleton("Voice", "res://scripts/voice.gd")
	_ensure_singleton("Sfx", "res://scripts/sfx.gd")


func _ensure_singleton(node_name: String, path: String) -> void:
	var root := get_tree().root
	if root.has_node(node_name):
		return
	var n: Node = load(path).new()
	n.name = node_name
	root.add_child.call_deferred(n)


## Безопасно сказать реплику вслух (если озвучка доступна).
func say(speaker: String, text: String) -> void:
	var v := get_node_or_null("/root/Voice")
	if v != null:
		v.say(speaker, text)


func stop_voice() -> void:
	var v := get_node_or_null("/root/Voice")
	if v != null:
		v.stop()


func reset_session() -> void:
	vision_active = false
	pages = 0
	flags.clear()


# --- Сохранение прогресса между запусками ---------------------------------------

const SAVE_PATH := "user://progress.json"


## Сколько сеансов полностью пройдено (по сюжетным отметкам).
func sessions_done() -> int:
	return load_progress()


## Отдельные отметки прохождения каждого сеанса.
func load_completed_sessions() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = JSON.parse_string(f.get_as_text())
	if not data is Dictionary:
		return {}
	var saved: Dictionary = data.get("sessions", {}).duplicate()
	# Переносим старый общий счётчик в отметки сеансов, не теряя прохождение.
	var legacy_done := int(data.get("sessions_done", 0))
	for i in range(1, mini(legacy_done, 3) + 1):
		saved[str(i)] = true
	return saved


## Запомнить прохождения по отдельности, не затирая завершённые сеансы.
func save_progress() -> void:
	var saved := load_completed_sessions()
	for session in range(1, 6):
		if flags.get("session%d_done" % session, false):
			saved[str(session)] = true
	var best := 0
	for session in range(1, 6):
		if saved.get(str(session), false):
			best = session
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"sessions_done": best, "sessions": saved}))


func load_progress() -> int:
	var saved := load_completed_sessions()
	var best := 0
	for session in range(1, 6):
		if saved.get(str(session), false):
			best = session
	return best


func add_page() -> void:
	pages += 1
	page_collected.emit(pages)


# --- Клавиши -----------------------------------------------------------
# Используются физические клавиши, поэтому управление работает
# и при русской раскладке клавиатуры.

func _add_keys(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	InputMap.action_add_event(action, ev)


func _setup_input() -> void:
	_add_keys("move_forward", [KEY_W, KEY_UP])
	_add_keys("move_back", [KEY_S, KEY_DOWN])
	_add_keys("move_left", [KEY_A, KEY_LEFT])
	_add_keys("move_right", [KEY_D, KEY_RIGHT])
	_add_keys("jump", [KEY_SPACE])
	_add_keys("interact", [KEY_E])
	_add_keys("vision", [KEY_Q])
	_add_keys("pause", [KEY_ESCAPE])
	_add_keys("choice_1", [KEY_1])
	_add_keys("choice_2", [KEY_2])
	_add_keys("choice_3", [KEY_3])
	_add_mouse("strike", MOUSE_BUTTON_LEFT)
	_add_mouse("telekinesis", MOUSE_BUTTON_RIGHT)
