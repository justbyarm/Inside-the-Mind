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

# Старый файл мог содержать отметки от тестовых запусков и промежуточных переходов.
# Новая версия считает только сеансы, дошедшие до заключительной сцены.
const SAVE_PATH := "user://completed_sessions.json"
const SESSION_COUNT := 5


func load_completed_sessions() -> Dictionary:
	if not FileAccess.file_exists(SAVE_PATH):
		return {}
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return {}
	var data: Variant = JSON.parse_string(file.get_as_text())
	if data is Dictionary:
		var completed: Variant = data.get("sessions", {})
		if completed is Dictionary:
			return completed
	return {}


func completed_count(completed: Dictionary) -> int:
	for session in range(1, SESSION_COUNT + 1):
		if completed.get(str(session)) != true:
			return session - 1
	return SESSION_COUNT


## Вызывается в конце последней сюжетной сцены, перед открытием следующего сеанса.
func complete_session(session: int) -> void:
	var completed := load_completed_sessions()
	if session != completed_count(completed) + 1 or session > SESSION_COUNT:
		return
	completed[str(session)] = true
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"sessions": completed}))
	else:
		push_warning("Не удалось сохранить завершение сеанса %d." % session)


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
