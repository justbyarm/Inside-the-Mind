extends Node
## Озвучка реплик (автозагрузка «Voice») через встроенный синтез речи системы.
## На Mac используются русские голоса macOS: мужской (Юрий) и женский (Милена).

const MALE_NAMES := ["yuri", "юрий", "maxim", "максим", "dmitri", "pavel"]
const FEMALE_NAMES := ["milena", "милена", "katya", "катя", "irina", "ирина", "anna", "алёна", "alena"]

## Настройки голоса для каждого персонажа: пол, высота, скорость.
const CAST := {
	"Андрей": {"gender": "male", "pitch": 0.95, "rate": 1.0},
	"София": {"gender": "female", "pitch": 1.1, "rate": 1.05},
	"Вера Николаевна": {"gender": "female", "pitch": 0.9, "rate": 0.95},
	"Зритель": {"gender": "male", "pitch": 0.5, "rate": 0.8},
	"Соня": {"gender": "female", "pitch": 1.5, "rate": 1.1},
}

var enabled := false  # озвучка отключена
var _male := ""
var _female := ""
var _any := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _pick_voices() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		enabled = false
		return
	var voices := DisplayServer.tts_get_voices()
	var best_male_score := -1
	var best_female_score := -1
	for v in voices:
		var lang := String(v.get("language", "")).to_lower()
		if not lang.begins_with("ru"):
			continue
		var vname := String(v.get("name", "")).to_lower()
		var id := String(v.get("id", ""))
		if _any == "":
			_any = id
		# Улучшенные (Enhanced / Premium) голоса звучат заметно естественнее.
		var bonus := 2 if ("enhanced" in vname or "premium" in vname or "улучш" in vname) else 0
		for n in MALE_NAMES:
			if n in vname and 1 + bonus > best_male_score:
				best_male_score = 1 + bonus
				_male = id
		for n in FEMALE_NAMES:
			if n in vname and 1 + bonus > best_female_score:
				best_female_score = 1 + bonus
				_female = id
	if _any == "":
		enabled = false


func say(speaker: String, text: String) -> void:
	stop()
	if not enabled or text.strip_edges() == "":
		return
	var cast: Dictionary = CAST.get(speaker, {"gender": "male", "pitch": 1.0, "rate": 1.0})
	var id := _male if cast.gender == "male" else _female
	var pitch: float = cast.pitch
	if id == "":
		id = _any
		# Если нужного голоса нет — меняем высоту тона одного и того же голоса.
		pitch *= 0.8 if cast.gender == "male" else 1.25
	DisplayServer.tts_speak(text, id, 80, clampf(pitch, 0.0, 2.0), clampf(cast.rate, 0.1, 10.0))


func stop() -> void:
	if enabled and DisplayServer.tts_is_speaking():
		DisplayServer.tts_stop()
